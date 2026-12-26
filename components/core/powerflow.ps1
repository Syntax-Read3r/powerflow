# Domain: Core | File: powerflow.ps1
# Purpose: One dispatcher, help vocabulary and completer for both PowerFlow names.
# Depends: flags.ps1, version.ps1, whats-new.ps1, registry.ps1 and the update adapter.

function Get-PFShortForms {
    @(
        'update', '-u', '--update', 'new', 'check', 'version', '-v',
        'status', 'help', '-h', 'find', 'reminders', 'recovery'
        'keys','edit','path','system','font','startup'
        if ($script:PowerFlowOS -eq 'linux') { 'autostart','bash' }
    )
}

function Show-PFShortHelp {
    $name=$script:PFShortNames[0]
    foreach ($spelling in $script:PFShortNames) {
        Write-Host "  $spelling update   $spelling -u   $spelling --update   $spelling -v   $spelling -h" -ForegroundColor Cyan
    }
    Write-Host '  Add --yes only to approve installation. The legacy powerflow-update command still works.'
    Write-Host "  $name check           Check without installing"
    Write-Host "  $name new [version]   Replay your last upgrade or read one release offline"
    Write-Host "  $name version (-v)    Loaded version       $name status      Installation details"
    Write-Host "  $name help [topic]    Manual (-h)          $name find        Search commands"
    Write-Host "  $name reminders       Update preferences   $name recovery    Recovery menu"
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
    foreach ($item in $args) {
        if ($null -eq $item -or $item -is [array]) { Write-PFFailure 'Supply one argument at a time.'; return }
    }
    if ($args[0] -in 'help','-h') {
        $words=@($args | Select-Object -Skip 1)
        foreach ($word in $words) {
            if ($word -isnot [string] -or $word -match '\p{C}' -or !$word.Trim()) { Write-PFFailure 'Invalid help topic.'; return }
        }
        if ($words.Count -eq 1 -and $words[0] -ceq '--all') { Show-PFManual -Detailed; return }
        if ($words[0] -eq '--all') { Write-PFFailure "Use $name help --all or give a topic."; return }
        Show-PFHelpMenu -Topic (($words -join ' ').Trim() -replace '\s+',' ')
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
            $lead=if ($before) { "$before " } else { '' }
            $prefix=$lead+$wordToComplete.Trim("`"'")
            $labels=foreach ($row in Get-PFHelpBrowserRows) { $row.Name; $row.Aliases; $row.Hints }
            @('--all')+$labels | Where-Object { $_ -and $_.StartsWith($prefix,[StringComparison]::OrdinalIgnoreCase) } |
                ForEach-Object { $_.Substring($lead.Length) } | Sort-Object -Unique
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
    New-PFHelpAction "$Root help" 'Read the manual or look up a command' "$Root help [topic]" @("$Root -h") -Hints @('pwsh-h','pwsh-help') -Example "$Root help pmx console"
    New-PFHelpAction "$Root help --all" 'Include full syntax, aliases and safety notes'
    New-PFHelpAction "$Root find" 'Search interactively. Enter opens help only' -Hints @('pwsh-h -a','pwsh-help --advanced')
    New-PFHelpAction "$Root new" 'Replay the last upgrade or read a release offline' "$Root new [version]"
    New-PFHelpAction "$Root version" 'Show the loaded version' -Aliases @("$Root -v") -Hints @('powerflow-version')
    New-PFHelpAction "$Root status" 'Inspect the installation' -Hints @('Get-PowerFlowVersion')
    New-PFHelpAction "$Root check" 'Check for updates without installing'
    New-PFHelpAction "$Root update" 'Review and confirm an update' "$Root update [--yes]" @("$Root -u","$Root --update") 'Only use --yes to approve installation.' @('powerflow-update')
    New-PFHelpAction "$Root reminders" 'Manage update reminders' -Hints @('pwsh-reminders') -Note 'Interactive terminal required.'
    New-PFHelpAction "$Root recovery" 'Open the recovery menu' -Hints @('pwsh-recovery') -Note 'Interactive terminal required.'
    New-PFHelpAction "$Root keys" 'Show bindings. Only --rebind replaces them' "$Root keys [--rebind] [--educate]" -Hints @('pwsh-keys')
    New-PFHelpAction "$Root edit profile" 'Open the active profile in your editor' -Hints @('pwsh-profile')
    New-PFHelpAction "$Root edit starship" 'Edit the Starship prompt' -Hints @('pwsh-starship')
    if ($script:PowerFlowOS -eq 'windows') {
        New-PFHelpAction "$Root edit terminal" 'Edit Windows Terminal settings' -Platform Windows -Hints @('pwsh-settings')
    } else {
        New-PFHelpAction "$Root autostart" 'Check Bash startup after login' "$Root autostart [status]" -Aliases @("$Root autostart status") -Platform Linux -Hints @('pwsh-autologin status') -Note 'The new bare command reads status. The legacy bare command enables startup.'
        New-PFHelpAction "$Root autostart on" 'Start PowerFlow after Bash login' -Hints @('pwsh-autologin','pwsh-autologin on') -Platform Linux -Note "Bare pwsh-autologin enables startup. Bare $Root autostart checks status. Authentication is unchanged."
        New-PFHelpAction "$Root autostart off" 'Restore normal Bash startup' -Platform Linux -Hints @('pwsh-autologin off')
        New-PFHelpAction "$Root bash" 'Enter Bash. Exiting also ends PowerShell' -Platform Linux -Hints @('pwsh-exit') -Note 'Warning: leaving Bash can disconnect SSH.'
    }
    New-PFHelpAction "$Root path add" 'Persist a folder on your PATH' "$Root path add <folder> [--system]" -Hints @('set-path') -Note 'Default is the current user. Machine-wide changes require administrator rights.' -Example "$Root path add './my tools'"
    New-PFHelpAction "$Root system" 'Manage operating system settings' "$Root system [setting]" -Hints @('pwsh-config') -Note 'Supported settings and privileges depend on your platform.'
    New-PFHelpAction "$Root font status" 'Check the prompt font without installing' -Hints @('pwsh-font --status')
    New-PFHelpAction "$Root font install" 'Install the prompt font' -Hints @('pwsh-font') -Note 'The old bare pwsh-font installs the font.'
    New-PFHelpAction "$Root startup apps" 'Manage desktop apps that run at login' -Hints @('start-folder','startup') -Note 'Enter toggles an entry. Use list for a read-only view. Separate from Bash login.'
    foreach ($verb in 'list','open','add') {
        $description=@{list='List startup apps';open='Open the startup folder';add='Add a program to startup'}
        $syntax="$Root startup apps $verb"
        if ($verb -eq 'add') { $syntax+=' <path>' }
        New-PFHelpAction "$Root startup apps $verb" $description[$verb] $syntax -Hints @("start-folder $verb","startup $verb")
    }
}
