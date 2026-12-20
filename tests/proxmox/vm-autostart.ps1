param([string]$EvidencePath)
# Run the complete read path up to (but never including) the external process.
. (Join-Path $PSScriptRoot 'test-helpers.ps1')
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
function Register-PFCommand {}
. (Join-Path $root 'components/proxmox/resource-pool-catalog.ps1')
. (Join-Path $root 'platform/linux/adapters/proxmox-management.ps1')
foreach ($file in @('shared', 'config', 'vm-read', 'guest-catalog', 'help', 'command')) {
    . (Join-Path $root "components/proxmox/$file.ps1")
}
$script:calls = @()
$script:guest = [pscustomobject]@{ vmid = 102; type = 'qemu'; node = 'pve-lab'; name = 'video-demo'; status = 'running' }
$script:inventory = @($script:guest)
$script:settings = '{"name":"video-demo","onboot":1,"startup":"order=2,up=15,down=60","description":"private-data"}'
$script:statusReply = '{"ha":{"managed":0}}'
$script:nodeReply = '[{"type":"node","local":1,"name":"pve-lab","ip":"private-address"}]'
$script:unitReply = 'enabled'
$script:unitExit = 0

function Resolve-PmxManagementConnection {
    [pscustomobject]@{ Success = $true; Config = [pscustomobject]@{ Node = 'auto'; Output = 'table' }
        Connection = [pscustomobject]@{ Transport = 'local'; Node = '' } }
}
function Resolve-PmxManagementAdapterConnection {
    param($Connection)
    [pscustomobject]@{ Success = $true; Data = $Connection }
}
function Invoke-ProxmoxManagementChange { throw 'Unexpected Proxmox write' }
function Invoke-PmxManagementNative {
    param($Connection, $Tokens)
    $cmd = $Tokens -join ' '
    $script:calls += $cmd
    $exitCode = 0
    $reply = switch -Exact ($cmd) {
        'pvesh get /nodes --output-format json' { '[{"node":"pve-lab","status":"online"}]' }
        'pvesh get /cluster/resources --type vm --output-format json' { ConvertTo-Json -InputObject $script:inventory -Compress }
        'pvesh get /nodes/pve-lab/qemu/102/config --output-format json' { $script:settings }
        'pvesh get /nodes/pve-lab/qemu/102/status/current --output-format json' { $script:statusReply }
        'pvesh get /cluster/status --output-format json' { $script:nodeReply }
        'systemctl is-enabled pve-guests.service' { $exitCode = $script:unitExit; $script:unitReply }
        default { throw "Unapproved command or unexpected arguments: $cmd" }
    }
    [pscustomobject]@{ Success = ($exitCode -eq 0); StdOut = @($reply); StdErr = @()
        Output = @($reply); Error = ''; ExitCode = $exitCode; NativeCommand = $cmd }
}

$overview = (pmx help 6>&1) -join ' '
$vmHelp = (pmx help vm 6>&1) -join ' '
$topic = (pmx help vm autostart 6>&1) -join ' '
Assert-PmxTest ($overview -match 'pmx vm autostart' -and $vmHelp -match 'pmx vm autostart') 'Missing help listing.'
Assert-PmxTest ($topic -match 'systemctl is-enabled pve-guests.service' -and $topic -match 'Read only') 'Missing topic details.'
Assert-PmxEqual $topic ((pmx vm autostart 102 --help 6>&1) -join ' ') 'Help with VM must be offline.'
foreach ($bad in @('102 enable','102 --apply','102 --dry-run','102 --json -j','102 -t --json','102;whoami')) {
    $argv = $bad.Split(' ')
    Assert-PmxTest (((pmx vm autostart @argv 6>&1) -join ' ') -match '❌') "Unexpectedly accepted $bad."
}
Assert-PmxTest ($script:calls.Count -eq 0) 'Help and invalid requests must never connect.'
$one = pmx vm autostart 102 --json | ConvertFrom-Json
$byName = pmx vm autostart video-demo -j | ConvertFrom-Json
Assert-PmxEqual $one $byName 'The name and VMID must yield the same check.'
Assert-PmxTest ($one.OnBoot -and $one.GuestsService -eq 'enabled' -and $one.Summary -match 'configured to start') 'Enabled setup not recognised.'
Assert-PmxTest ($one.Startup.Order -eq 2 -and $one.Startup.DelayBeforeNextSeconds -eq 15 -and $one.Startup.ShutdownTimeoutSeconds -eq 60) 'Lost startup settings.'
$table = (pmx vm autostart 102 -t --explain 6>&1) -join ' '
Assert-PmxTest ($table -match 'Next VM delay\s+15 s' -and $table -notmatch 'systemctl|private-') 'Display should explain the delay and hide native output.'
$native = pmx vm autostart 102 --show-native -j
Assert-PmxTest ($native -match 'systemctl is-enabled' -and $native -notmatch 'private-') 'Show only the requested commands.'
Write-PmxTestPass 'autostart help, selection, next-boot config, safe output and read-only routing'
Assert-PmxTest ($table -match 'HA managed\s+no' -and (pmx vm autostart 102 -j --explain | ConvertFrom-Json).Explanation.Count -eq 3) 'HA or JSON explanation missing'
if ($EvidencePath) {
    $render = [Text.StringBuilder]::new()
    pmx vm autostart 102 --explain 6>&1 | ForEach-Object {
        if ($_.MessageData.NoNewLine) { [void]$render.Append("$_") } else { [void]$render.AppendLine("$_") }
    }
    Add-Content -LiteralPath $EvidencePath -Value @('','SIMULATED OWNER STARTUP','pmx vm autostart 102 --explain',$render.ToString().TrimEnd())
}
function Test-PmxCanPick { $true }
function fzf { $null = @($input); $global:LASTEXITCODE=130 }
$script:calls=@()
Assert-PmxTest (((pmx vm autostart 6>&1) -join ' ') -match 'Cancelled' -and !($script:calls -match 'systemctl|/qemu/')) 'Picker cancellation performed extra checks'
function fzf { @($input)[0]; $global:LASTEXITCODE=0 }
Assert-PmxTest ((pmx vm autostart -j | ConvertFrom-Json).VmId -eq 102) 'VM picker selection'

$script:settings = '{"name":"video-demo","autostart":1}'
$default = pmx vm autostart 102 -j | ConvertFrom-Json
Assert-PmxTest ($default.OnBootDefaulted -and $default.OnBoot -eq $false -and $null -eq $default.Startup.Order -and $default.Status -eq 'running') 'Absent onboot defaults to off even while running.'
$script:settings = '{"onboot":0,"startup":"0,down=90,up=0"}'
$off = pmx vm autostart 102 -j | ConvertFrom-Json
Assert-PmxTest ($off.OnBoot -eq $false -and -not $off.OnBootDefaulted -and 0 -eq $off.Startup.Order -and 0 -eq $off.Startup.DelayBeforeNextSeconds) 'Explicit zero values were lost.'
foreach ($invalid in @('{}','null','{"name":null}','{"name":"demo","error":"private-error"}','[{"name":"demo"}]','{"onboot":"invalid","startup":"up=3,up=4"}','{"error":"private-error"}','{"onboot":[1],"startup":["order=2"]}','broken')) {
    $script:settings = $invalid
    $partial = pmx vm autostart 102 -j | ConvertFrom-Json
    Assert-PmxTest ($null -eq $partial.OnBoot -and $null -eq $partial.Startup -and $partial.GuestsService -eq 'enabled') 'Invalid settings must stay unknown, with the service result preserved.'
}
$script:settings = '{"onboot":true}'
foreach ($case in @(@(1,'disabled'),@(1,'masked'),@(0,'static'),@(0,'enabled-runtime'),@(255,'unknown'))) {
    $script:unitExit, $script:unitReply = $case
    $report = pmx vm autostart 102 -j | ConvertFrom-Json
    Assert-PmxTest ($report.GuestsService -eq $script:unitReply -and $report.OnBoot -and $report.Summary -notmatch 'configured to start') "Incorrect result for $script:unitReply."
}
$script:unitExit = 0
$script:unitReply = 'enabled'
$script:statusReply = '{"ha":{"managed":1}}'
Assert-PmxTest (((pmx vm autostart 102 -j | ConvertFrom-Json).Summary) -match 'High availability') 'HA overrides ordinary start-at-boot rules.'
$script:statusReply = '{}'
Assert-PmxTest ($null -eq (pmx vm autostart 102 -j | ConvertFrom-Json).HaManaged) 'Missing HA data is unknown.'
Write-PmxTestPass 'autostart defaults, zero values, unknown settings, HA and unavailable service'

foreach ($unverified in @('[{"type":"node","local":1,"name":"other"}]','[]','broken','{"type":"node","local":1,"name":"pve-lab"}','[{"type":"node","local":1,"name":"PVE-LAB"}]','[{"type":"node","local":1,"name":"pve-lab"},{"type":"node","local":1,"name":"other"}]')) {
    $script:calls = @()
    $script:nodeReply = $unverified
    $report = pmx vm autostart 102 -j | ConvertFrom-Json
    Assert-PmxTest ($report.GuestsService -eq 'unknown' -and $report.OnBoot -and -not ($script:calls -match 'systemctl')) 'Do not check a service on an unverified host.'
}
$script:calls = @()
$script:inventory = @($script:guest, [pscustomobject]@{ vmid = 900; type = 'qemu'; node = 'pve-lab'; template = 1; name = 'video-demo' })
Assert-PmxTest (((pmx vm autostart video-demo 6>&1) -join ' ') -match 'ambiguous') 'Do not choose between duplicate names.'
Assert-PmxTest (((pmx vm autostart 404 6>&1) -join ' ') -match 'not found') 'Missing VM should be reported.'
Assert-PmxTest ((pmx vm autostart 900 -j | ConvertFrom-Json).Summary -match 'template') 'A template cannot autostart.'
Assert-PmxTest (-not ($script:calls -match 'systemctl|/qemu/')) 'No further checks for missing, ambiguous or template VMs.'
Write-PmxTestPass 'autostart respects VM ownership, template state and exact selectors'
