# Runs inside the isolated compatibility profile. No editor, installer or login hook.
$ErrorActionPreference='Stop'
function Get-PFTerminalCapabilities { @{Width=$script:prefWidth;Color=$false;Unicode=$false;Box=$false} }
function Get-StartupEntry { throw 'Unexpected lookup' }
function Get-LoginLaunchState { throw 'Unexpected login lookup' }
function Get-SysConfigOptions { throw 'Unexpected settings lookup' }
function Get-LatestPowerFlowVersion { throw 'Unexpected version lookup' }
function Open-Editor { throw 'Unexpected editor' }
function Get-PFReleaseCatalogue { throw 'Unexpected catalogue' }
function Get-TempPath { throw 'Unexpected file' }
$script:prefWidth=120
$expect=[ordered]@{
    update=@('pfw check','pfw update','--yes','pfw reminders','pfw recovery','powerflow-update','pfw new')
    edit=@('pfw edit profile','pwsh-profile','pfw edit starship','pwsh-starship')
    startup=@('pfw startup apps list','pfw startup apps add <path>','Enter','Ctrl+D','Ctrl+O','Esc','start-folder')
    system=@('pfw system','pwsh-config','pfw keys','--educate','--rebind','pfw path add','--system','pfw font status','pfw font install','powerflow-uninstall')
}
if ($IsLinux) { $expect.startup+=@('pfw autostart on','pfw autostart off','pwsh-autologin','pfw bash','SSH') }
else { $expect.edit+=@('pfw edit terminal','pwsh-settings') }
foreach ($topic in $expect.Keys) {
    $text=Get-HelpText { pfw -h pfw $topic }
    if ($text -match 'Matching commands|No matching|pmx console|shutdown' -or !$text.Contains('pfw -h pfw')) { throw "Wrong focus for $topic" }
    if ($text -cne (Get-HelpText { powerflow help "powerflow $topic" })) { throw "Alternate prefix $topic" }
    foreach ($phrase in $expect[$topic]) { if (!$text.Contains($phrase)) { throw "Missing $topic phrase $phrase" } }
    if (($IsLinux -and $text.Contains('edit terminal')) -or ($IsWindows -and $text.Contains('pwsh-autologin'))) { throw 'Unavailable preference' }
}
foreach ($key in 'pfw','powerflow') {
    $query="pfw help $key "
    $forms=(TabExpansion2 $query $query.Length).CompletionMatches.CompletionText
    foreach ($form in 'font status','font install','path add','system','edit','update','startup') {
        if ($form -notin $forms) { throw "Lost completion $form" }
    }
    $query="pfw help $key e"
    if (((TabExpansion2 $query $query.Length).CompletionMatches.CompletionText -join ',') -cne 'edit') { throw 'Edit completion' }
    $query="pfw -h $key startup "
    if ('apps' -notin (TabExpansion2 $query $query.Length).CompletionMatches.CompletionText) { throw 'Startup completion' }
}
if ((Get-HelpText { pfw help pfw edti }) -notmatch 'pfw -h pfw edit') { throw 'Preference spelling recovery' }
$short=Get-HelpText { Show-PFShortHelp }
foreach ($phrase in 'pfw check','Check without installing','pfw reminders','Update preferences','Recovery menu') {
    if (!$short.Contains($phrase)) { throw "Broken shortcut summary $phrase" }
}
foreach ($script:prefWidth in 40,60,80,120) {
    foreach ($key in 'pfw','pfw update','pfw edit','pfw startup','pfw system') {
        $page=Get-HelpText { pfw help $key }
        foreach ($line in $page.Split("`n")) { if ((Get-PFCells $line) -gt $script:prefWidth) { throw "Overflow $key $line" } }
    }
}
& {
    $script:prefWidth=40
    $raw=[pscustomobject]@{Name="Sample`e[31m App";State='disabled';Source='Applications';Command='example --long-option longer-argument';Scope='machine'}
    function Get-StartupEntry { $raw }
    function Set-StartupEntryState { throw 'Changed startup in list mode' }
    function Remove-StartupEntry { throw 'Deleted startup in list mode' }
    function fzf { throw 'Started picker in list mode' }
    $output=Get-HelpText { pfw startup apps list }
    if ($output -match '\x1b' -or $output -notmatch 'Sample App' -or $output -notmatch '\[off\]' -or $output -notmatch '\[admin\]') { throw 'Startup display' }
    foreach ($line in $output.Split("`n")) { if ((Get-PFCells $line) -gt 40) { throw "Startup overflow $line" } }
    $lines=@("0`tSample App","1`tOther")
    foreach ($key in '','ctrl-d','ctrl-o') {
        $choice=Resolve-PFStartupChoice $lines @($key,$lines[0])
        if (!$choice -or $choice.Index -ne 0 -or $choice.Key -cne $key) { throw "Lost picker key $key" }
    }
    foreach ($bad in @(@('','0'),@('ctrl-x',$lines[0]),@('',"0`tforged"),@('',"-1`tOther"),@('',"100`tOther"),@('',$lines[0],$lines[1]))) {
        if (Resolve-PFStartupChoice $lines $bad) { throw 'Accepted forged picker row' }
    }
    function Get-LoginLaunchState { 'off' }
    function Test-SysConfigSupported { $true }
    function Get-SysConfigOptions { [pscustomobject]@{Key='hostname';Label='System name';Current='example';Kind='text'} }
    function Get-PFFolderPreference { 'auto' }
    function Complete-SysConfigChange { throw 'Unexpected change' }
    $settings=Get-HelpText { pfw system }
    if ($settings -notmatch 'hostname' -or $settings -notmatch 'user-folders' -or $settings -notmatch 'example') { throw 'System summary' }
    $PROFILE='missing-test-profile'
    $status=Get-HelpText { pfw status }
    if ($status -match 'Profile Loaded' -or $status -notmatch 'Profile file +Missing') { throw 'Profile presence' }
    foreach ($line in ($settings+"`n"+$status).Split("`n")) { if ((Get-PFCells $line) -gt 40) { throw "Settings overflow $line" } }
    function Enable-LoginLaunch { throw 'Status wrote a login hook' }
    function Disable-LoginLaunch { throw 'Status removed a login hook' }
    if ($IsLinux -and (Get-HelpText { pfw autostart }) -notmatch 'pfw autostart on') { throw 'Explicit login direction' }
}
Write-Host 'Verified four offline PowerFlow topics, aliases, startup rows and terminal widths.'
