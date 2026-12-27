# Project only executable spellings into the manual. Historical terms stay
# searchable by exact lookup without becoming commands or primary examples.
function Set-PFActionName {
    param($Row,[string]$Syntax,[string[]]$Short=@(),[string]$Summary,[string]$Example)
    if (!$Row) { return }
    $name=($Syntax -split ' [\[<]',2)[0]
    $Row.Hints=@(@($Row.Hints)+@($Row.Name)+@($Row.Aliases) | Where-Object { $_ -and $_ -ne $name -and $_ -notin $Short } | Select-Object -Unique)
    $Row.Name=$name
    $Row.Syntax=$Syntax
    $Row.Aliases=$Short
    if ($Summary) { $Row.Synopsis=$Summary }
    $Row.Example=$Example
}

function Merge-PFAction {
    param($Rows,$Index,$Destination,[string[]]$Sources)
    $row=$Index[$Destination]
    if (!$row) { return }
    foreach ($source in $Sources) {
        $old=$Index[$source]
        if (!$old -or $row -eq $old) { continue }
        $row.Hints+=@($old.Name)+@($old.Hints)+@($old.Aliases)
        [void]$Rows.Remove($old)
    }
}

function Set-PFActionNames {
    param($Rows)
    $index=@{}
    foreach ($r in $Rows) { $index[$r.Id]=$r }
    $root=$script:PFShortNames | Select-Object -First 1
    if (Test-PFTaskName tab) {
        Set-PFActionName $index['open-nt'] 'tab new [shell]' @() 'Open a tab in the current folder. Defaults to PowerShell.' 'tab new'
        Set-PFActionName $index['open-t'] 'tab go <1–9>' @() 'Switch to a numbered tab or tmux window' 'tab go 3'
        Set-PFActionName $index['next-t'] 'tab next'
        Set-PFActionName $index['prev-t'] 'tab prev' @() 'Switch to the previous tab or tmux window'
        Set-PFActionName $index['close-t'] 'tab close <1–9>' @() 'Request closure of a verified tab or window'
    }
    if ($index['close-t'] -and $script:PowerFlowOS -eq 'windows') {
        $index['close-t'].Note='Unavailable here. Windows Terminal cannot verify the target. Select it, save work and close it manually.'
    }
    Set-PFActionName $index['close-ct'] 'exit' @() 'Leave the current shell'
    Set-PFActionName $index.clr 'clear' @('clr') 'Clear the display'
    $term=if (Test-PFTaskName terminal) { 'terminal' } elseif (Test-PFTaskName term) { 'term' }
    $compact=$term -eq 'terminal' -and (Test-PFTaskName term)
    if ($index['send-keys']) {
        $index['send-keys'].Section='🪟 TERMINAL'
        if ($term) { Set-PFActionName $index['send-keys'] "$term send <keys>" @(if ($compact) { 'term send' }) 'Simulate typing in the focused terminal' }
    }
    if (Test-PFTaskName wslo) {
        Set-PFActionName $index['open-ubuntu'] 'wslo' @() 'Request the unique visible Ubuntu profile'
        Set-PFActionName $index['open-wsl-simple'] 'wslo <profile>' @() 'Request a specific Windows Terminal profile' 'wslo "Demo Linux"'
        $index['open-wsl-simple'].Name='wslo <profile>'
        $index['open-wsl-simple'].Note='Use the copied cd command after opening. The working folder is not changed automatically.'
        $Rows.Add((New-PFHelpAction 'wslo --shortcut' 'Manage optional typed expansion' 'wslo --shortcut <on|off|status>' -Platform Windows -Section $index['open-ubuntu'].Section -Note 'Opt in only if you do not use the Linux open command through WSL. Scripts should use wslo.'))
        if ($script:PFWslShortcutActive) {
            $index['open-ubuntu'].Aliases=@('wsl open')
            $index['open-wsl-simple'].Aliases=@('wsl open <profile>')
        }
    }
    if (Test-PFTaskName pc) {
        Set-PFActionName $index['pc-whoami'] 'pc status' @() 'Inspect machine health'
        foreach ($verb in 'system','ram','power','crashes','bios') {
            $r=$index["pc-whoami --$verb"]
            Set-PFActionName $r ($r.Syntax -replace "^pc-whoami --$verb","pc $verb")
        }
        Set-PFActionName $index['pc-cap'] 'pc cap' @() 'Read the CPU limit'
        $index['pc-cap'].Effect='READ'
        $index['pc-cap'].Note=''
        $Rows.Add((New-PFHelpAction 'pc cap set' 'Set the CPU limit' 'pc cap set <percent>' -Effect CHANGE -Section $index['pc-cap'].Section -Note 'Use 5–100. May require elevated access. Use pc cap restore to undo.'))
        Set-PFActionName $index['pc-cap restore'] 'pc cap restore'
        Set-PFActionName $index['pc-name'] 'pc rename <name>'
        $index['pc-name'].Note='Check the requested hostname before confirming. The legacy --force option bypasses confirmation.'
        Set-PFActionName $index.shutdown 'pc shutdown <duration>' @('s') 'Schedule shutdown in 10 minutes to 6 hours'
        $index.shutdown.Note='Save work first. Use pc shutdown cancel to cancel.'
        Set-PFActionName $index['shutdown cancel'] 'pc shutdown cancel' @('s c')
    }
    # Leave shipped settings groups reachable through their original child keys.
    $prefs=@{}
    if (Test-PFTaskName shell) {
        $prefs['keys']='shell keys [--rebind] [--educate]'
        $prefs['edit profile']='shell profile'
        $prefs['edit starship']='shell prompt'
        $prefs.bash='shell bash'
    }
    if ($term) {
        $prefs['edit terminal']="$term settings"
        $prefs['font install']="$term font install"
        $prefs['font status']="$term font status"
    }
    if (Test-PFTaskName pc) {
        $prefs['path add']='pc path add <folder> [--system]'
        $prefs.system='pc settings [setting]'
        $prefs['startup apps']='pc startup'
        foreach ($verb in 'list','open','add') { $prefs["startup apps $verb"]="pc startup $verb"+$(if ($verb -eq 'add') { ' <path>' }) }
    }
    foreach ($key in $prefs.psbase.Keys) {
        $r=$index["$root $key"]
        if (!$r) { continue }
        $short=@(if ($compact -and $prefs[$key] -like 'terminal *') { $prefs[$key] -replace '^terminal ','term ' })
        if ($key -eq 'startup apps' -and $startupAliases.Count) { $short=@('startup') }
        $previousSyntax=$r.Syntax
        Set-PFActionName $r $prefs[$key] $short
        if ($previousSyntax -ne $r.Id) { $r.Hints+=$previousSyntax }
    }
    if ($root) {
        Set-PFActionName $index['powerflow-uninstall'] "$root uninstall" @() 'Review removal of the installed profile'
        $index['powerflow-uninstall'].Note='Requires a verified installation and explicit confirmation. Tool removal is a separate choice.'
    }

    $file=if (Test-PFTaskName file) { 'file' } elseif (Test-PFTaskName f) { 'f' }
    if ($file) {
        $folder=$index.mvf.Section
        $index.cut=New-PFHelpAction 'cut' 'Hold one path for a later move' -Section $folder -Child move -Effect CHANGE -Note 'Use put in the destination folder or cancel to forget the held item.'
        $index.move=New-PFHelpAction 'move' 'Move now. A destination is required' -Section $folder -Child move -Effect WRITE -Note 'Check the destination. -n prevents overwrite. -f can replace files without asking.'
        $Rows.Add($index.cut); $Rows.Add($index.move)
        $verbs=@{
            'copy-file'='copy <path>'; 'paste-file'='paste [destination]'; mvf='status'; cut='cut <source>'
            move='move <sources…> <destination>'; 'mv-t'='put'; 'mv-c'='cancel'; rn='rename [path] [--chmod <mode>]'; del='delete <paths…>'
        }
        foreach ($id in $verbs.Keys) {
            $word=$verbs[$id].Split(' ')[0]
            $alias=@(if (Test-PFTaskName f) {
                $abbr=$script:PFFileVerbs.Keys | Where-Object { $script:PFFileVerbs[$_] -eq $word }
                if ($abbr) { "f $abbr" } elseif ($file -ne 'f') { "f $word" }
            })
            Set-PFActionName $index[$id] "$file $($verbs[$id])" $alias
            if ($file -ne 'f' -and (Test-PFTaskName f)) { $index[$id].Hints+="f $word" }
        }
        $index['mv-t'].Synopsis='Move the held item into this folder'
        $index['mv-c'].Synopsis='Forget the held item without moving it'
        $index.del.Synopsis='Delete named items. Directories require -r.'
        $index.rn.Synopsis='Rename interactively with fzf'
        $index.mvf.Synopsis='Check the held move'; $index.mvf.Effect='READ'; $index.mvf.Note=''
        $index['mv-t'].Note="Check the held source after a conflict. Use $file cancel to forget the move."
        $index['copy-file'].Synopsis='Copy a file path to the clipboard'
        $index['copy-file'].Example=$file+' copy "My report.txt"'
    }
    if ($index.here) {
        Set-PFActionName $index['copy-pwd'] 'here copy' @('here c')
        Set-PFActionName $index['open-pwd'] 'here open' @('here o')
        $index['open-pwd'].Section=$index.here.Section
    }
    if ($index.nav) {
        Set-PFActionName $index['nav b'] 'nav bookmark go <name>' @('nav b') 'Jump to a saved folder'
        $index['nav b'].Note='Use nav list to browse.'
        Set-PFActionName $index['nav b .'] 'nav bookmark save [name]' @('nav b .')
        $index['nav b .'].Note='Reusing a name replaces its saved destination.'
        Set-PFActionName $index['nav cb'] 'nav bookmark add <name>' @('nav cb')
        Set-PFActionName $index['nav db'] 'nav bookmark remove <name>' @('nav db')
        Set-PFActionName $index['nav rb'] 'nav bookmark rename <old> <new>' @('nav rb')
        Set-PFActionName $index['nav --anchor'] 'nav anchors add <path> [name] [aliases…]' @('nav anchors a')
        Set-PFActionName $index['nav anchors rm'] 'nav anchors remove <name>' @('nav anchors rm')
        $index['nav anchors rm'].Hints+='nav anchor remove','nav anchor d','nav anchor delete'
        Set-PFActionName $index['nav roots rm'] 'nav roots remove <path>' @('nav roots rm')
    }

    $git=if ($root) { "$root git" } elseif (Test-PFTaskName pgit) { 'pgit' }
    if ($git -and $script:PFGitUI) {
        $pgit=Test-PFTaskName pgit
        $section=$index['git-s'].Section
        $Rows.Add((New-PFHelpAction $git 'Run an installed Git command' "$git <args…>" -Section $section -Note 'Use native git for redirects and binary streams. Shortcuts apply only when free. Use --ui if Git owns ui.'))
        foreach ($pair in $script:PFGitShortcuts.GetEnumerator()) {
            $native=$pair.Value
            # Discovery is passive. Never recommend an abbreviation that a
            # repository-local Git alias or an external helper might own.
            $alt=@(if ($pgit -and $root) { "pgit $native" })
            $terms=@("$git $($pair.Key)")
            if ($pgit) { $terms+="pgit $($pair.Key)" }
            $effect=if ($native -in 'status','log','diff','show','blame') { 'READ' } else { 'GIT' }
            $Rows.Add((New-PFHelpAction "$git $native" "Run git $native with your arguments" "$git $native [args…]" -Aliases $alt -Hints $terms -Section $section -Effect $effect -Id "native-git:$native"))
        }
        $tails=@{'git-bd'=' <name>'; 'git-bd-force'=' <name>'; 'git-c.sb'=' [label [suffixOrCommit]]'; 'git-rb'=' <commit> [--force]'; 'git-f'=' [--include-ignored] [--include-lockfiles]'}
        foreach ($pair in $script:PFGitUI.GetEnumerator()) {
            $verb=$pair.Key; $id=$pair.Value
            $abbr=$script:PFGitUIShort.Keys | Where-Object { $script:PFGitUIShort[$_] -eq $verb }
            $alternate=@(if ($pgit) { "pgit ui "+$(if ($abbr) { $abbr } else { $verb }) })
            Set-PFActionName $index[$id] "$git ui $verb$($tails[$id])" $alternate
            if ($pgit) { $index[$id].Hints+="pgit ui $verb" }
            if ($abbr) { $index[$id].Hints+="$git ui $abbr" }
        }
        $index['git-bd-force'].Note="Can discard unmerged work without a second prompt. Try $git ui branch delete first."
        Merge-PFAction $Rows $index 'git-stash' 'git-sh'
    }
    foreach ($pair in @{github='gh-l';'github org'='gh-l-org';'github token status'='gh-l-status';'github token reset'='gh-l-reset';release=@('git-rl','git-release');'storage report'='pc-whoami --storage';'storage big'='disk-big'}.GetEnumerator()) {
        Merge-PFAction $Rows $index $pair.Key $pair.Value
    }
    if ($index.release) { $index.release.Note+=' Legacy help flags open setup. Read release help for documentation.' }
    if ($index['installed-apps']) {
        Set-PFActionName $index['installed-apps'] 'storage apps browse' @() 'Browse installed applications by size'
        $index['installed-apps'].Note='Choose a size band. Use storage apps -o --measure for measured totals. Esc cancels.'
        $index['storage apps'].Hints+='installed-apps -o','i-a -o'
    }
    if (Test-PFTaskName room) {
        Merge-PFAction $Rows $index 'team-room list' 'team-room'
        Set-PFActionName $index['team-room list'] 'room list' @('room ls')
        Set-PFActionName $index['team-room <name>'] 'room show <name>'
        foreach ($verb in 'start','stop') { Set-PFActionName $index["team-room $verb"] "room $verb <name> [--all]" }
        Set-PFActionName $index['team-room help'] 'room help' @('room -h')
    }
    if (Test-PFTaskName teach) { Set-PFActionName $index['linux-lessons'] 'teach [mode]' @() 'Set lesson mode to full, hint or off' }
    foreach ($r in $Rows) {
        if ($script:PFShortNames.Count -eq 2 -and ($r.Name -eq 'pfw uninstall' -or $r.Name -match '^pfw git(?: |$)')) {
            foreach ($form in @($r.Name)+$r.Aliases+$r.Hints) {
                if ($form -like 'pfw *') { $r.Hints+=($form -replace '^pfw ','powerflow ') }
            }
        }
        $seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        $r.Hints=@(foreach ($term in $r.Hints) {
            if ($term -and $term -notin $r.Aliases -and $term -ne $r.Name -and $seen.Add($term)) { $term }
        })
        if ($r.Id -notlike 'pmx:*' -and $r.Id -notlike 'yubi*' -and $r.Name -notin $script:PFShortNames) {
            $terms=@($r.Name,$r.Syntax)+$r.Aliases+$r.Hints
            if ($r.Id -eq $r.Name -and $r.Search) { $terms+=$r.Search }
            $r.Search=$terms -join ' '
        }
    }
}
