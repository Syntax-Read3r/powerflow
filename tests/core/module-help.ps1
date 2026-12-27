# Loaded inside the disposable profile by help-actions.ps1.
param($Records)
function Get-StorageVolume { throw 'Help inspected volumes' }
function Get-TeamRoomState { throw 'Help inspected rooms' }
function Get-ContainerEngineInfo { throw 'Help checked an engine' }
function Get-LessonMode { throw 'Help read a preference' }
function Get-PFServers { throw 'Help opened private data' }
function git { throw 'Help invoked Git' }
function gh { throw 'Help invoked the GitHub CLI' }
function Get-PFTerminalCapabilities { @{Width=80;Color=$false;Unicode=$false;Box=$false} }

$expectedTasks=@{
    dkr='logs stores'; pman='logs stores'; yubi='setup ssh reset'; srv=''
    storage='apps big'; health='vitals'; 'team-room'=''; git='branches history rollback'
    github='token stale'; release='setup'; projects=''; nav='roots anchors bookmarks'
    'file-ops'='listing clipboard move'; lesson='archives disk files network permissions processes text'
    shell='environment jobs'; tabs=''
}
if ($IsWindows) { $expectedTasks.wsl='' }
# Check the shipped examples against the independent task list on each platform.
# Each task below must also render offline and resolve through completion.
$history=Get-Content -LiteralPath "$repo/components/core/releases.json" -Raw | ConvertFrom-Json
$guides=@(($history.releases | Where-Object version -eq '5.9.91').features.commands.example)
$expectedGuides=@(foreach ($key in $expectedTasks.Keys) {
    foreach ($task in $expectedTasks[$key].Split(' ')) { if ($task) { "pfw help $key $task" } }
})
if (!$guides.Count -or (Compare-Object $expectedGuides $guides -CaseSensitive)) { throw 'Focused help release examples do not match task pages' }
$navigation=Get-PFHelpNavigation
if ($IsLinux -and $navigation.Topics.ContainsKey('wsl')) { throw 'Windows-only page on Linux' }
foreach ($key in $expectedTasks.Keys) {
    $family=$navigation.Topics[$key]
    $tasks=@($family | Where-Object { !$_.Direct })
    if (!$family -or (@($tasks.Key | Sort-Object) -join ' ') -ne (($expectedTasks[$key].Split(' ') | Sort-Object) -join ' ')) { throw "Task membership $key" }
    $group=$navigation.Parents | Where-Object Key -eq $key
    if (Compare-Object @($group.Rows.Id) @($family.Rows.Id)) { throw "Missing or duplicate member in $key" }
    $overview=Get-HelpText { pfw help $key }
    if ($overview -notmatch 'PowerFlow /' -or $overview -notmatch 'pfw find') { throw "Overview $key" }
    $bad=Get-HelpText { pfw help $key 'unknown-marker' }
    if ($bad -match 'unknown-marker|pmx tree' -or $bad -notmatch "pfw -h $key") { throw "Unsafe recovery $key" }
    foreach ($page in $tasks) {
        $name=$page.Key
        $guide=Get-HelpText { pfw help $key $name }
        if ($guide -cne (Get-HelpText { powerflow -h "$key $name" }) -or $guide -match 'No matching' -or !$page.Rows.Count) { throw "Focus $key $name" }
        if ($name -notin (Complete-PFHelpTopic $key '')) { throw "Tab $key $name" }
        if ($key -ne 'lesson' -and $guide -notmatch "pfw -h $key") { throw "Return $key $name" }
    }
}
$checks=@{
    'dkr stores'='networks'; 'pman store'='pods'; 'dkr logs'='--tail'; 'pman logs'='--raw'
    'srv'='Ctrl\+D'; 'srv info'='srv <name> info'; 'yubikey reset'='hardware-backed SSH'
    'health'='shutdown cancel'; 'pc-whoami --ram'='--min'; 'pc-whoami --crashes'='--export'; 's c'='shutdown cancel'; 'health vitals'='pc-whoami --system'
    'storage apps'='installed-apps'; 'storage big'='disk-big'; 'team-room'='--all'
    'git branches'='git-bd-force'; 'git rollback'='grba'; 'git history'='clipboard'
    'github token'='GITHUB_TOKEN'; 'github stale'='--older-than'; 'release setup'='git-rl -h'
    'projects'='Node.js'; 'create-n'='npm'; 'nav roots'='nav roots reset'; 'nav anchors'='--start-repo'
    'll'='-lh'; 'd-b'='--path'; 'i-a'='--measure'; 'nav bookmarks'='nav b \.'; 'file-ops listing'='-lh'; 'file-ops move'='mv-c'
    'file-ops clipboard'='paste-file'; 'shell jobs'='fg'; 'shell environment'='source'
    'tabs'='close-ct'; 'lesson chmod'='DIRECTORY'; 'lesson files'='5 lesson'
}
foreach ($q in $checks.Keys) {
    $out=(Get-HelpText { pfw help $q }) -replace '\s+',' '
    if ($out -notmatch $checks[$q]) { throw "Content $q -> $out" }
}
foreach ($legacyForm in 'git-rl -h','git-release -h','git-rl --show-setup-prompt') {
    $detail=Get-HelpText { pfw help $legacyForm }
    if ($detail -match '\bPUSH\b' -or $detail -notmatch 'release setup') { throw "Setup effect $legacyForm" }
}
if ((Get-HelpText { pfw help dkr stores }) -match '\bpods\b' -or (Get-HelpText { dkr help }) -match '\bpods\b') { throw 'Docker pods' }
if ((Get-HelpText { pfw help yubi reset }) -match '(?m)^  yubi (setup|status)\s+\(') { throw 'Reset scope' }
foreach ($aliasPair in @(@('yubikey reset','yubi reset'),@('l files','lesson files'),@('z roots','nav roots'),@('create-n','projects'))) {
    if ((Get-HelpText { pfw help $aliasPair[0] }) -cne (Get-HelpText { pfw help $aliasPair[1] })) { throw "Active alias $aliasPair" }
}
if ((Get-HelpText { pfw help files }) -cne (Get-HelpText { pfw help lesson files })) { throw 'Lesson filter drift' }
foreach ($pair in $script:PF_Lessons.GetEnumerator()) {
    if ((Get-HelpText { pfw help lesson $pair.Key }) -cne (Get-HelpText { pfw help lesson $pair.Value.Brother })) { throw "Lesson $($pair.Key)" }
}
if ((Get-HelpText { pfw help '......' }) -notmatch 'Nothing called') { throw 'Unregistered dots' }
if (!(Get-HelpText { srv help }) -or !(Get-HelpText { storage help }) -or !(Get-HelpText { team-room help })) { throw 'Native help' }
foreach ($line in 'pfw help git br','pfw -h yubi re','pfw help lesson ch','powerflow help nav anc','pfw help l ch','pfw help z ro','pfw help git branches ','pfw help tabs ','pfw help dkr logs ') {
    $options=(TabExpansion2 $line $line.Length).CompletionMatches
    if (!$options.Count -or @($options | Where-Object ResultType -like 'Provider*').Count) { throw "Tab $line" }
}
Write-Host "Verified focused guides for $($expectedTasks.Count) additional owners."
