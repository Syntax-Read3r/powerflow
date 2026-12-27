# Domain: Core | File: powerflow.ps1
# Purpose: One dispatcher, help vocabulary and completer for both PowerFlow names.
# Depends: flags.ps1, version.ps1, whats-new.ps1, registry.ps1 and the update adapter.

function Get-PFShortForms {
    @(
        'update', '-u', '--update', 'new', 'check', 'version', '-v',
        'status', 'help', '-h', 'find', 'reminders', 'recovery'
        'keys','edit','path','system','font','startup','git','uninstall'
        if ($script:PowerFlowOS -eq 'linux') { 'autostart','bash' }
    )
}

function Show-PFShortHelp {
    param([switch]$ShortcutsOnly)
    $name=$script:PFShortNames[0]
    $view=Get-PFView
    foreach ($spelling in $script:PFShortNames) {
        $line=''
        foreach ($form in 'update','-u','--update','-v','-h','git','uninstall') {
            $next="$spelling $form"
            if ($line -and $line.Length+3+$next.Length -gt $view.Width) {
                Write-PFLine $line Command $view
                $line=''
            }
            $line+=if ($line) { "   $next" } else { "  $next" }
        }
        Write-PFLine $line Command $view
    }
    Write-PFLine 'Add --yes only to approve installation. The legacy powerflow-update command still works.' Warning $view '  ' '  '
    if ($ShortcutsOnly) { return }
    foreach ($pair in @(
        @('check','Check without installing'),
        @('new [version]','Replay your last upgrade or read one release offline'),
        @('version (-v)','Loaded version'),
        @('status','Installation details'),
        @('help [topic]','Manual (-h)'),
        @('find','Search commands'),
        @('reminders','Update preferences'),
        @('recovery','Recovery menu'),
        @('git <args…>','Run Git or use git ui for interactive helpers'),
        @('uninstall','Review removal of this installation')
    )) { Write-PFPair "$name $($pair[0])" $pair[1] ($name.Length+14) $view }
}

function Show-PFOverview {
    $name=$script:PFShortNames[0]
    $platform=if ($script:PowerFlowOS -eq 'linux') { 'Linux' } else { 'Windows' }
    Write-PFNoticeLine "PowerFlow  ·  v$script:POWERFLOW_VERSION  ·  $platform" -Color Green
    foreach ($pair in @(
        @('-u','Update','new','What changed'),
        @('check','Check for updates','status','Installation details'),
        @('-v','Version','find','Search commands'),
        @('-h','Manual','recovery','Recovery options')
    )) {
        $left="$name $($pair[0])"
        $right="$name $($pair[2])"
        $leftText='  '+$left.PadRight($name.Length+9)
        $rightText=$right.PadRight($name.Length+11)
        if ($leftText.Length+20+$rightText.Length+$pair[3].Length -le (Get-PFNoticeWidth)) {
            Write-PFNoticeLine $leftText -Color Cyan -NoNewline
            Write-PFNoticeLine ($pair[1].PadRight(20)) -NoNewline
            Write-PFNoticeLine $rightText -Color Cyan -NoNewline
            Write-PFNoticeLine $pair[3]
        }
        else {
            Write-PFNoticeExample $left $pair[1] ($name.Length+8)
            Write-PFNoticeExample $right $pair[3] ($name.Length+8)
        }
    }
}

function Invoke-PowerFlowCommand {
    $name=$script:PFShortNames[0]
    $piped=$MyInvocation.ExpectingInput -or $MyInvocation.PipelineLength -gt 1
    if ($args[0] -is [string] -and $args[0] -eq 'git') {
        try { $tokens=Get-PFTaskArguments $MyInvocation $args }
        catch { Write-PFFailure $_.Exception.Message; return }
        $argv=@()
        if ($tokens.Count -gt 1) { $argv=$tokens[1..($tokens.Count-1)] }
        if ($MyInvocation.ExpectingInput) { $input | Invoke-PFGit -Argv $argv -Caller $MyInvocation }
        else { Invoke-PFGit -Argv $argv -Caller $MyInvocation }
        return
    }
    if ($args[0] -is [string] -and $args[0] -eq 'uninstall') {
        if ($args.Count -ne 1 -or !(Test-PFUpdateInteractive -Piped:$piped)) {
            Write-PFFailure "Run $name uninstall by itself in an interactive shell."; return
        }
        powerflow-uninstall
        return
    }
    foreach ($item in $args) {
        if ($null -eq $item -or $item -is [array]) { Write-PFFailure 'Supply one argument at a time.'; return }
    }
    if ($args[0] -is [string] -and $args[0] -in 'help','-h') {
        $words=@()
        if ($args.Count -gt 1) { $words=$args[1..($args.Count-1)] }
        foreach ($word in $words) {
            if ($word -isnot [string] -or $word -match '\p{C}' -or !$word.Trim()) { Write-PFFailure 'Invalid help topic.'; return }
        }
        if ($words.Count -eq 1 -and $words[0] -ceq '--all') { Show-PFManual -Detailed; return }
        if ($words[0] -eq '--all') { Write-PFFailure "Use $name help --all or give a topic."; return }
        Show-PFHelpMenu -Focused -Topic (($words -join ' ').Trim() -replace '\s+',' ')
        return
    }
    $request=Split-PFEducateFlag -Argv $args -Command $name
    $tokens=$request.Argv
    if (!$tokens.Count) { Show-PFOverview; return }
    $action=$tokens[0]
    $usage="Run $name help $name for available commands."
    if ($action -isnot [string] -or $action -notin (Get-PFShortForms) -or $action -match '\p{C}') {
        Write-PFFailure 'Unknown PowerFlow command or option.' -Hint $usage
        return
    }
    if ($action -in 'update','--update','-u') {
        $tail=@()
        if ($tokens.Count -gt 1) { $tail=$tokens[1..($tokens.Count-1)] }
        if ($request.Educate) { $tail+='--educate' }
        Invoke-PFUpdateRequest -Argv $tail -Command $name -Piped:$piped
        return
    }
    if ($action -in 'keys','edit','path','system','font','startup','autostart','bash') {
        $tail=@($tokens | Select-Object -Skip 1)
        foreach ($token in $tail) {
            if ($token -is [array] -or "$token" -match '\p{C}' -or !"$token".Trim()) { Write-PFFailure 'Invalid argument.'; return }
        }
        switch ($action) {
            'keys' {
                if (!$tail.Count -or ($tail.Count -eq 1 -and $tail[0] -ceq '--rebind')) {
                    if ($request.Educate) { $tail+='--educate' }
                    pwsh-keys @tail
                    return
                }
            }
            'edit' {
                if ($tail.Count -eq 1) {
                    if ($tail[0] -eq 'profile') { pwsh-profile; return }
                    if ($tail[0] -eq 'starship') { pwsh-starship; return }
                    if ($tail[0] -eq 'terminal' -and $script:PowerFlowOS -eq 'windows') { pwsh-settings; return }
                }
            }
            'path' {
                if ($tail.Count -in 2,3 -and $tail[0] -eq 'add' -and $tail[1] -notmatch '^-' -and
                    ($tail.Count -eq 2 -or $tail[2] -ceq '--system')) {
                    Set-PFPathEntry -PathParts @($tail[1]) -System:($tail.Count -eq 3)
                    return
                }
            }
            'autostart' {
                if (!$tail.Count) { pwsh-autologin status; return }
                if ($tail.Count -eq 1 -and $tail[0] -in 'status','on','off') { pwsh-autologin $tail[0]; return }
            }
            'bash' {
                if (!$tail.Count -and (Test-PFUpdateInteractive -Piped:$piped)) {
                    Write-PFWarning 'Leaving Bash will end PowerShell and can disconnect SSH.'
                    pwsh-exit
                    return
                }
            }
            'system' {
                if ($tail.Count -le 1 -and $tail[0] -notmatch '^-') { pwsh-config @tail; return }
            }
            'font' {
                if ($tail.Count -eq 1 -and $tail[0] -eq 'status') { pwsh-font --status; return }
                if ($tail.Count -eq 1 -and $tail[0] -eq 'install') { pwsh-font; return }
            }
            'startup' {
                if ($tail[0] -eq 'apps') {
                    if ($tail.Count -eq 1) {
                        if (Test-PFUpdateInteractive -Piped:$piped) { start-folder } else { start-folder list }
                        return
                    }
                    if ($tail.Count -eq 2 -and $tail[1] -in 'open','list') { start-folder $tail[1]; return }
                    if ($tail.Count -eq 3 -and $tail[1] -eq 'add' -and $tail[2] -notmatch '^-') { start-folder add $tail[2]; return }
                }
            }
        }
        Write-PFFailure 'Invalid arguments or unavailable here.' -Hint "Run $name help $name $action."
        return
    }
    if ($tokens.Count -gt 1 -and ($action -notin 'new','help','-h' -or $tokens.Count -ne 2 -or
        "$($tokens[1])" -notmatch '\A(?:~|\.\.|[\p{L}\p{N}][\p{L}\p{N} ._/-]*)\z')) {
        Write-PFFailure 'Unexpected PowerFlow argument.' -Hint $usage
        return
    }
    $value=[string]$tokens[1]
    if ($action -in 'reminders','recovery' -and !(Test-PFUpdateInteractive -Piped:$piped)) {
        Write-PFWarning "Open an interactive terminal to run $name $action."
        return
    }
    switch ($action) {
        'new'       { Show-PFWhatsNew -Version $value }
        'check'     { Invoke-PFUpdateFlow -Mode Check }
        'status'    { Get-PowerFlowVersion }
        'version'   { powerflow-version }
        '-v'        { powerflow-version }
        'find'      { if (Test-PFUpdateInteractive -Piped:$piped) { pwsh-h -a } else { pwsh-h } }
        'reminders' { pwsh-reminders }
        'recovery'  { pwsh-recovery }
        default     { if ($value) { pwsh-h $value } else { pwsh-h } }
    }
}

# Do not shadow a user's function, alias, cmdlet or installed application.
$script:PFShortNames=@(foreach ($spelling in 'pfw','powerflow') {
    $existing=Get-Command $spelling -ErrorAction SilentlyContinue
    if (!$existing) { Set-Alias -Name $spelling -Value Invoke-PowerFlowCommand }
    elseif ($existing.CommandType -ne 'Alias' -or $existing.Definition -cne 'Invoke-PowerFlowCommand') { continue }
    $spelling
})
$shortEntry=@{Section='⚙️ CONFIGURATION & SETTINGS'; Synopsis='Update PowerFlow, check versions and replay changes offline'}
if ($script:PFShortNames.Count) {
    $prefix=$script:PFShortNames[0]
    $shortEntry.Example="$prefix update · $prefix -u · $prefix --update · $prefix new · $prefix help $prefix"
    if ($script:PFShortNames.Count -eq 2) { Register-PFCommand -Name 'pfw' -Aliases @('powerflow') @shortEntry }
    elseif ($prefix -eq 'pfw') { Register-PFCommand -Name 'pfw' @shortEntry }
    else { Register-PFCommand -Name 'powerflow' @shortEntry }

    Register-ArgumentCompleter -Native -CommandName $script:PFShortNames -ScriptBlock {
        param($wordToComplete,$commandAst,$cursorPosition)
        $parts=@(foreach ($element in $commandAst.CommandElements | Select-Object -Skip 1) {
            if ($element.Extent.EndOffset -le $cursorPosition-$wordToComplete.Length) { $element.Extent.Text }
        })
        if ($parts[0] -in 'help','-h') {
            $before=(@($parts | Select-Object -Skip 1) -join ' ').Trim()
            $matchesForHelp=@(Complete-PFHelpTopic $before $wordToComplete)
            if ($matchesForHelp.Count) { return $matchesForHelp }
            # An empty native completion list asks PowerShell to enumerate local
            # files. Keep the cursor on the current token instead. Returning
            # a null element throws inside TabExpansion2 on PowerShell 7.
            $keep=if ($wordToComplete) { $wordToComplete } else { ' ' }
            [System.Management.Automation.CompletionResult]::new($keep,'No further help topics','Text','Use the current help topic')
            return
        }
        if ($parts[0] -eq 'git') {
            $before=$script:PFShortNames[0]+' '+($parts -join ' ')
            Complete-PFHelpTopic $before $wordToComplete -Execution
            return
        }
        if ($parts[0] -in 'keys','edit','path','system','font','startup','autostart','bash') {
            $prefix=$script:PFShortNames[0]+' '+($parts -join ' ')+' '
            $options=@(foreach ($row in Get-PFPreferenceActions $script:PFShortNames[0]) {
                if ($row.Name.StartsWith($prefix)) { $row.Name.Substring($prefix.Length).Split(' ')[0] }
            })
            if ($parts[0] -eq 'keys') { $options+='--rebind','--educate' }
            if ($parts[0] -eq 'path' -and $parts.Count -eq 3) { $options+='--system' }
            $options | Where-Object { $_.StartsWith($wordToComplete) } | Sort-Object -Unique
            return
        }
        $choices=if (!$parts.Count) { Get-PFShortForms }
        elseif ($parts.Count -eq 1) {
            switch ($parts[0]) {
                { $_ -in 'update','--update','-u' } { '--yes' }
                'new'  {
                    foreach ($release in Get-PFReleaseCatalogue) {
                        if ($wordToComplete -like 'v*') { "v$($release.version)" } else { $release.version }
                    }
                }
            }
        }
        $choices | Where-Object { $_ -and $_.StartsWith($wordToComplete,[StringComparison]::OrdinalIgnoreCase) }
    }
}
function Show-PFShortNameWarning {
    if ($script:PFShortNames.Count -eq 2) { return }
    $fallback=if ($script:PFShortNames.Count) { "$($script:PFShortNames[0]) update" } else { 'powerflow-update' }
    Write-PFWarning "A PowerFlow shortcut is already in use. Existing commands were kept. Use $fallback."
}
# Passive descriptions only. Dispatch stays in Invoke-PowerFlowCommand.
function Get-PFPreferenceActions {
    param([string]$Root)
    New-PFHelpAction "$Root help" 'Read the manual or look up a command' "$Root help [topic]" @("$Root -h") -Hints @('pwsh-h','pwsh-help') -Example "$Root help pmx console" -Child browse -Effect READ
    New-PFHelpAction "$Root help --all" 'Include full syntax, aliases and safety notes' -Child browse -Effect READ
    New-PFHelpAction "$Root find" 'Search interactively. Enter opens help only' -Hints @('pwsh-h -a','pwsh-help --advanced') -Child browse -Effect READ
    New-PFHelpAction "$Root new" 'Replay the last upgrade or read a release offline' "$Root new [version]" -Child update -Effect READ
    New-PFHelpAction "$Root version" 'Show the loaded version' -Aliases @("$Root -v") -Hints @('powerflow-version') -Child update -Effect READ
    New-PFHelpAction "$Root status" 'Inspect the installation' -Hints @('Get-PowerFlowVersion') -Child update -Effect READ
    New-PFHelpAction "$Root check" 'Check for updates without installing' -Child update -Effect READ
    New-PFHelpAction "$Root update" 'Review and confirm an update' "$Root update [--yes]" @("$Root -u","$Root --update") 'Review the version first. Enter cancels a manual update. Use --yes only to approve installation.' @('powerflow-update') -Child update -Effect INSTALL
    New-PFHelpAction "$Root reminders" 'Manage update reminders' -Hints @('pwsh-reminders') -Note 'Interactive terminal required.' -Child update -Effect MENU
    New-PFHelpAction "$Root recovery" 'Open the recovery menu' -Hints @('pwsh-recovery') -Note 'Interactive terminal required.' -Child update -Effect MENU
    New-PFHelpAction "$Root keys" 'Show bindings. Only --rebind replaces them' "$Root keys [--rebind] [--educate]" -Hints @('pwsh-keys') -Child system -Effect 'READ OR CHANGE'
    New-PFHelpAction "$Root edit profile" 'Open the active profile in your editor' -Hints @('pwsh-profile') -Child edit -Effect OPEN
    New-PFHelpAction "$Root edit starship" 'Edit the Starship prompt' -Hints @('pwsh-starship') -Child edit -Effect OPEN
    if ($script:PowerFlowOS -eq 'windows') {
        New-PFHelpAction "$Root edit terminal" 'Edit Windows Terminal settings' -Platform Windows -Hints @('pwsh-settings') -Child edit -Effect OPEN
    } else {
        New-PFHelpAction "$Root autostart" 'Check Bash startup after login' "$Root autostart [status]" -Aliases @("$Root autostart status") -Platform Linux -Hints @('pwsh-autologin status') -Note 'The new bare command reads status. The legacy bare command enables startup.' -Child startup -Effect READ
        New-PFHelpAction "$Root autostart on" 'Start PowerFlow after Bash login' -Hints @('pwsh-autologin','pwsh-autologin on') -Platform Linux -Note "Bare pwsh-autologin enables startup. Bare $Root autostart checks status. Authentication is unchanged." -Child startup -Effect CHANGE
        New-PFHelpAction "$Root autostart off" 'Restore normal Bash startup' -Platform Linux -Hints @('pwsh-autologin off') -Child startup -Effect CHANGE
        New-PFHelpAction "$Root bash" 'Enter Bash. Exiting also ends PowerShell' -Platform Linux -Hints @('pwsh-exit') -Note 'Warning: leaving Bash can disconnect SSH.' -Child startup -Effect SESSION
    }
    New-PFHelpAction "$Root path add" 'Persist a folder on your PATH' "$Root path add <folder> [--system]" -Hints @('set-path') -Note 'Default is the current user. Machine-wide changes require administrator rights.' -Example "$Root path add './my tools'" -Child system -Effect CHANGE
    New-PFHelpAction "$Root system" 'Manage operating system settings' "$Root system [setting]" -Hints @('pwsh-config') -Note 'Choose a setting or supply its name. List choices require fzf. Changes need an interactive terminal and may require privileges.' -Child system -Effect MENU
    New-PFHelpAction "$Root font status" 'Check the prompt font without installing' -Hints @('pwsh-font --status') -Child system -Effect READ
    New-PFHelpAction "$Root font install" 'Install the prompt font' -Hints @('pwsh-font') -Note 'The old bare pwsh-font installs the font.' -Child system -Effect INSTALL
    New-PFHelpAction "$Root startup apps" 'Manage desktop apps that run at login' -Hints @('start-folder','startup') -Note 'Enter toggles an entry. Ctrl+D requests deletion by name, Ctrl+O opens its folder and Esc cancels. With no fzf or redirected output you get a list.' -Child startup -Effect MENU
    foreach ($verb in 'list','open','add') {
        $description=@{list='List startup apps';open='Open the startup folder';add='Add a program to startup'}
        $syntax="$Root startup apps $verb"
        if ($verb -eq 'add') { $syntax+=' <path>' }
        New-PFHelpAction "$Root startup apps $verb" $description[$verb] $syntax -Hints @("start-folder $verb","startup $verb") -Child startup -Effect (@{list='READ';open='OPEN';add='CHANGE'}[$verb])
    }
}

# Use the same action rows as the manual and picker. Do not enumerate settings
# or inspect an editor, login file or update source to display these pages.
function Get-PFPreferenceTopics {
    param($Rows)
    foreach ($page in @(
        @('browse','Help and search','Browse commands'),
        @('update','Updates and recovery','Check versions, update or recover'),
        @('edit','Configuration files','Open a configuration file'),
        @('startup','Startup','Manage desktop apps and shell login'),
        @('system','System settings','Settings, PATH, keys and fonts')
    )) {
        $items=@(foreach ($row in $Rows) { if ($row.Child -eq $page[0]) { $row } })
        if ($items.Count) {
            $title=$page[2]
            if ($page[0] -eq 'startup' -and $script:PowerFlowOS -eq 'windows') { $title='Manage desktop apps at sign-in' }
            [pscustomobject]@{Key=$page[0];Heading=$page[1];Title=$title;Rows=$items;Direct=($page[0] -eq 'browse')}
        }
    }
}

function Show-PFPreferenceFocus {
    param($Topics,[string]$Topic,[string]$Root,$View)
    if (!$Topic) {
        Show-PFHelpModule $Root 'Settings and updates' $Topics $View $Root '' update 'Check before installing' -Shortcuts
        return
    }
    $page=$Topics | Where-Object Key -eq $Topic
    Write-PFHeading "PowerFlow / Settings and updates / $($page.Heading)" $View $script:PowerFlowOS
    $intro=switch ($Topic) {
        update { "Start with $Root check. It contacts the release service without installing anything." }
        edit { 'Choose the file to open. Review your changes in the editor before saving.' }
        startup { "Start with $(if (Test-PFTaskName pc) { 'pc startup list' } else { "$Root startup apps list" }). Desktop apps start at desktop sign-in." }
        system { 'Inspect the current setting before changing it. Some changes require administrator rights.' }
    }
    Write-PFLine $intro Body $View
    if ($Topic -eq 'startup' -and $script:PowerFlowOS -eq 'linux') {
        Write-PFInstruction 'Shell login and desktop startup are separate. Desktop apps do not start on SSH login.' $View
    }
    $group=''
    foreach ($row in $page.Rows) {
        if ($Topic -eq 'startup') {
            $next=if ($row.Id -like '* startup apps*') { 'Desktop apps' } else { 'Bash login and SSH' }
            if ($next -ne $group) { Write-Host ''; Write-PFLine $next Heading $View; $group=$next }
        }
        Write-Host ''
        $syntax=@($row.Syntax)[0]
        $role=if ($row.Effect -in 'CHANGE','INSTALL','REMOVE') { 'Warning' } else { 'Body' }
        Write-PFPair $syntax "$($row.Effect)  $($row.Synopsis)" 28 $View Command $role
        if ($row.Note) { Write-PFInstruction $row.Note $View Warning }
        $also=@($row.Aliases)+@($row.Hints) | Where-Object { $_ -and !$_.StartsWith('powerflow ') } | Select-Object -Unique
        if ($also) { Write-PFLine ('Also  '+($also -join ', ')) Example $View '    ' '      ' }
    }
    Write-PFHelpFooter @("$Root -h $Root","$Root help","$Root find") $View
}
