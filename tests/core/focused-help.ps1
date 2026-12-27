# Runs inside command-compatibility's clean profile. Never resolve a VM or contact a host.
param($Records)
$ErrorActionPreference='Stop'
function Get-PmxIdRegisters { throw 'Read private register' }
function Invoke-PmxConsoleQuery { throw 'Console query' }
function Get-PmxConsoleInventory { throw 'Console inventory' }
function Get-PmxIdCompletion { throw 'Live completion' }
function Get-PFServers { throw 'Server lookup' }
function Get-TempPath { throw 'Preview requested without a finder' }
function fzf { throw 'Picker requested' }
function Get-PFTerminalCapabilities { @{Width=$script:focusWidth;Color=$false;Box=$false;Unicode=$false} }
function Get-Choices([string]$Line,[int]$Cursor=$Line.Length) {
    (TabExpansion2 $Line $Cursor).CompletionMatches.CompletionText
}
$script:focusWidth=120
# Validate independent expectations against a copy as well as against the real records.
function Test-FocusCatalogue($Items) {
    $owners=@{}
    foreach ($item in $Items) {
        foreach ($key in @($item.Name)+$item.Aliases) {
            if (!$key) { continue }
            if ($owners[$key] -and $owners[$key] -ne $item.Id) { return $false }
            $owners[$key]=$item.Id
        }
    }
    $forms=@($Items | Where-Object Id -like 'pmx:console*')
    $examples=@('pmx console','pmx console 102','pmx console lab-web','pmx console --check')
    if ($forms.Count -ne 4 -or (Compare-Object $examples $forms.Example)) { return $false }
    foreach ($form in $forms) {
        if ($form.GroupHint -notmatch 'without typing' -or $form.GroupHint -notmatch 'guest handles authentication') { return $false }
    }
    $true
}
if (!(Test-FocusCatalogue $Records)) { throw 'Conflict in active catalogue' }
if (Test-FocusCatalogue @($Records | Where-Object Id -ne 'pmx:console <name>')) { throw 'Missing name form passed' }
foreach ($fault in 'Example','Aliases','GroupHint') {
    $copy=@(foreach ($r in $Records) {
        if ($r.Id -ne 'pmx:console --check') { $r; continue }
        $bad=$r.PSObject.Copy()
        $bad.$fault=switch ($fault) { Example { 'pmx console --fake' } Aliases { 'pmx vm list' } GroupHint { '' } }
        $bad
    })
    if (Test-FocusCatalogue $copy) { throw "Escaped $fault drift" }
}
foreach ($value in @($null,42,([pscustomobject]@{name='secret-marker'}),"pmx`u{200B}console","pmx`nconsole",@('pmx','console'))) {
    $answer=Get-HelpText { pfw help $value }
    if ($answer -notmatch 'Invalid help topic|Supply one argument' -or $answer -match 'secret-marker') { throw 'Unsafe help input' }
}
$guide=Get-HelpText { pfw help pmx console }
foreach ($root in 'pfw','powerflow') {
    foreach ($flag in 'help','-h') {
        foreach ($terms in @(@('pmx','console'),@('PMX','Console'),@('pmx console'))) {
            if ((Get-HelpText { & $root $flag @terms }) -cne $guide) { throw "Focus differs for $root $flag $terms" }
        }
        $choices=@(Get-Choices "$root $flag pmx co")
        if (($choices -join ',') -cne 'console,config') { throw "Unexpected PMX topics [$choices]" }
        if ((@(Get-Choices "$root $flag pmx console ") -join ',') -cne '--check') { throw 'Expected only the literal check action after console' }
        $labels=@(Get-Choices "$root $flag ")
        if ($labels -match '[<> ]' -or 'file-ops' -notin $labels -or '...' -notin $labels -or 'pf' -notin $labels) { throw 'Unsafe or missing root suggestions' }
        if (($IsWindows -ne ('wsl' -in $labels)) -or 'op' -in $labels) { throw 'Incorrect availability' }
    }
}
if ('console' -notin (Get-Choices 'pfw help PMX Cons trailing' 17)) { throw 'Cursor in middle' }
if ('"pmx console"' -notin (Get-Choices 'pfw -h "pmx cons')) { throw 'Unfinished quote' }
if ('--check' -notin (Get-Choices 'pfw help "pmx console" -')) { throw 'Quoted literal action completion' }
if ((Get-PFHelpMatch 'pmx console --check' $Records).Id -ne 'pmx:console --check') { throw 'Check action detail' }
if ('pmx console' -in (Get-Choices 'pfw help srv ')) { throw 'Wrong parent' }
foreach ($word in 'READ','SESSION','active','guest handles login','Ctrl+O','without typing','Pending','Missing','Unknown','login prompt','root','socket','Esc','unique','fzf') {
    if (!$guide.Contains($word)) { throw "Missing console text $word" }
}
if ([regex]::Matches($guide,'\bSESSION\b').Count -ne 3 -or [regex]::Matches($guide,'\bREAD\b').Count -ne 1 -or
    $guide -match 'pmx (vm|disk|pool)|clone') { throw 'Console effects or scope' }
$miss=Get-HelpText { pfw -h pmx consoel }
if ($miss -notmatch 'pfw -h pmx console' -or $miss -match 'consoel|SESSION') { throw 'Scoped spelling guidance' }
if ((Get-HelpText { pfw -h srv console }) -notmatch 'pfw -h srv') { throw 'Wrong server recovery' }
foreach ($text in 'pmx -tss','pmx -t -t','pmx tree -j -t','pmx tree --cpu -c','pmx -C','pmx console dummy-marker','pmx con*','pmx console --wrong','pmx console --CHECK','dummy-marker') {
    $message=Get-HelpText { pfw help $text }
    if ($message -notmatch 'Nothing called|No matching|Invalid' -or $message -match 'dummy-marker|SESSION|--show-native') { throw "Accepted or disclosed $text" }
}
foreach ($text in 'pmx -t','pmx -tsmc','pmx -t storage','pmx -t -s -m -c','pmx tree -t','PMX tree --cpu','pmx -c') {
    if ((Get-PFHelpMatch $text $Records).Id -ne 'pmx:tree') { throw "Lost $text" }
}
$groups=@(Get-PmxHelpTopics $Records)
if (($groups.Key -join ' ') -cne 'host console vm guest network pool id config storage disk snapshot zfs') { throw 'Topic order' }
if ((($groups | ForEach-Object { $_.Rows.Count }) -join ',') -ne '3,4,15,44,6,5,14,5,3,7,2,5') { throw 'Topic counts' }
$expected=Get-Content "$PSScriptRoot/fixtures/public-routes.json" -Raw | ConvertFrom-Json
$ids=@($groups.Rows | ForEach-Object { $_.Id.Substring(4) })
if (Compare-Object $expected.pmx $ids) { throw 'Missing or unsupported PMX action' }
foreach ($g in $groups) {
    $page=(Get-HelpText { pfw help pmx $g.Key }) -replace '\s+',' '
    if ($page -notmatch 'pfw -h pmx' -or $page -notmatch 'pmx help') { throw "Lost return route for $($g.Key)" }
    if ($g.Key -eq 'console') { continue }
    foreach ($row in $g.Rows) {
        foreach ($syntax in $row.Syntax) {
            if (!$page.Contains(($syntax -replace '\s+',' '))) { throw "Missing syntax $syntax" }
        }
    }
}
foreach ($case in @(@('pmx guest','Enter passwords only'),@('pmx guest','explicit agent'),@('pmx zfs','Live apply is disabled'),
    @('pmx disk','--destroy'),@('pmx pool','pmx pool mv'),@('pmx pools','ZFS'),@('pmx storage','pmx storage list'))) {
    if (((Get-HelpText { pfw help $case[0] }) -replace '\s+',' ') -notmatch $case[1]) { throw "Missing $case" }
}
foreach ($width in 40,60,80,120) {
    $script:focusWidth=$width
    $page=Get-HelpText { pfw help pmx }
    if ($page -notmatch 'pfw find' -or $page -notmatch 'pmx help' -or $page -notmatch 'Try next') { throw 'Parent navigation' }
    foreach ($line in (Get-HelpText { pfw -h pfw }).Split("`n")) {
        if ((Get-PFCells $line) -gt $width) { throw "Shortcut overflow $width $line" }
    }
    foreach ($text in @($page,(Get-HelpText { pfw -h pmx console }))) {
        if ($text -match '\x1b' -or $text -notmatch '---') { throw 'Plain terminal' }
        foreach ($line in $text.Split("`n")) { if ((Get-PFCells $line) -gt $width) { throw "Overflow $width $line" } }
    }
}
Write-Host 'Verified offline help, active prefix completion, topic membership and all focused PMX forms.'
