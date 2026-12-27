param([string]$EvidencePath)
. (Join-Path $PSScriptRoot 'test-helpers.ps1')
function Register-PFCommand {}
. (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' 'shared.ps1')
. (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' 'guest-catalog.ps1')
. (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' 'id-catalog.ps1')
. (Join-Path $PSScriptRoot '../../components/proxmox/id-model.ps1')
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
function Get-PmxIdRegisters { throw 'Help opened a register' }
function Resolve-PmxManagementConnection { throw 'Help resolved a target' }
function Get-PmxConfig { throw 'Help read a configuration' }
function Save-PmxIdRegister { throw 'Help tried to save' }
function Test-PmxRegisterTerminal { throw 'Help started a wizard' }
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
$idForms=@(Import-Csv (Join-Path $PSScriptRoot 'fixtures/id-forms.csv'))
Assert-PmxTest ($idForms.Count -eq 14) 'Expected 14 independent register forms'
foreach ($form in $idForms) { $expected.Add($form.Syntax.Substring(4),$form.Syntax) }
$inventory=@(Get-PmxCommandInventory)
Assert-PmxEqual @($expected.Keys | Sort-Object) @($inventory.Id | Sort-Object) 'Missing, duplicate or unsupported action'
$rendered=Get-ReferenceText { pmx help }
function Test-ReferenceCoverage {
    param([string]$Page)
    $blocks=@($Page -split '(?m)^\s*$' | Where-Object { $_ -match '\A[\r\n]*  pmx(?: |[\r\n])' })
    if ($blocks.Count -ne $expected.Count) { return $false }
    foreach ($block in $blocks) {
        $head=(($block.Trim() -split '\r?\n    (?:Also|READ|CHANGE|SESSION)  ')[0] -replace '\s+',' ')
        if ($block -notmatch '    (?:READ|CHANGE|SESSION)  ' -or $block -notmatch '    Native  ' -or $block -notmatch '    Try  ') { return $false }
        $matchesHead=@($expected.Values | Where-Object { $head -ceq $_ -or $head.StartsWith("$_ ") } | Sort-Object Length -Descending)
        if (!$matchesHead.Count) { return $false }
        $matchesHead[0]
    }
}
Assert-PmxEqual @($expected.Values | Sort-Object) @(Test-ReferenceCoverage $rendered | Sort-Object) 'Rendered action coverage'
$broken=$rendered.Replace('pmx vm disks [vmid|name]','missing')
Assert-PmxTest (@(Compare-Object @($expected.Values) @(Test-ReferenceCoverage $broken)).Count -gt 0) 'Deleting a route must break coverage'
$flat=$rendered -replace '\s+',' '
Assert-PmxTest ($flat.Contains('Infrastructure register') -and
    $flat.Contains('Show Proxmox pools and the guests inside them, including empty pools and unassigned guests.')) 'Missing register heading or tree purpose'
foreach ($bad in 'id help','help id','help tree') {
    $parts=$bad.Split(' ')
    Assert-PmxEqual 'Use pmx help' (Get-ReferenceText { pmx @parts }) 'No topic pages'
}
$optionReport=@(foreach ($form in $idForms) {
    $tokens=@([Management.Automation.PSParser]::Tokenize($form.Example,[ref]$null) | Select-Object -Skip 2 -ExpandProperty Content)
    $parsed=ConvertFrom-PmxIdArguments $tokens
    $id=$form.Syntax.Substring(4)
    Assert-PmxTest ($parsed.Route.Id -ceq $id) "Unsupported example $($form.Example)"
    $extra=''
    $flags=@('--register')
    if ($form.Syntax -match '^pmx id(?: <|$)') { $extra+=' [--live]'; $flags+='--live' }
    if ($extra -or $form.Syntax -match '^pmx id next ') { $extra+=' [--json|-j|--table|-t]'; $flags+=@('--json','-j','--table','-t') }
    $syntax=$form.Syntax+$extra+' [--register <name>]'
    $route=$inventory | Where-Object Id -CEQ $id
    Assert-PmxEqual $flags $parsed.Route.Flags "Flag drift on $id"
    Assert-PmxEqual $syntax $route.Syntax "Syntax drift on $id"
    Assert-PmxEqual $form.Example $route.Example "Unverified example for $id"
    Assert-PmxTest ($flat.Contains($syntax) -and $flat.Contains($form.Purpose) -and
        $flat.Contains("Try $($form.Example) Native") -and $route.Purpose -ceq $form.Purpose) "Missing rendered details for $id"
    $bare=@($tokens | Where-Object { $_ -notlike '--*' })
    if ($id -eq 'id') { $bare=@() }
    foreach ($flag in '--json','-j','--table','-t','--live','--explain','--dry-run','--show-native','--unknown','--register') {
        $trial=$bare+@($flag)
        if ($flag -eq '--register') { $trial+='Example lab' }
        $match=ConvertFrom-PmxIdArguments $trial
        Assert-PmxTest (($flag -cin $flags) -eq ($match.Route.Id -ceq $id)) "Help/parser disagreement on $id $flag"
    }
    foreach ($flag in '-h','--help','/?') {
        Assert-PmxEqual $rendered (Get-ReferenceText { pmx id @tokens $flag }) "Inline flag $id $flag"
    }
    "PASS  $syntax   |   $($form.Example)   |   purpose, options, examples and inline help"
})
foreach ($case in 'id remove --help','id import /?','id --register -h','-h') {
    $parts=$case.Split(' ')
    Assert-PmxEqual $rendered (Get-ReferenceText { pmx @parts }) 'Incomplete help'
}
Assert-PmxTest (@(Compare-Object @($expected.Values) @(Test-ReferenceCoverage ($rendered.Replace('pmx id edit <number>','missing')))).Count -gt 0) 'Deleted register form escaped coverage'
foreach ($required in @(
    '--start --first-boot-setup --dry-run --show-native','pending first boot','without changing autostart',
    'pmx vm clone <template-name|vmid> <new-vmid> <dns-name> [--pool <pool>]',
    'pmx vm clone --source <template-name|vmid> --name <dns-name> [--new-vmid <auto|id>] [--pool <pool>]',
    'pmx disk [device|serial] [--full]','pmx disk <device|serial> report [--write]','capacity-test --destroy',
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
    Set-Content -LiteralPath (Join-Path $EvidencePath 'verification-help.txt') -Value ($rendered -replace '(?m) +(?=\r?$)','') -Encoding utf8
    @("PASS $($expected.Count) primary actions. No missing, unexpected or duplicate actions.",'',
        $expected.Keys.ForEach({ "PASS  $_    $($expected[$_])" }),'', $optionReport) | ForEach-Object { $_ } |
        Set-Content -LiteralPath (Join-Path $EvidencePath 'verification-coverage.txt')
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
