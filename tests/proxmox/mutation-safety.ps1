. (Join-Path $PSScriptRoot 'test-helpers.ps1')
. (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' 'shared.ps1')
. (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' 'vm-change.ps1')

$session = [pscustomobject]@{
    Connection = [pscustomobject]@{ Label = 'fixture'; Transport = 'ssh' }
    Config = [pscustomobject]@{ ShowNative = $false }
}
$fields = [ordered]@{ VM = '101 app-01'; Requested = 'start' }
$script:confirm = $false
$script:previewCalls = 0
$script:mutationCalls = 0
$script:audit = @()

function Confirm-PmxAmberPlan {
    param([string]$Title, [System.Collections.IDictionary]$Fields, [string]$NativeCommand,
        [string[]]$Warnings, [switch]$DryRun)
    return $script:confirm
}
function Write-PmxAuditRecord {
    param([string]$Operation, [string]$Target, [string]$Outcome, [string]$Message, [string]$VmId,
        [switch]$DryRun, $Config)
    $script:audit += [pscustomobject]@{ Operation = $Operation; Target = $Target; Outcome = $Outcome; Message = $Message; VmId = $VmId }
}
function Invoke-ProxmoxManagementChange {
    param([string]$Operation, $Connection, [hashtable]$Parameters, [switch]$Preview)
    if ($Preview) { $script:previewCalls++; return [pscustomobject]@{ Success = $true; NativeCommand = 'qm start 101'; Error = '' } }
    $script:mutationCalls++
    return [pscustomobject]@{ Success = $true; NativeCommand = 'qm start 101'; Error = '' }
}

$never = { throw 'This callback must not run.' }
$dry = Invoke-PmxAmberMutation -Session $session -Operation vm-start -Parameters @{ Vmid = 101 } `
    -Title 'START VM' -Fields $fields -Options @{ DryRun = $true } -Revalidate $never -Verify $never -VmId '101'
Assert-PmxTest ($dry.Success -and -not $dry.Executed -and $script:mutationCalls -eq 0) `
    'Dry run reached the mutation adapter.'
Assert-PmxTest ($script:audit[-1].Outcome -ceq 'dry-run') 'Dry run did not write the expected audit outcome.'

$cancel = Invoke-PmxAmberMutation -Session $session -Operation vm-start -Parameters @{ Vmid = 101 } `
    -Title 'START VM' -Fields $fields -Revalidate $never -Verify $never -VmId '101'
Assert-PmxTest (-not $cancel.Success -and -not $cancel.Executed -and $script:mutationCalls -eq 0) `
    'Declined confirmation reached the mutation adapter.'

$script:confirm = $true
$changed = { [pscustomobject]@{ Success = $false; Error = 'state changed after confirmation' } }
$refused = Invoke-PmxAmberMutation -Session $session -Operation vm-start -Parameters @{ Vmid = 101 } `
    -Title 'START VM' -Fields $fields -Revalidate $changed -Verify $never -VmId '101'
Assert-PmxTest (-not $refused.Success -and -not $refused.Executed -and $script:mutationCalls -eq 0) `
    'Failed state revalidation reached the mutation adapter.'

$fresh = { [pscustomobject]@{ Success = $true; Error = ''; Parameters = @{ Vmid = 101 } } }
$verified = { [pscustomobject]@{ Success = $true; Error = ''; Message = 'VM 101 is running.' } }
$done = Invoke-PmxAmberMutation -Session $session -Operation vm-start -Parameters @{ Vmid = 101 } `
    -Title 'START VM' -Fields $fields -Revalidate $fresh -Verify $verified -VmId '101'
Assert-PmxTest ($done.Success -and $done.Executed -and $script:mutationCalls -eq 1) `
    'Confirmed, revalidated operation did not execute exactly once.'
Assert-PmxTest ($script:audit[-1].Outcome -ceq 'verified') 'Verified mutation did not write the expected audit outcome.'
Write-PmxTestPass 'dry-run, cancellation, revalidation, execution, verification, and audit boundaries'

# Run these as a top-level script. The real revalidation closures must see the
# same fakes as the initial read. No adapters or real sessions are loaded.
function Get-PmxManagementSession { @{Success=$true;Connection=@{Label='fixture'};Config=@{ShowNative=$false}} }
function Resolve-PmxManagedVm {
    param($Selector,$Session)
    $script:reads++
    $name=if ($case -eq 'identity' -and $script:reads -gt 1) { 'changed' } else { 'fixture' }
    @{Success=$true;Vm=[pscustomobject]@{VmId=101;Name=$name;Node='node';Template=$false}}
}
function Invoke-ProxmoxManagementQuery {
    param($Operation,$Connection,$Parameters)
    if ($Operation -eq 'node-status') { return @{Success=$false} }
    if ($Operation -ne 'vm-config' -or $Parameters.Current -ne $false) { throw 'Expected desired configuration' }
    $script:configReads++
    $data=[pscustomobject]@{cores=2;sockets=2;memory=1024;digest=('a'*40);lock=$null}
    if ($case -eq 'locked' -or ($case -eq 'fresh-lock' -and $script:configReads -gt 1)) { $data.lock='backup' }
    if ($case -eq 'digest' -and $script:configReads -eq 2) { $data.digest='b'*40 }
    if ($case -eq 'sockets' -and $script:configReads -eq 2) { $data.sockets=4 }
    if ($case -eq 'already' -or ($script:configReads -eq 3 -and $case -ne 'readback')) { $data.cores=4; $data.memory=4096 }
    @{Success=$true;Data=$data}
}
foreach ($kind in 'cpu','memory') {
    foreach ($case in 'locked','fresh-lock','identity','digest','readback','already','success','sockets') {
        if ($case -eq 'sockets' -and $kind -eq 'memory') { continue }
        $script:reads=$script:configReads=$script:mutationCalls=0
        $script:audit=@()
        if ($kind -eq 'cpu') { Invoke-PmxVmCpuSet @('101','4') 6>$null }
        else { Invoke-PmxVmMemorySet @('101','4G') 6>$null }
        $expected=[int]($case -in 'readback','success')
        Assert-PmxTest ($script:mutationCalls -eq $expected) "$kind safety $case"
        if ($expected) {
            $outcome=if ($case -eq 'readback') { 'unverified' } else { 'verified' }
            Assert-PmxTest ($script:audit[-1].Outcome -eq $outcome) "$kind $case readback"
        }
    }
}
$script:reads=0
Invoke-PmxVmCpuSet @('101','1025') 6>$null
Invoke-PmxVmMemorySet @('101','invalid') 6>$null
Assert-PmxTest (!$script:reads) 'invalid bounds must precede resolution'
Write-PmxTestPass 'CPU and memory locks, drift, idempotence and readback'
