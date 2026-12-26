. (Join-Path $PSScriptRoot 'test-helpers.ps1')
. (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' 'shared.ps1')
. (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' 'vm-read.ps1')
. (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' 'disk-model.ps1')
. (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' 'clone-plan.ps1')
. (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' 'vm-change.ps1')
. (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' 'disk-grow.ps1')

$script:storageRows = @(
    [pscustomobject]@{ storage = 'local-zfs'; enabled = 1; active = 1; avail = 1TB },
    [pscustomobject]@{ storage = 'bulk-zfs'; enabled = 1; active = 1; avail = 4TB }
)
function Invoke-ProxmoxManagementQuery {
    param([string]$Operation, $Connection, [hashtable]$Parameters)
    if ($Operation -eq 'storage-list') { return [pscustomobject]@{ Success = $true; Data = $script:storageRows; Error = '' } }
    throw "Unexpected fixture query: $Operation"
}

$session = [pscustomobject]@{ Connection = [pscustomobject]@{}; Node = 'pve' }
$vm = [pscustomobject]@{ VmId = 100; Name = 'debian13-base'; Node = 'pve'; Template = $true }
$config = [pscustomobject]@{
    digest = ('a' * 40); boot = 'order=scsi0;net0'
    scsi0 = 'local-zfs:vm-100-disk-0,size=32G'
    scsi1 = 'bulk-zfs:vm-100-disk-1,size=100G'
}
$details = [pscustomobject]@{ Vm = $vm; Disks = @(Get-PmxVirtualDisksFromConfig $config) }
$diskJson = $details.Disks | ConvertTo-Json -Depth 8 -Compress
Assert-PmxTest ($diskJson -match '"Disk":"scsi0"' -and $diskJson -match '"SizeBytes":34359738368' -and
    $diskJson -match '"Roles":\["boot"\]' -and $diskJson -match '"BootOrder":1' -and
    $diskJson -match '"SizeDisplay":"32 GiB"') 'Additive virtual-disk JSON fields drifted or replaced existing properties.'
$clone = New-PmxClonePlan -Session $session -SourceDetails $details -TargetVmId 102 -TargetName 'docker-host'
Assert-PmxTest ($clone.Success -and $clone.Plan.Disks.Count -eq 2) 'Multi-storage clone plan was not built.'
Assert-PmxTest ($clone.Plan.PlacementPolicy -ceq 'same-as-source' -and $clone.Plan.ProvisionedBytes -eq 132GB) `
    'Clone placement policy or provisioned capacity is incorrect.'
Assert-PmxTest ($clone.Plan.Disks[1].TargetStorage -ceq 'bulk-zfs' -and $clone.Plan.Disks[0].Roles[0] -ceq 'boot') `
    'Clone per-disk storage or role was lost.'
$changedPlan = $clone.Plan.PSObject.Copy()
$changedPlan.Disks = @($clone.Plan.Disks | ForEach-Object { $_.PSObject.Copy() })
$changedPlan.Disks[0].AvailableBytes--
Assert-PmxTest (Test-PmxClonePlanIdentity -Expected $clone.Plan -Actual $changedPlan) `
    'Free-space measurements are not part of clone plan identity.'

$dryMutation = [pscustomobject]@{ Success = $true; Executed = $false; DryRun = $true }
$contract = ConvertTo-PmxCloneContract -Plan $clone.Plan -Mutation $dryMutation
Assert-PmxTest ($contract.workflow_state -ceq 'preview' -and !$contract.start_requested -and !$contract.workflow_verified) 'Legacy clone preview'
foreach ($field in 'Start','Setup','Actions','Steps') {
    $other=$clone.Plan.PSObject.Copy()
    $other.$field=if ($field -in 'Start','Setup') { $true } else { @('unreviewed') }
    Assert-PmxTest (!(Test-PmxClonePlanIdentity $clone.Plan $other)) "Changed $field accepted"
}
$json = $contract | ConvertTo-Json -Depth 12 -Compress
Assert-PmxTest ($json -match '"operation":"clone"' -and $json -match '"dry_run":true' -and $json -match '"result":null') `
    'Clone dry-run JSON did not separate plan and result.'
Assert-PmxTest ($json -match '"size_bytes":34359738368' -and $json -match '"target_storage":"bulk-zfs"') `
    'Clone JSON omitted exact bytes or per-disk target storage.'
$verifiedMutation = [pscustomobject]@{ Success = $true; Executed = $true; DryRun = $false }
$verifiedContract = ConvertTo-PmxCloneContract -Plan $clone.Plan -Mutation $verifiedMutation `
    -VerifiedTarget ([pscustomobject]@{ VmId = 102; Name = 'docker-host'; Node = 'pve' })
$verifiedJson = $verifiedContract | ConvertTo-Json -Depth 12 -Compress
Assert-PmxTest ($verifiedJson -match '"verified":true' -and $verifiedJson -match '"result":\{"vmid":102') `
    'Verified clone JSON did not preserve the plan and add a separate result.'

$disk = $details.Disks[0]
$target = ConvertFrom-PmxSize -Value '100GiB' -Kind disk
$growth = New-PmxDiskGrowthPlan -Session $session -Vm ([pscustomobject]@{ VmId=102; Name='docker-host'; Node='pve' }) `
    -Config $config -Disk $disk -Target $target
Assert-PmxTest ($growth.Success -and $growth.Plan.CurrentBytes -eq 32GB -and $growth.Plan.DeltaBytes -eq 68GB) `
    'Disk growth did not calculate current and delta from exact bytes.'
Assert-PmxTest ($growth.Plan.NativeDelta -ceq '+68G' -and $growth.Plan.TargetDisplay -ceq '100 GiB') `
    'Disk growth native delta or IEC target display is wrong.'
$same = New-PmxDiskGrowthPlan -Session $session -Vm ([pscustomobject]@{ VmId=102; Name='docker-host'; Node='pve' }) `
    -Config $config -Disk $disk -Target (ConvertFrom-PmxSize -Value '32GiB')
Assert-PmxTest ($same.Success -and $same.NoOp) 'Equal disk target is not an idempotent no-op.'
$shrink = New-PmxDiskGrowthPlan -Session $session -Vm ([pscustomobject]@{ VmId=102; Name='docker-host'; Node='pve' }) `
    -Config $config -Disk $disk -Target (ConvertFrom-PmxSize -Value '16GiB')
Assert-PmxTest (-not $shrink.Success -and $shrink.Error -match 'cannot be shrunk') 'Disk shrink was not rejected.'

$rendered = (@(& { Show-PmxClonePlacement -Plan $clone.Plan } 6>&1 | ForEach-Object { "$_" }) -join "`n")
Assert-PmxTest ($rendered -match 'SOURCE DISK\s+ROLE\s+SOURCE STORAGE\s+TARGET STORAGE\s+PROVISIONED\s+AVAILABLE') `
    'Clone placement table headings drifted.'
Assert-PmxTest ($rendered -match 'scsi0\s+boot\s+local-zfs\s+local-zfs\s+32 GiB') `
    'Clone placement table omitted boot role, placement, or IEC size.'
$diskTable = (@(& { Show-PmxVirtualDiskTable -Disks $details.Disks } 6>&1 | ForEach-Object { "$_" }) -join "`n")
Assert-PmxTest ($diskTable -match 'DISK\s+ROLE\s+SIZE\s+STORAGE\s+BACKING' -and
    $diskTable -match 'scsi0\s+boot\s+32 GiB\s+local-zfs') 'Virtual-disk table contract drifted.'
$ambiguous = (@(& { Show-PmxGrowableDiskChoices -Vm ([pscustomobject]@{ VmId = 102 }) -Disks $details.Disks -Target '3TiB' } 6>&1 | ForEach-Object { "$_" }) -join "`n")
Assert-PmxTest ($ambiguous -match 'more than one eligible growable disk' -and
    $ambiguous -match 'pmx disk grow 102 <disk> 3TiB' -and
    $ambiguous -match 'pmx disk grow --vm 102 --disk <disk> --to 3TiB') `
    'Ambiguous automatic disk selection did not fail with both explicit retry forms.'
$clone.Plan.Target.Pool='Web/Demo'
$mismatch=ConvertTo-PmxCloneContract -Plan $clone.Plan -Mutation $verifiedMutation -VerifiedTarget ([pscustomobject]@{Pool='Web'})
Assert-PmxTest (!$mismatch.verified -and !$mismatch.result -and $mismatch.plan.target.pool -ceq 'Web/Demo') 'Wrong direct pool reported as verified'
Write-PmxTestPass 'exact disk units, growth planning, clone placement, and JSON contracts'

& {
    . "$PSScriptRoot/../../components/proxmox/host.ps1"
    $data=Get-Content "$PSScriptRoot/fixtures/resource-readings.json" -Raw | ConvertFrom-Json
    $data.node.kversion="original`e[2J`ntext"
    $data.node.memory.used=9007199254740993L
    $operations=[Collections.Generic.List[string]]::new()
    function Get-PmxManagementSession { @{Success=$true;Node='demo-node';Config=@{Output='json'}} }
    function Invoke-ProxmoxManagementQuery {
        param($Operation,$Parameters,$Connection)
        $operations.Add($Operation)
        if ($Operation -eq 'node-status') { return @{Success=$true;Data=$data.node} }
        if ($Operation -ne 'storage-list') { throw 'Unexpected read' }
        @{Success=$true;Data=$data.storage}
    }
    $original=$data.node | ConvertTo-Json -Depth 16
    $actual=@(Show-PmxManagedNodeStatus 6>&1)
    Assert-PmxEqual @($original) $actual 'Original node, integer precision, keys, controls and stream'
    $text=(Show-PmxManagedNodeStatus @('--table') 6>&1) -join ' '
    Assert-PmxTest ($text -notmatch '\x1b' -and $text -match 'original text') 'Table override and safe visible copy'
    foreach ($n in 2,1,0) {
        $data.storage=@($data.storage | Select-Object -First $n)
        $expected=$data.storage | ConvertTo-Json -Depth 16
        $actual=@(Show-PmxManagedStorage @('--json') 6>&1)
        if ($n -eq 0) { Assert-PmxTest ($actual.Count -eq 1 -and $null -eq $actual[0]) 'Legacy null record for empty storage' }
        else { Assert-PmxEqual @($expected) $actual "Storage JSON shape for $n" }
    }
    Assert-PmxEqual @('node-status','node-status','storage-list','storage-list','storage-list') $operations.ToArray() 'No formatting reads'
    Write-PmxTestPass 'Node and storage JSON, explicit overrides and original values'
}
