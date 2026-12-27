# Executed in command-compatibility's disposable, fully booted profile.
function Invoke-ProxmoxManagementQuery { throw 'Help accessed infrastructure' }
function Invoke-ProxmoxManagementChange { throw 'Help attempted a write' }
function Get-PmxManagementSession { throw 'Help opened a session' }
function Get-PmxConfig { throw 'Help read private configuration' }
function Read-Host { throw 'Unexpected prompt' }
function Test-PFHelpBrowserAvailable { $false }
function Get-HelpText { param([scriptblock]$Action) ((& $Action 6>&1) -join "`n") }
$rows=@(Get-PFHelpBrowserRows)
$expected=@(
    'pmx help','pmx console','pmx console --check','pmx tree','pmx pool move','pmx storage list',
    'dkr inspect','dkr stores','pman inspect','pman stores','srv <name> info','srv list','srv rm',
    'github org','github token status','github token reset','github stale','release setup','release help',
    'nav list','nav cb','nav rb','nav db','nav roots add','nav roots rm','nav roots reset','nav anchors rm',
    'team-room list','team-room start','team-room stop','prev-t','storage report','shutdown cancel',
    'pfw edit profile','pfw edit starship','pfw keys','pfw path add','pfw system','pfw startup apps',
    'pfw font status','pfw font install','pfw help --all','git-p','git-cm','git-bd-force'
    if ($IsLinux) { 'pfw autostart','pfw autostart on','pfw autostart off','pfw bash' }
    else { 'which','pwd','grep','less','pfw edit terminal' }
    (Get-PFYubiCatalog).Name
)
function Test-ActionList {
    param($Records)
    $index=@{}
    foreach ($entry in $Records) {
        if (!$entry.Id -or $index.ContainsKey($entry.Id)) { return $false }
        $index[$entry.Id]=$entry
    }
    foreach ($label in $expected) { if ($label -notin $Records.Name -and $label -notin $Records.Id) { return $false } }
    foreach ($route in Get-PmxCommandInventory) {
        $match=$index["pmx:$($route.Id)"]
        if (!$match -or ($match.Syntax -join ' ') -cne ($route.Syntax -join ' ')) { return $false }
    }
    return $true
}
if (!(Test-ActionList $rows)) { throw "Missing or duplicate action. Missing names: $($expected | Where-Object { $_ -notin $rows.Name })" }
if (Test-ActionList @($rows | Where-Object Name -ne 'dkr inspect')) { throw 'Missing nested action passed' }
$manualRows=@((Get-PFHelpIndex $rows).Rows)
if ((Compare-Object $rows.Id $manualRows.Id) -or $manualRows.Count -ne $rows.Count) { throw 'Manual and finder differ' }
foreach ($topic in 'pmx console','pmx tree','pmx -tsmc','pmx tree --cpu','pmx pool mv','yubikey ssh','dkr inspect','pman show',
    'dkr store','srv info','srv ls','srv remove','yubi ssh','github token status','release setup','nav roots','storage report') {
    $parts=$topic.Split(' ')
    $single=Get-HelpText { pfw help $topic }
    $split=Get-HelpText { powerflow -h @parts }
    if (!$single -or $single -cne $split -or $split -match 'Nothing called|Unexpected PowerFlow') { throw "Topic $topic" }
}
& { . "$PSScriptRoot/focused-help.ps1" -Records $rows }
& { . "$PSScriptRoot/preference-help.ps1" }
& { . "$PSScriptRoot/module-help.ps1" -Records $rows }
$guide=Get-HelpText { pfw -h pmx console }
if ($guide -notmatch 'Ctrl\+O' -or $guide -notmatch 'guest handles login' -or $guide -notmatch 'pmx console --check') { throw 'Console guidance' }
if ((Get-HelpText { pfw help srv info }) -notmatch 'srv <name> info') { throw 'Server argument order' }
if ((Get-HelpText { pfw help 'noSuchThing$(pmx)' }) -notmatch 'Nothing called') { throw 'Unknown topic' }
if ((Get-HelpText { pfw help chmod }) -notmatch 'chmod') { throw 'Lesson' }
foreach ($pair in @(@('pfw help pmx ','console'),@('pfw -h pmx ','console'),@('pmx pool ','mv'),@('pmx -','-tsm'),@('pmx -ts ','-m'),@('pfw edit ','profile'))) {
    $line=$pair[0]
    if ($pair[1] -notin (TabExpansion2 $line $line.Length).CompletionMatches.CompletionText) { throw "Completion $line" }
}
$script:PmxVisiblePools=@{Expires=[datetime]::UtcNow.AddSeconds(10);Paths=@('Team/Visible')}
$line='pmx pool mv 205 Te'
if ('Team/Visible' -notin (TabExpansion2 $line $line.Length).CompletionMatches.CompletionText) { throw 'Visible pool completion' }
$script:PmxVisiblePools.Expires=[datetime]::UtcNow.AddSeconds(-1)
if ('Team/Visible' -in (TabExpansion2 $line $line.Length).CompletionMatches.CompletionText) { throw 'Expired pool completion' }
foreach ($width in 40,60,80,120) {
    $script:measuredWidth=$width
    function Get-PFTerminalCapabilities { @{Width=$script:measuredWidth;Color=$false;Unicode=$false;Box=$false} }
    $text=Get-HelpText { pfw help }
    if ($text -notmatch '\bNavigation\b' -or $text -notmatch 'Command manual') { throw "Missing manual headings at $width" }
    if ($text -match '\x1b' -or $text -notmatch 'pmx console --check' -or $text -notmatch 'shell profile') { throw "Manual $width" }
    foreach ($line in $text.Split("`n")) { if ((Get-PFCells $line) -gt $width) { throw "Overflow $width $line" } }
}
$legacy=@{'pwsh-profile'='shell profile';'pwsh-keys'='shell keys';'set-path'='pc path add'}
if ($IsLinux) { $legacy['pwsh-autologin']='pfw autostart on' }
foreach ($name in $legacy.Keys) {
    if ((Get-HelpText { pfw help $name }) -notmatch $legacy[$name]) { throw "Lookup $name" }
}
& {
    function Get-TempPath { (Get-Location).Path }
    function Test-PFUpdateInteractive { $true }
    function Test-PFHelpBrowserAvailable { $true }
    function fzf {
        $global:LASTEXITCODE=$pickerExit
        if ($badRow) { 'forged'; return }
        $input | Where-Object { $_ -match '^pmx console --check\t' }
    }
    $pickerExit=0
    $detail=Get-HelpText { pfw find }
    if ($detail -match 'Command manual' -or $detail -notmatch 'pmx console --check') { throw 'Picker detail' }
    $check=$rows | Where-Object Id -eq 'pmx:console --check'
    $hash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($check.Id)))
    $preview=Join-Path (Get-TempPath) "powerflow-help/$hash.txt"
    $content=Get-Content -Raw -LiteralPath $preview
    if ($content -notmatch 'Pending-only sockets' -or $content -notmatch 'guest handles authentication') { throw 'Missing preview safety' }
    $cached=$script:PFFinderRows
    if ((Get-HelpText { pfw find }) -cne $detail -or ![object]::ReferenceEquals($cached,$script:PFFinderRows)) {
        throw 'Unchanged picker inputs should reuse the same rows'
    }
    $before=$check.Note
    try {
        $check.Note="Updated warning`e]52;c;hidden`a"
        $null=Get-HelpText { pfw find }
        $content=Get-Content -Raw -LiteralPath $preview
        if ([object]::ReferenceEquals($cached,$script:PFFinderRows)) { throw 'Finder retained stale rows' }
        if ($content -notmatch 'Updated warning' -or $content -match 'hidden|\x1b') { throw 'Stale or unsafe finder preview' }
    } finally { $check.Note=$before }
    if ((Get-HelpText { pfw find }) -cne $detail -or (Get-Content -Raw -LiteralPath $preview) -match 'Updated warning') { throw 'Restored preview' }
    $pickerExit=130
    if (Get-HelpText { pfw find }) { throw 'Picker cancellation' }
    $pickerExit=1
    if ((Get-HelpText { pfw find }) -notmatch 'No command matched') { throw 'Picker no match' }
    $pickerExit=2
    if ((Get-HelpText { pfw find }) -notmatch 'valid command') { throw 'Picker failure' }
    $pickerExit=0
    $badRow=$true
    if ((Get-HelpText { pfw find }) -notmatch 'valid command') { throw 'Picker forgery' }
    function Get-TempPath { throw 'Cache unavailable' }
    if ((Get-HelpText { pfw find }) -notmatch 'Command manual') { throw 'Picker fallback' }
}
Register-PFCommand -Name 'test-late-entry' -Section 'test' -Synopsis 'Cache invalidation'
if ($script:PFFinderRows) { throw 'Stale finder rows after registration' }
if ('test-late-entry' -notin (Get-PFHelpBrowserRows).Name -or 'test-late-entry' -notin (Get-PFHelpNavigation).Labels) { throw 'Stale catalogue' }
Write-Host "Verified $($rows.Count) help records and $($expected.Count) independent cases on $script:PowerFlowOS."
