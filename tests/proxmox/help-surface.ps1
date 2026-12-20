param([string]$EvidencePath)
. (Join-Path $PSScriptRoot 'test-helpers.ps1')
function Register-PFCommand {}
. (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' 'shared.ps1')
. (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' 'guest-catalog.ps1')
. (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' 'resource-pool-catalog.ps1')
. (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' 'help.ps1')
. (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' 'vm-read.ps1')
. (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' 'vm-change.ps1')
. (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' 'disk-grow.ps1')
. (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' 'network-read.ps1')

. (Join-Path $PSScriptRoot '../../components/proxmox/command.ps1')
function Get-PmxManagementSession { throw 'Offline help opened a session' }
function Invoke-ProxmoxManagementQuery { throw 'Help queried a host' }
function Invoke-ProxmoxManagementChange { throw 'Help attempted a change' }
function Read-Host { throw 'Help prompted' }
function fzf { throw 'Help opened a picker' }
function Test-ProxmoxSupport { throw 'Help checked native commands' }
function Get-ReferenceText { param([scriptblock]$Render) (& $Render 6>&1) -join [Environment]::NewLine }

$expected=[ordered]@{}
foreach ($line in Get-Content (Join-Path $PSScriptRoot 'fixtures/expected-actions.txt')) {
    $id,$syntax=$line.Split('=')
    $expected.Add($id,$syntax)
}
foreach ($folder in 'guest','resource-pools') {
    foreach ($form in Import-Csv (Join-Path $PSScriptRoot "fixtures/$folder/expected-help.csv")) {
        if ($form.Effect -eq 'Help' -or $form.Syntax -match '--all') { continue }
        $expected.Add(($form.Action -replace '^guest ','guest <vm> '),$form.Syntax)
    }
}
$inventory=@(Get-PmxCommandInventory)
Assert-PmxEqual @($expected.Keys | Sort-Object) @($inventory.Id | Sort-Object) 'Missing, duplicate or unsupported action'
$rendered=Get-ReferenceText { pmx help }
function Test-ReferenceCoverage {
    param([string]$Page)
    $blocks=@($Page -split '(?m)^\s*$' | Where-Object { $_ -match '\A[\r\n]*  pmx(?: |[\r\n])' })
    if ($blocks.Count -ne $expected.Count) { return $false }
    foreach ($block in $blocks) {
        $head=(($block.Trim() -split '\r?\n    (?:Also|READ|CHANGE)  ')[0] -replace '\s+',' ')
        if ($block -notmatch '    (?:READ|CHANGE)  ' -or $block -notmatch '    Native  ' -or $block -notmatch '    Try  ') { return $false }
        $matchesHead=@($expected.Values | Where-Object { $head -ceq $_ -or $head.StartsWith("$_ ") } | Sort-Object Length -Descending)
        if (!$matchesHead.Count) { return $false }
        $matchesHead[0]
    }
}
Assert-PmxEqual @($expected.Values | Sort-Object) @(Test-ReferenceCoverage $rendered | Sort-Object) 'Rendered action coverage'
$broken=$rendered.Replace('pmx vm disks [vmid|name]','missing')
Assert-PmxTest (@(Compare-Object @($expected.Values) @(Test-ReferenceCoverage $broken)).Count -gt 0) 'Deleting a route must break coverage'
$flat=$rendered -replace '\s+',' '
foreach ($required in @(
    '--start --first-boot-setup --dry-run --show-native','pending first boot','without changing autostart',
    'pmx vm clone <template-name|vmid> <new-vmid> <dns-name> [--pool <pool>]',
    'pmx vm clone --source <template-name|vmid> --name <dns-name> [--new-vmid <auto|id>] [--pool <pool>]',
    '--source-vmid','--vmid','--grow-by','--show','--full','--memory','--cores','pmx vm set-cpu','pmx vm set-memory',
    'pmx vm nic','pmx vm ip','pmx vm net','pmx net <vm> status','pmx disk grow --vm <vmid|name> --disk <slot> --to <size>',
    'pmx disk grow <vmid|name> <slot> <size>','pmx guest --all hostname check','pmx guest <vm> hostname sync --via agent --dry-run',
    'pmx config discover','--ipv4|-4|--ipv6|-6','--include-loopback','capacity-test -Destroy','pmx snapshot create <vmid|name> <snapshot>'
)) { Assert-PmxTest $flat.Contains($required) "Missing form $required" }
Assert-PmxTest ($rendered -cnotmatch '(?m)^  pmx vm .+--vm\b|pmx help [a-z]') 'Advertised retired or redundant syntax'
foreach ($bad in 'vm','disk grow','guest docker','not-real') {
    $parts=$bad.Split(' ')
    Assert-PmxEqual 'Use pmx help' (Get-ReferenceText { pmx help @parts }) 'Retired topic'
}
foreach ($case in 'vm show /?','vm clone --bad -h','disk grow --help','vm rename -h','--help','/?') {
    $parts=$case.Split(' ')
    Assert-PmxEqual $rendered (Get-ReferenceText { pmx @parts }) "Full help for $case"
}
Assert-PmxEqual $rendered (Get-ReferenceText { Invoke-PmxGuestShortcut 4102 hostname sync --via agent --help }) 'Guest shortcut'
$narrow=Get-ReferenceText { Show-PmxHelp -Width 36 }
Assert-PmxTest (!@($narrow -split '\r?\n' | Where-Object Length -gt 36).Count -and
    ($narrow -replace '\s','') -ceq ($rendered -replace '\s','')) 'Width lost or clipped content'
if ($EvidencePath) {
    Set-Content -LiteralPath (Join-Path $EvidencePath 'verification-help.txt') -Value $rendered -Encoding utf8
    @("PASS $($expected.Count) primary actions. No missing, unexpected or duplicate actions.",'',
        $expected.Keys.ForEach({ "PASS  $_    $($expected[$_])" })) | Set-Content -LiteralPath (Join-Path $EvidencePath 'verification-coverage.txt')
}
Write-PmxTestPass "H1-H6 complete reference, $($expected.Count) independent actions, removal check, inline flags and narrow output"

$read = Get-PmxReadInvocation -Arguments @('debian13-lab') -RequireSelector -PositionalSelectorOnly
Assert-PmxTest ($read.Success -and $read.Options.Selector -ceq 'debian13-lab') `
    'VM positional selector did not parse.'
$badRead = Get-PmxReadInvocation -Arguments @('--vm', '101') -RequireSelector -PositionalSelectorOnly
Assert-PmxTest (-not $badRead.Success) 'A pmx vm read still accepted redundant --vm.'

$networkRead = Get-PmxNetworkInvocation -Arguments @('debian13-lab', '-j') -View addresses
Assert-PmxTest ($networkRead.Success -and $networkRead.Options.Selector -ceq 'debian13-lab' -and $networkRead.Options.Json) `
    'VM network positional selector or -j convenience did not parse.'

$cpu = Get-PmxSetInvocation -Arguments @('debian13-lab', '--cores', '4') -ValueOption cores -ValueProperty Cores
Assert-PmxTest ($cpu.Success -and $cpu.Options.Vm -ceq 'debian13-lab' -and $cpu.Options.Cores -ceq '4') `
    'VM-first CPU syntax did not parse.'
$memory = Get-PmxSetInvocation -Arguments @('101', '8GiB') -ValueOption size -ValueProperty Size
Assert-PmxTest ($memory.Success -and $memory.Options.Vm -ceq '101' -and $memory.Options.Size -ceq '8GiB') `
    'Two-positional compatibility syntax did not parse.'
$badSet = Get-PmxSetInvocation -Arguments @('--vm', '101', '--cores', '4') -ValueOption cores -ValueProperty Cores
Assert-PmxTest (-not $badSet.Success) 'A pmx vm mutation still accepted redundant --vm.'

$autoGrow = Get-PmxDiskGrowInvocation -Arguments @('docker-host', '100GiB', '--dry-run')
Assert-PmxTest ($autoGrow.Success -and $autoGrow.Options.AutoSelect -and $autoGrow.Options.Vm -ceq 'docker-host') `
    'Concise automatic disk-growth syntax did not parse.'
$positionalGrow = Get-PmxDiskGrowInvocation -Arguments @('102', 'scsi1', '3TiB')
Assert-PmxTest ($positionalGrow.Success -and -not $positionalGrow.Options.AutoSelect -and $positionalGrow.Options.Disk -ceq 'scsi1') `
    'Explicit positional disk-growth syntax did not parse.'
$namedGrow = Get-PmxDiskGrowInvocation -Arguments @('--to', '100GiB', '--vm', '102', '--disk', 'scsi0')
Assert-PmxTest ($namedGrow.Success -and $namedGrow.Options.Disk -ceq 'scsi0') `
    'Explicit named disk-growth syntax did not parse.'
foreach ($badArgs in @(
    @('102', '100GiB', '--disk', 'scsi0'),
    @('--vm', '102', '--disk', 'scsi0'),
    @('102'),
    @('102', 'scsi0', '100GiB', 'extra')
)) {
    Assert-PmxTest (-not (Get-PmxDiskGrowInvocation -Arguments $badArgs).Success) `
        "Disk-growth parser accepted invalid or hybrid syntax: $($badArgs -join ' ')"
}

Write-PmxTestPass 'complete executable help and VM-first selector syntax'
