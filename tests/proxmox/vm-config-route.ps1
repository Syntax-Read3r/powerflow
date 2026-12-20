param([string]$EvidencePath)
. (Join-Path $PSScriptRoot 'setup-fixture.ps1')
function Test-PmxCanPick { $true }
function fzf { process { if (!$script:cancel) { $_ } } }
function Get-PmxPoolSnapshot {
    @{ Model=@{ ById=@{4102=@{type='qemu';node='lab-node';name='lab-web';membership=$script:membership}}; Warnings=@() } }
}
function Invoke-ProxmoxManagementQuery {
    param($Operation,$Connection,$Parameters)
    $data=switch ($Operation) {
        vm-list { $script:vm; if ($script:ambiguous) { $script:vm } }
        vm-config {
            $script:reads++
            if ($Parameters.Current) { [pscustomobject]@{cores=1;memory=2048} } else { $script:cfg }
        }
        vm-status { if ($script:denied) { return @{Success=$false;Error='PRIVATE-MARKER'} }; $script:status }
        default { throw "Unexpected $Operation" }
    }
    @{ Success=$true; Data=$data }
}

$table=Get-FixtureText { pmx vm config 4102 }
Assert-PmxEqual $table (Get-FixtureText { pmx vm config lab-web }) 'Name'
Assert-PmxEqual $table (Get-FixtureText { pmx vm config }) 'Picker'
foreach ($detail in 'lab-node','stopped','Web/Demo','2 configured vCPUs','x86-64-v2-AES','4 GiB','4096 MiB','No explicit target','scsi0 → ide2 → net0','runtime unchecked',
    'virtio','02:00:00:00:00:01','bridge vmbr0','firewall flag on','CD/DVD','empty','32 GiB','discard','I/O thread on','guest address unknown') {
    Assert-PmxTest ($table -replace '\s+',' ').Contains($detail) "Missing $detail"
}
$summary=Get-FixtureText {pmx vm show 4102}
Assert-PmxTest ($summary -notmatch 'PROCESSOR AND MEMORY' -and $summary.Length -lt $table.Length) 'Summary expanded'
$json=Get-FixtureText {pmx vm config 4102 --json}
$doc=$json | ConvertFrom-Json
Assert-PmxTest ($doc.View.MemoryBytes -eq 4294967296 -and $doc.View.Media[1].SizeBytes -eq 34359738368 -and
    $doc.Disks -is [array] -and $doc.Disks.Count -eq 1 -and $doc.View.Interfaces -is [array] -and !$doc.View.Current) 'Structured sizes or shapes'
if ($EvidencePath) {
    $table | Set-Content (Join-Path $EvidencePath 'verification-config.txt')
    $doc | ConvertTo-Json -Depth 14 | Set-Content (Join-Path $EvidencePath 'verification-config.json')
}
$narrow=Get-FixtureText {Write-PmxVmConfig $doc -Width 40}
Assert-PmxTest (!@($narrow -split '\r?\n' | Where-Object Length -gt 40).Count -and
    ($table -replace '\s','') -ceq ($narrow -replace '\s','')) 'Narrow table lost detail'
$script:mode='json'
$current=pmx vm config 4102 --current | ConvertFrom-Json
Assert-PmxTest ($current.Config.memory -eq 2048 -and $current.View.Current -and $doc.Config.memory -eq 4096) 'Current vs pending'
$script:mode='table'
$script:cfg.agent='type=virtio,enabled=0'
$script:cfg.sockets=2
$script:cfg | Add-Member -NotePropertyMembers @{
    balloon=0;startup='order=0,up=0,down=0';onboot=0;sata1='lab:disk-a,size=1G';virtio2='lab:disk-b,size=2G';ide3='lab:cloudinit'
    net10='e1000=02:00:00:00:00:10,bridge=vmbr1,tag=4,link_down=1';net2='model=virtio,macaddr=02:00:00:00:00:02'
    ipconfig2='ip=dhcp,ip6=auto';ipconfig4='ip=192.0.2.10/24,gw=192.0.2.1';args='PRIVATE-MARKER';cipassword='PRIVATE-MARKER';sshkeys='PRIVATE-MARKER'
}
$script:cfg.scsi0+=',password=PRIVATE-MARKER'
$script:cfg.net0+=',token=PRIVATE-MARKER'
$mixed=Get-FixtureText {pmx vm config 4102 --json}
$view=($mixed | ConvertFrom-Json).View
Assert-PmxTest ($view.Cpu.Total -eq 4 -and $view.Agent -eq 'Disabled' -and $view.BalloonSpecified -and $view.BalloonMiB -eq 0 -and
    $view.Startup.Order -eq 0 -and $view.Startup.DelayBeforeNextSeconds -eq 0 -and $view.Startup.ShutdownTimeoutSeconds -eq 0) 'Lost explicit zero or socket count'
Assert-PmxEqual @(0,2,4,10) $view.Interfaces.Slot 'Slot order'
Assert-PmxEqual '02:00:00:00:00:02' $view.Interfaces[1].Adapter.MacAddress 'Explicit MAC option'
Assert-PmxTest (!$view.Interfaces[2].Adapter -and $view.Interfaces[2].Gateway -eq '192.0.2.1' -and $view.Interfaces[1].IPv6 -eq 'auto' -and
    $view.Interfaces[3].Adapter.Vlan -eq 4 -and $view.Media.Media -contains 'Cloud-init' -and ($mixed|ConvertFrom-Json).Disks.Count -eq 3) 'Media and networking'
Assert-PmxTest (($mixed+(Get-FixtureText {pmx vm config 4102; pmx vm show 4102 --json; pmx vm status 4102 --json})) -notmatch 'PRIVATE-MARKER') 'Leaked a nested option'
$script:cfg.balloon=1024
$script:cfg.agent='enabled=garbage'
$script:cfg.startup='order=no'
$script:denied=$true
$script:vm.PSObject.Properties.Remove('pool')
$script:membership='unknown'
$partial=pmx vm config 4102 --json | ConvertFrom-Json
Assert-PmxTest ($partial.View.Agent -eq 'Unknown' -and $partial.View.BalloonMiB -eq 1024 -and $partial.View.Pool.State -eq 'unknown' -and !$partial.Status -and $partial.Warnings.Count) 'Unknown evidence'
$script:membership='unassigned'
Assert-PmxTest ((pmx vm config 4102 --json|ConvertFrom-Json).View.Pool.State -eq 'unassigned') 'Verified unassigned'
$readsBefore=$script:reads
$script:cancel=$true
$script:LASTEXITCODE=130
Assert-PmxTest ((pmx vm config --json|ConvertFrom-Json).Cancelled) 'Cancelled picker'
$script:ambiguous=$true
foreach ($bad in 'lab-web','unknown','4102 --json --table','4102 --current --current','4102 --dry-run','4102 extra','--vm 4102') {
    $tokens=$bad.Split(' ')
    $null=Get-FixtureText { pmx vm config @tokens }
}
Assert-PmxTest ($readsBefore -eq $script:reads) 'Invalid input triggered detail reads'
Write-PmxTestPass 'C1-C6 detailed reads, partial evidence, picker, mode, nested redaction and settings hints'

$config = Get-Content -LiteralPath (Join-Path $pmx 'config.ps1') -Raw
# config.ps1 has SEVERAL `default {` branches (value parsing, property lookup, the router), so
# the router's is identified by the message only it produces rather than by position.
$anchor = $config.IndexOf('Unknown config action')
Assert-PmxTest ($anchor -gt 0) 'could not find the config router default branch'
$start = $config.LastIndexOf('default {', $anchor)
# Extend PAST the anchor so the plain-error line is inside the window being asserted on.
$end = [Math]::Min($config.Length, $anchor + 200)
$default = $config.Substring($start, $end - $start)
Assert-PmxTest ($default -match 'Test-PmxVmId') `
    'the default branch should recognise a VM-shaped argument'
Assert-PmxTest ($default -match 'pmx vm config') 'the hint must name pmx vm config'
Assert-PmxTest ($default -match 'pmx vm show') 'the hint should also name the canonical command'

# CRITICAL: it must not actually run the VM view from the config namespace.
Assert-PmxTest ($default -notmatch 'Show-PmxManagedVm|Show-PmxVmConfig') @"
`pmx config <vmid>` must NOT be silently reinterpreted as VM configuration. That overloads an
established namespace and gets worse as PMX settings grow — the report was explicit about it.
Hint, do not act.
"@

# A non-VM-shaped unknown action must still get the ordinary error.
Assert-PmxTest ($default -match 'Unknown config action') `
    'a genuinely unknown action must still produce the plain error'
