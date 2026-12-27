# Run only after a real boot in command-compatibility's disposable process.
& {
    $actions=@(Get-PFHelpBrowserRows)
    $expect=Get-Content -Raw -LiteralPath "$PSScriptRoot/fixtures/command-effects.json" | ConvertFrom-Json
    if ($expect.Count -ne 98) { throw 'Missing command contracts' }
    foreach ($record in $expect) {
        if ($record.platform -and $record.platform -ne $script:PowerFlowOS) { continue }
        if ($record.to -eq 'Retired') {
            foreach ($old in $record.from) {
                if ((Get-PFHelpMatch $old $actions) -or (Get-Command $old -ErrorAction SilentlyContinue)) { throw "Retired name $old" }
            }
            continue
        }
        $target=$record.to -replace ' [\[<].*$',''
        if ($target -eq 'srv') { $target='srv <name> info' }
        if ($target -eq 'wsl open') { $target=$record.short }
        # In this profile native file is deliberately occupied.
        if ($target -like 'file *') { $target=$target -replace '^file ','f ' }
        $hit=Get-PFHelpMatch $target $actions
        if (!$hit) { throw "Missing exact help for $target" }
        if ($record.compat) {
            $shipped=$record.compat -replace ' [\[<].*$',''
            foreach ($prefix in 'powerflow','pfw') {
                if ((Get-PFHelpMatch ($shipped -replace '^pfw ',"$prefix ") $actions).Id -ne $hit.Id) { throw "Settings drift $shipped" }
            }
        }
        foreach ($prior in $record.from) {
            if ($prior -match '<' -or ($prior -in 'mv','rm' -and $IsLinux)) { continue }
            $oldAction=Get-PFHelpMatch $prior $actions
            if (!$oldAction -or $oldAction.Id -ne $hit.Id) { throw "Prior name $prior does not point to $target" }
        }
        if ($record.short -and $target -notlike 'wslo*') {
            $short=$record.short -replace ' [\[<].*$',''
            if ((Get-PFHelpMatch $short $actions).Id -ne $hit.Id) { throw "Shortcut drift $short" }
        }
    }
    foreach ($pair in @(@('pfw git ui status','powerflow git ui status'),@('pfw git branch','powerflow git branch'),@('pfw uninstall','powerflow uninstall'))) {
        if ((Get-PFHelpMatch $pair[0] $actions).Id -ne (Get-PFHelpMatch $pair[1] $actions).Id) { throw "Prefix mismatch $pair" }
    }
    if ((Get-PFHelpMatch listfiles $actions).Search -notmatch 'lesson ls') { throw 'Lesson keywords lost' }
    foreach ($q in 'pfw -h tab ','powerflow help tabs ','tab ') {
        $verbs=(TabExpansion2 $q $q.Length).CompletionMatches.CompletionText
        if (($verbs -join ',') -ne 'close,go,new,next,prev') { throw "Unexpected completion $q -> $verbs" }
    }
    foreach ($prefix in 'pfw','powerflow') {
        foreach ($flag in 'help','-h') {
            $output=(& $prefix $flag tab 6>&1) -join ' '
            if ($output -cne ((& $prefix $flag tabs 6>&1) -join ' ') -or $output -match 'open-nt|send-keys|terminal send' -or $output -notmatch 'exit') { throw 'Ordinary tab overview' }
            foreach ($old in 'open-t','open-nt','next-t','prev-t','close-ct') {
                $row=Get-PFHelpMatch $old $actions
                $txt=(& $prefix $flag $old 6>&1) -join ' '
                if (!$txt.Contains($row.Name)) { throw "Legacy lookup $old" }
            }
        }
    }
    if ((Get-PFHelpMatch prev-t $actions).Name -ne 'tab prev' -or (Get-PFHelpMatch next-t $actions).Search -match 'prev-t') { throw 'Direction leakage' }
    foreach ($r in $actions) {
        if (@($r.Hints | Group-Object | Where-Object Count -gt 1).Count) { throw "Duplicate hint $($r.Id)" }
    }
}
& {
    $events=[Collections.Generic.List[string]]::new()
    function pc-whoami { $events.Add("health $args") }
    function pc-cap { $events.Add("cap $args") }
    function pc-name { $events.Add("rename $args") }
    function shutdown { $events.Add("schedule $args") }
    function start-folder { $events.Add("startup $args") }
    function pwsh-keys { $events.Add("keys $args") }
    function pwsh-profile { $events.Add('profile') }
    function pwsh-starship { $events.Add('prompt') }
    function pwsh-font { $events.Add("font $args") }
    function team-room { $events.Add("room $args") }
    function installed-apps { $events.Add("apps $args") }
    function Initialize-DefaultBookmarks {}
    function Add-Bookmark { param($Name) $events.Add("save $Name") }
    function Add-PFAnchor { param($Path,$Name,$Aliases) $events.Add("anchor $Path $Name $Aliases") }
    function copy-pwd { $events.Add('here copy') }
    function open-pwd { $events.Add('here open') }
    pc status
    pc ram huge
    pc cap set 75
    pc cap restore
    pc rename demo
    pc shutdown 30m
    pc shutdown cancel
    pc startup list
    shell profile
    shell prompt
    shell keys --rebind
    terminal font status
    room ls
    room stop demo --all
    storage apps
    storage apps browse
    nav bookmark save demo
    nav bookmark save
    nav anchors add . demo d e
    here c
    here o
    $expected='health |health --ram huge|cap 75|cap restore|rename demo|schedule 30m|schedule cancel|startup list|profile|prompt|keys --rebind|font --status|room list|room stop demo --all|apps -o|apps |save demo|save '+(Split-Path -Leaf $PWD.Path)+'|anchor . demo d e|here copy|here open'
    if (($events -join '|') -cne $expected) { throw "Grouped effects: $($events -join '|')" }
    $count=$events.Count
    foreach ($dot in '.','./','.\') { nav bookmark go $dot 6>$null }
    nav bookmark add 6>$null
    pc cap set restore 6>$null
    room stop 6>$null
    here copy extra 6>$null
    if ($events.Count -ne $count) { throw 'Invalid grouped route executed' }

    $events.Clear()
    function copy-file { param($FilePath) $events.Add("copy $FilePath") }
    function paste-file { $events.Add("paste $args") }
    function rn { $events.Add("rename $args") }
    function mvf { $events.Add("hold $args") }
    function mv-t { $events.Add('put') }
    function mv-c { $events.Add('cancel') }
    function del { $events.Add("delete $args") }
    function Invoke-GnuMove { param($Paths,[switch]$NoClobber) $events.Add("move $NoClobber $Paths") }
    f copy 'my report.txt'
    f cp 'my report.txt'
    f paste 'target folder'
    f st
    f cut 'my report.txt'
    f mv -n -- '-input' target
    f put
    f cancel
    f rn sample
    f del draft
    f delete draft
    f mv only 6>$null
    f del --unknown draft 6>$null
    f del 6>$null
    f de draft 6>$null
    f cut two names 6>$null
    if (($events -join '|') -cne 'copy my report.txt|copy my report.txt|paste target folder|hold |hold -- my report.txt|move True -input target|put|cancel|rename sample|delete draft|delete draft') {
        throw "File effects: $($events -join '|')"
    }
}
Write-Host 'Verified grouped names, exact help, completion and recorded effects.'
