# ==============================================================================
# PowerFlow — Help
# ==============================================================================
# Domain   : Help
# File     : components/help/menu.ps1
# Purpose  : pwsh-h — rendered entirely from the command registry
# Functions: pwsh-h, Show-PFManual, Show-PFHelpSections, Show-PFCommandDetail,
#            Show-PFTaskFocus, Write-PFHelpTaskRow,
#            Show-PFHelpBrowser, Show-PFHelpModule, Write-PFHelpFooter, Write-PFHelpIndexRow, Write-PFHelpMiss
# Depends  : components/help/registry.ps1 (the data), components/shell/lessons.ps1
# ==============================================================================
#
# There is no hand-drawn menu any more. Every row below is GENERATED from
# Register-PFCommand calls that live beside the functions they document, so the
# help cannot drift from the code — CI fails the release if a user-facing command
# has no registration (release-validate.yml, "help registry covers every command").
#
# The old menu was a 350-line wall of box characters: rows went missing (an audit
# found 4), went false (`ls -t` documented as "tree view" a full version after it
# became GNU time-sort), and 11 rows drifted off the 80-char grid from emoji-width
# bugs. Alignment is now arithmetic, not surgery.
#
# TWO VIEWS, ON PURPOSE:
#   pwsh-h        the MANUAL — the default. A quiet, grouped, printed reference you
#                 scroll like a page. A handful of broad chapters, no fzf, no chrome.
#   pwsh-h -a     the BROWSER — the interactive fzf finder (was the old default). For
#                 when you want to search rather than read.
# The default is the manual because "show me everything, let me read" is what a help
# command is for; searching is the power move you opt into.
# ==============================================================================

<#
.SYNOPSIS
    pwsh-h — every PowerFlow command.
.DESCRIPTION
    pwsh-h              the manual — grouped, printed, scroll to read (the default)
    pwsh-h -a           the interactive fzf browser  (pwsh-help --advanced also works)
    pwsh-h git          one section (nav · git · github · files · linux · health …)
    pwsh-h chmod        one command, or its Linux lesson
    pwsh-h permissions  every lesson in a topic
#>
function Test-PFHelpBrowserAvailable {
    return (!$env:CI -and ![Console]::IsInputRedirected -and ![Console]::IsOutputRedirected -and
        !([Environment]::GetCommandLineArgs() -match '^-(?:noni|noninteractive)$') -and
        [bool](Get-Command fzf -ErrorAction SilentlyContinue))
}

function Show-PFHelpMenu {
    param([Parameter(Position = 0)][string]$Topic = '', [switch]$a, [switch]$advanced, [switch]$all, [switch]$Focused)

    # -a / -advanced → the searchable fzf browser. Falls back to the manual when output
    # is redirected or fzf is absent (a pipe, a script, CI) so it can never hang.
    if ($a -or $advanced) {
        $interactive = Test-PFHelpBrowserAvailable
        if ($interactive) { Show-PFHelpBrowser } else { Show-PFManual }
        return
    }

    if ($Topic) {
        $reg=@(Get-PFHelpBrowserRows)
        $root=$script:PFShortNames | Select-Object -First 1
        $view=Get-PFView
        $parent,$tail=$Topic -split ' ',2
        $requested=$parent
        $nav=Get-PFHelpNavigation -Scoped:($parent -eq 'pmx' -or $parent -in $script:PFShortNames)
        if ($Topic -eq 'guest' -and 'guest' -in ($reg | Where-Object Id -eq 'pmx:guest').Aliases) {
            $parent='pmx'
            $tail='guest'
        }
        if ($parent -in $nav.Labels) {
            $canonical=$nav.Aliases[$parent]
            if ($canonical -and $nav.Modules[$canonical]) {
                $parent=$canonical
                if (!$tail -or $parent -in 'nav','lesson','yubi') { $Topic=$Topic -replace '^\S+',$parent }
            }
        }
        if ($Topic -in 'yubi help','yubi -h','yubi --help','yubi -help','yubi /?','yubi -?' -and $nav.Modules.yubi) { Show-PFYubiReference; return }
        if (!$Focused -and $Topic -eq 'yubi' -and $nav.Modules.yubi) { Show-PFYubiReference; return }
        if ($nav.Modules.lesson -and $tail -and $parent -eq 'lesson' -and $script:PF_Lessons) {
            if ($tail -in (Get-LessonTopics)) { lesson $tail; return }
            if (Get-LinuxLesson -Command $tail) { Show-Lesson -Command $tail; return }
        }
        $topics=$nav.Topics[$parent]
        $familyAction=$tail -and $requested -in 'file','f' -and (Get-PFHelpMatch $Topic $reg)
        if (!$familyAction -and $root -and $topics -and (!$tail -or ($tail -in $topics.Key -and $tail -ne 'browse'))) {
            if ($parent -in $script:PFShortNames) { Show-PFPreferenceFocus $topics $tail $root $view }
            elseif ($parent -eq 'pmx') { Show-PmxHelpFocus $topics $tail $root $view }
            else { Show-PFTaskFocus $nav.Modules[$parent] $topics $tail $root $view }
            return
        }
        $hit=Get-PFHelpMatch $Topic $reg
        if ($hit) {
            Show-PFCommandDetail $hit
            if ($Topic -in $hit.Hints -and $hit.Section -ne 'PowerFlow' -and $hit.Id -notlike 'pmx:*') {
                Write-PFLine "Previous name  $Topic" Secondary $view '  ' '  '
            }
            if ($root -and $hit.Id -notlike 'pmx:*' -and $hit.Section -ne 'PowerFlow' -and $hit.Name -notin $script:PFShortNames) {
                foreach ($module in $nav.Modules.Values) {
                    if ($hit -notin $module.Rows) { continue }
                    $links=@("$root -h $($module.Key)")
                    if ($hit.Child) { $links=@("$root -h $($module.Key) $($hit.Child)")+$links }
                    Write-PFHelpFooter ($links+"$root help") $view
                    return
                }
            }
            $children=@($reg | Where-Object { $_.Name.StartsWith($hit.Name+' ',[StringComparison]::OrdinalIgnoreCase) })
            if ($children.Count) { Show-PFHelpRows $children }
            return
        }
        # Never redirect a miss under an owned parent to another module's
        # examples, search keywords or lessons. Keep legacy broad matches elsewhere.
        if ($tail -and ($topics -or $parent -eq 'srv')) {
            Write-PFHelpMiss $root $parent.ToLowerInvariant() $tail $topics $view
            return
        }
        if ($Topic -match '^\.{6,}$') { Write-PFHelpMiss $root '' '' $null $view; return }
        $module=(Get-PFHelpNavigation).Parents | Where-Object Key -eq $Topic
        if ($module) { Show-PFHelpRows $module.Rows; return }

        # 2. A Linux lesson (real name, brother name, or topic like 'permissions').
        if ((Get-Command Get-LinuxLesson -ErrorAction SilentlyContinue) -and (Get-LinuxLesson -Command $Topic)) {
            Show-Lesson -Command $Topic; return
        }
        if ((Get-Command Get-LessonTopics -ErrorAction SilentlyContinue) -and ($Topic.ToLower() -in (Get-LessonTopics))) {
            lesson $Topic; return
        }

        # 3. A section keyword: pwsh-h git → 🎯 ENHANCED GIT WORKFLOW, etc.
        $sections = @((Get-PFHelpSections) | Where-Object { $_ -match [regex]::Escape($Topic) })
        if ($sections.Count -gt 0) {
            foreach ($s in $sections) { Show-PFHelpSections -Only $s }
            return
        }

        # 4. Substring match over names + synopses — a search, effectively.
        $near = @($reg | Where-Object { $_.Name -match [regex]::Escape($Topic) -or $_.Search -match [regex]::Escape($Topic) -or $_.Synopsis -match [regex]::Escape($Topic) })
        if ($near.Count -gt 0) {
            Write-Host ""
            Write-PFLine 'Matching commands' Heading $view
            Show-PFHelpRows $near
            Write-Host ""
            return
        }

        Write-PFHelpMiss $root '' '' $null $view
        return
    }

    # Bare pwsh-h (and the legacy --all): the readable manual. No fzf, so it prints and
    # scrolls the same at a terminal, down a pipe, or in CI.
    Show-PFManual
}

# ── pwsh-h ──────────────────────────────────────────────────────────
# The user-facing name is a shim so that --long flags bind at all: a param() block
# cannot bind them, and worse, misbinds them into the next value parameter. The shim
# must not declare param() of its own, or $args would not hold the whole line.
# See docs/plan/ethos/ETHOS.md.
function pwsh-h { Invoke-PFParamCommand -Target 'Show-PFHelpMenu' -Command 'pwsh-h' -Argv $args }

# ── the generated print view ──────────────────────────────────────────────────
function Write-PFHelpEntry {
    param($Entry,[int]$Column,$View,[string]$Indent)
    $aliases=if ($Entry.Aliases.Count) { ' ('+($Entry.Aliases -join ', ')+')' } else { '' }
    $label=ConvertTo-PFVisibleText ($Entry.Name+$aliases)
    $length=Get-PFCells $label
    $gap=' '*[math]::Max(2,$Column-$length)
    $summary=ConvertTo-PFVisibleText $Entry.Synopsis
    if ($Indent.Length+$length+$gap.Length+(Get-PFCells $summary) -le $View.Width) {
        if ($View.Color) {
            Write-PFRun ($Indent+(ConvertTo-PFVisibleText $Entry.Name)) Command $View -NoNewline
            Write-PFRun ((ConvertTo-PFVisibleText $aliases)+$gap) Secondary $View -NoNewline
            Write-PFRun $summary Body $View
        } else { Write-Host ($Indent+$label+$gap+$summary) }
    } else {
        Write-PFLine $label Command $View $Indent ($Indent+'  ')
        Write-PFLine $summary Body $View ($Indent+'  ') ($Indent+'  ')
    }
}

function Get-PFHelpColumn {
    param($Rows)
    $maximum=0
    foreach ($item in $Rows) {
        $label=$item.Name+$(if ($item.Aliases.Count) { ' ('+($item.Aliases -join ', ')+')' })
        $maximum=[math]::Max($maximum,(Get-PFCells $label))
    }
    $maximum+2
}

function Show-PFHelpRows {
    param($Commands)
    $view=Get-PFView
    $column=Get-PFHelpColumn $Commands
    foreach ($entry in $Commands) { Write-PFHelpEntry $entry $column $view '  ' }
}

# ── the manual (default pwsh-h) ───────────────────────────────────────────────
# A printed reference grouped into chapters (registry.ps1 → $PF_HelpChapters), meant to
# be read and scrolled, not searched. Commands are platform-filtered by the registry, so
# a Linux box never sees Windows-only rows and vice-versa.

# Shared help framing. Only show routes that belong to this shell.
function Write-PFHelpFooter {
    param([string[]]$Links,$View)
    Write-Host ''
    Write-PFRule $View FooterRule
    Write-PFLine ($Links -join $View.Separator) Example $View '  ' '  '
}

# Only human-facing records reach this renderer. No tool or target discovery.
function Write-PFHelpTaskRow {
    param($Row,$View,[switch]$Examples)
    $label=@($Row.Syntax)[0]
    if ($Row.Aliases.Count) { $label+="  ($($Row.Aliases -join ', '))" }
    $risk=$Row.Effect -in 'DESTRUCTIVE','STOP','REMOVE'
    $role=if ($Row.Effect -eq 'DESTRUCTIVE') { 'Danger' } elseif ($risk) { 'Warning' } else { 'Body' }
    $summary=if ($Row.Effect) { "$($Row.Effect)  $($Row.Synopsis)" } else { $Row.Synopsis }
    Write-PFPair $label $summary 20 $View Command $role
    if ($Row.Note) {
        $tone=if ($risk) { $role } elseif ($Row.Effect -in 'READ','COPY') { 'Secondary' } else { 'Warning' }
        Write-PFLine $Row.Note $tone $View '    ' '    '
    }
    if ($Examples -and $Row.Example -and $Row.Example -ne $Row.Name) {
        Write-PFLine $Row.Example Example $View '    ' '    '
    }
}

function Show-PFTaskFocus {
    param($Module,$Topics,[string]$Topic,[string]$Root,$View)
    $key=$Module.Key
    $titles=@{dkr='Docker';pman='Podman';srv='SSH servers';yubi='YubiKey';storage='Storage'
        health='Machine health';'team-room'='Team rooms';git='Git';github='GitHub';release='Releases'
        terminal='Terminal settings and advanced controls';nav='Navigation';'file-ops'='File operations';lesson='Linux lessons'
        shell='Shell';tabs='Terminal tabs';wsl='Linux on Windows'}
    $title=$titles[$key]
    if (!$Topic -and $key -eq 'tabs') {
        Write-PFHeading 'PowerFlow / Terminal tabs' $View $script:PowerFlowOS
        $linux=$script:PowerFlowOS -eq 'linux'
        $intro=if ($linux) { 'Use an active tmux session. Numbers select tmux window indices.' } else { 'Open and switch tabs in Windows Terminal. Check which window has focus.' }
        Write-PFInstruction $intro $View
        foreach ($id in 'open-nt','open-t','next-t','prev-t','close-t') {
            $item=$Module.Rows | Where-Object Id -eq $id
            if ($item) { Write-PFHelpTaskRow $item $View }
        }
        if (Test-PFTaskName tab) {
            Write-Host ''
            Write-PFPair 'tab new' 'Open PowerShell here' 15 $View Example
            Write-PFPair 'tab go 3' 'Request window or tab 3' 15 $View Example
        }
        Write-PFInstruction 'Closing a tab can interrupt work. Use exit to leave this shell. A remote session can disconnect.' $View Warning
        Write-PFHelpFooter @("$Root help","$Root find") $View
        return
    }
    $native=if ("$key help" -in $Module.Rows.Name -or $key -eq 'yubi') { "$key help" }
    $children=@($Topics | Where-Object { !$_.Direct })
    if (!$Topic) {
        $intro=switch ($key) {
            dkr { 'Check the active Docker context. Match a container, service or stack by name. In fzf, Tab marks targets, Enter chooses an action and Esc cancels.' }
            pman { 'Check the Podman connection and user. Match a container, service or stack by name. In fzf, Tab marks targets, Enter chooses an action and Esc cancels.' }
            srv { 'Start with srv list. Last seen can reflect a port check. Check the saved name before opening an SSH session.' }
            git { 'Use Git commands directly or choose a PowerFlow tool under ui. Pickers use fzf. Press Esc to cancel selection.' }
            github { 'Browse with PowerFlow. gh remains the GitHub CLI.' }
            release { 'Start in your project repository. Read release help before changing files.' }
            health { 'Start with the read-only machine overview. Open vitals to inspect one reading.' }
            nav { 'Search from home, code or projects, or use a named root. Esc leaves the picker.' }
            lesson { 'Read examples without running them. Try lesson chmod or lesson changemode. Use -lesson or --lesson on a friendly command to read only.' }
            tabs { if ($script:PowerFlowOS -eq 'linux') { 'These controls use tmux windows. Check that you are inside a tmux session.' } else { 'Use Windows Terminal. Check the active window before switching or closing tabs.' } }
            wsl { 'Requires Windows Terminal and an installed profile. Exit the Linux shell to end that session.' }
        }
        $links=switch ($key) {
            git { "$Root -h github"; "$Root -h release" }
            'file-ops' { if ($script:PowerFlowOS -eq 'windows') { "$Root -h shell" }; "$Root -h lesson files" }
            shell { "$Root -h tabs" }
            health { "$Root -h storage" }
        }
        # Include the family's grouped settings and actions here as well as
        # on the shipped task pages. Do not duplicate an existing direct row.
        $sections=switch ($key) {
            'file-ops' { [ordered]@{
                Clipboard='copy-file','paste-file'
                'Held move'='cut','mvf','mv-t','mv-c'
                'Immediate actions'='move','rn','del'
            } }
            health { [ordered]@{
                'Machine readings'='pc-whoami','pc-whoami --system','pc-whoami --ram','pc-whoami --power','pc-whoami --crashes','pc-whoami --bios'
                'Power and scheduling'='pc-cap','pc cap set','pc-cap restore','shutdown','shutdown cancel'
                Settings='pc-name',"$Root path add","$Root system","$Root startup apps","$Root startup apps list","$Root startup apps open","$Root startup apps add"
            } }
            terminal { [ordered]@{Settings="$Root edit terminal","$Root font status","$Root font install";Advanced='send-keys'} }
            shell { [ordered]@{Preferences="$Root keys","$Root edit profile","$Root edit starship","$Root bash"} }
            git { [ordered]@{'Native Git'="$Root git",'pgit','native-git:status','native-git:branch'} }
        }
        if ($sections) {
            $byId=@{}
            foreach ($item in Get-PFHelpBrowserRows) { $byId[$item.Id]=$item }
            $present=@{}
            $panels=@(foreach ($heading in $sections.Keys) {
                $items=@(foreach ($id in $sections[$heading]) {
                    if ($byId[$id] -and !$present[$id]) { $present[$id]=$true; $byId[$id] }
                })
                if ($items.Count) { [pscustomobject]@{Direct=$true;Heading=$heading;Rows=$items} }
            })
            $more=@(foreach ($group in $Topics) {
                if (!$group.Direct) { continue }
                foreach ($item in $group.Rows) {
                    if (!$present[$item.Id] -and $item.Id -notlike 'native-git:*') { $item }
                }
            })
            if ($more.Count) { $panels+=[pscustomobject]@{Direct=$true;Heading='Other commands';Rows=$more} }
            $Topics=$panels+$children
        }
        $first=$children | Select-Object -First 1
        Show-PFHelpModule $key $title $Topics $View $Root $native $first.Key $first.Title -Tasks -Intro $intro -Related $links
        return
    }
    $page=$children | Where-Object Key -eq $Topic
    Write-PFHeading "PowerFlow / $title / $($page.Key)" $View $script:PowerFlowOS
    $intro=switch ($page.Key) {
        logs { "Read recent output from a running or stopped container. Use $key inspect first to check the name." }
        stores { if ($key -eq 'dkr') { 'Compare Docker contexts before looking for a missing resource.' } else { 'Rootless and rootful Podman stores are separate. Check the connection before looking for a missing resource.' } }
        setup { if ($key -eq 'yubi') { 'Check for a connected security key before setting a PIN.' } else { 'Open the setup guide from the project repository and review the files it will add.' } }
        ssh { 'Check the key with yubi status before creating or testing an SSH identity.' }
        reset { 'Start with the preview. If you know the PIN, use yubi pin to change it.' }
        apps { 'Use fzf to choose a size band. Bare storage apps supplies -o for the overview. Esc cancels.' }
        big { 'Use fzf to choose a size range or supply one. Limit the scan with --path. Review paths before removing anything.' }
        vitals { 'Start with a snapshot, then narrow it to one reading. Missing readings are unknown.' }
        branches { 'Check your work before changing branches. Switching to main requires exactly one local main or master.' }
        history { 'Choose a commit in fzf. Esc cancels without copying a hash.' }
        rollback { 'Use interactive history to identify a commit. Create a separate branch before deciding whether to push.' }
        token { 'Check where credentials come from without displaying the token. Keep tokens out of commands and history.' }
        stale { 'Check the last push before archiving anything. A quiet repository may still be in use.' }
        roots { 'List the folders searched by nav before changing saved search locations.' }
        anchors { 'Give a folder a name so you can start searches there.' }
        bookmarks { 'Revisit a folder directly. Use nav list to see saved names.' }
        listing { 'Start with ls for one directory. Use --tree for branches, --recurse with --depth to limit traversal, or --perms for permissions.' }
        clipboard { 'Copy a file path first, then paste the file in the destination folder.' }
        move { 'Review the source and destination. A cut waits for put. Clipboard paste is separate. -n prevents overwrite and -f can replace files without asking.' }
        environment { 'Set values in this shell or load a trusted file. Avoid putting secrets in your history.' }
        jobs { 'Check the job ID and state before waiting for its output.' }
    }
    Write-PFInstruction $intro $View
    foreach ($row in $page.Rows) {
        Write-Host ''
        Write-PFHelpTaskRow $row $View -Examples
    }
    $back=@("$Root -h $key")
    if ($native) { $back+=$native }
    Write-PFHelpFooter ($back+@("$Root help","$Root find")) $View
}

function Show-PFHelpModule {
    param([string]$Key,[string]$Title,$Topics,$View,[string]$Root,[string]$Native,[string]$Next,[string]$NextHint,[switch]$Shortcuts,
        [switch]$Tasks,[string]$Intro,[string[]]$Related)
    Write-PFHeading "PowerFlow / $Title" $View $script:PowerFlowOS
    if ($Intro) { Write-PFInstruction $Intro $View }
    if ($Shortcuts) {
        Write-Host ''
        Write-PFLine 'Shortcuts' Heading $View
        Show-PFShortHelp -ShortcutsOnly
    }
    foreach ($group in $Topics) {
        if (!$group.Direct) { continue }
        Write-Host ''
        Write-PFLine $group.Heading Heading $View
        foreach ($row in $group.Rows) {
            if ($Tasks) { Write-PFHelpTaskRow $row $View -Examples:($Key -eq 'terminal') }
            else { Write-PFPair $row.Name $row.Synopsis 20 $View }
        }
    }
    $children=@($Topics | Where-Object { !$_.Direct })
    if ($children.Count) {
        Write-Host ''
        Write-PFLine ("Topics"+$View.Separator+"$Root -h $Key <topic>") Heading $View
        foreach ($child in $children) { Write-PFPair $child.Key $child.Title 20 $View }
    }
    if ($Next -or $Native) {
        Write-Host ''
        Write-PFLine 'Try next' Heading $View
        if ($Next) { Write-PFPair "$Root -h $Key $Next" $NextHint 20 $View Example }
        if ($Native) { Write-PFPair $Native 'Read the complete reference' 20 $View Example }
    }
    Write-PFHelpFooter (@($Related | Where-Object { $_ })+@("$Root help","$Root find")) $View
}

function Write-PFHelpMiss {
    param([string]$Root,[string]$Parent,[string]$Word,$Topics,$View)
    if ($Parent -and $Root) {
        Write-PFLine "No matching topic in $Parent." Warning $View
        if ($Word -match '^[a-z]{2,20}$' -and $Topics -and (Test-Path Function:Get-PmxRouteSuggestions)) {
            $keys=@($Topics | Where-Object { !$_.Direct } | ForEach-Object Key)
            $suggestions=@(if ($keys.Count) { Get-PmxRouteSuggestions -Attempted $Word -Routes $keys })
            # A single swapped pair in a short topic costs two ordinary edits.
            if (!$suggestions.Count -and $Word.Length -le 4) {
                for ($i=1;$i -lt $Word.Length;$i++) {
                    $swap=$Word.Substring(0,$i-1)+$Word[$i]+$Word[$i-1]+$Word.Substring($i+1)
                    if ($swap -in $keys) { $suggestions=@($swap.ToLowerInvariant()); break }
                }
            }
            foreach ($key in $suggestions) {
                Write-PFLine "Try $Root -h $Parent $key" Example $View
            }
        }
        Write-PFLine "See $Root -h $Parent" Example $View
    } else {
        $back=if ($Root) { "$Root help" } else { 'pwsh-h' }
        Write-PFLine "Nothing called that here. Try $back." Warning $View
    }
}

function Write-PFHelpIndexRow {
    param([string]$Key,[string]$Description,[string]$Example,$View,[switch]$Header)
    $padded='  '+$Key.PadRight(14)+$Description.PadRight(36)
    if ($Header) {
        Write-PFLine ($padded+$Example) Secondary $View
        Write-PFRule $View ColumnRule
    } elseif ($View.Width -lt 72 -or (Get-PFCells ($padded+$Example)) -gt $View.Width) {
        Write-PFPair $Key $Description 12 $View
        Write-PFLine $Example Example $View '    ' '    '
    } elseif ($View.Color) {
        Write-PFRun ('  '+$Key.PadRight(14)) Command $View -NoNewline
        Write-PFRun $Description.PadRight(36) Body $View -NoNewline
        Write-PFRun $Example Example $View
    } else { Write-Host ($padded+$Example) }
}

function Show-PFManual {
    param([switch]$Detailed)
    $reg=@(Get-PFHelpBrowserRows)
    $view=Get-PFView
    $groups=(Get-PFHelpNavigation).Parents
    $root=$script:PFShortNames | Select-Object -First 1
    Write-Host ''
    Write-PFHeading 'PowerFlow / Command manual' $view $script:PowerFlowOS
    if ($root) {
        Write-PFPair 'Focus' ("$root -h <module>"+$view.Separator+"$root -h <module> <topic>") 7 $view Secondary Example
        Write-PFPair 'Search' "$root find" 7 $view Secondary Example
        Write-PFPair 'Try' "$root -h pmx console" 7 $view Secondary Example
    } else {
        Write-PFPair 'Search' 'pwsh-h -a' 7 $view Secondary Example
        Write-PFPair 'Try' 'pwsh-h git' 7 $view Secondary Example
    }
    Write-Host ''
    if ($view.Width -ge 72) { Write-PFHelpIndexRow 'MODULE' 'WHAT IT COVERS' 'EXAMPLE' $view -Header }
    $category=''
    foreach ($group in $groups) {
        if ($category -ne $group.Category) {
            $category=$group.Category
            Write-Host ''
            Write-PFLine $category Heading $view
        }
        Write-PFHelpIndexRow $group.Key $group.Title $group.Example $view
    }
    Write-Host ''
    $arrow=if ($view.Unicode) { '↓  ' } else { '' }
    Write-PFLine ($arrow+'Scroll for the complete command reference') Secondary $view
    Write-PFRule $view Divider
    Write-PFLine "Command reference  v$script:POWERFLOW_VERSION" Heading $view
    Write-PFLine 'Angle brackets mark required values. Square brackets mark options.' DarkGray $view
    foreach ($group in $groups) {
        Write-Host ''
        if ($group.Key -eq 'yubi') {
            Write-PFLine '🔑 YubiKey' Cyan $view
            Show-PFYubiReference -RowsOnly
            continue
        }
        Write-PFLine "$($group.Key)  /  $($group.Title)" Heading $view
        $previous=''
        foreach ($row in $group.Rows) {
            if ($row.Group -and $row.Group -ne $previous) {
                $previous=$row.Group
                Write-PFLine "Proxmox / $previous" Heading $view '  ' '  '
                if ($Detailed -and $row.GroupHint) { Write-PFLine $row.GroupHint Warning $view '    ' '    ' }
            }
            if ($Detailed) { Show-PFCommandDetail $row -InReference; continue }
            $label=@($row.Syntax)[0]
            if (!$label) { $label=$row.Name }
            $short=@($row.Aliases | Where-Object { $_ -and (!$root -or !($_.StartsWith('powerflow '))) })
            if ($row.Name -eq $root) { $short=@($row.Aliases) }
            if ($row.Section -eq 'PowerFlow' -and $short.Count) {
                $short=@($short | ForEach-Object { $_ -replace "^$root ",'' })
            }
            if ($row.Id -eq 'pmx:tree') { $label='pmx tree  |  pmx -tsmc  |  pmx -t -s -m -c' }
            if ($row.Id -eq 'pmx:pool move') { $label='pmx pool move <vm> <pool>  |  pmx pool mv <vm> <pool>'; $short=@() }
            if ($row.Name -eq 'll') { $label='ll = -lh' }
            if ($row.Name -eq 'la') { $label='la = -a' }
            if ($row.Name -eq "$root help") { $short+='pwsh-h','pwsh-help' }
            $summary=$row.Synopsis
            if ($row.Id -in 'git-bd-force','git-next','git-f') { $summary="Warning  $summary" }
            Write-PFHelpEntry @{Name=$label;Aliases=$short;Synopsis=$summary} 28 $view '    '
            if ($row.Id -eq 'pmx:tree') {
                Write-PFLine 'Disk, RAM, CPU   pmx tree --storage --memory --cpu' Cyan $view '      ' '      '
                Write-PFLine 'Combine s, m and c after -t. Use pmx -c for CPU alone. Bare pmx -s opens host storage.' DarkGray $view '      ' '      '
            }
            if ($row.Name -eq "$root autostart on") {
                Write-PFLine 'Legacy pwsh-autologin enables startup. Bare autostart only checks.' Yellow $view '      ' '      '
            }
        }
    }
    Write-Host ''
}

function Show-PFHelpSections {
    param([string]$Only)

    $reg = Get-PFHelpBrowserRows
    Write-Host ""
    if (-not $Only) {
        Write-Host "🚀 PowerFlow v$script:POWERFLOW_VERSION — $($reg.Count) commands" -ForegroundColor Cyan
        Write-Host "   pwsh-h <section|command>  filters · bare pwsh-h is the manual · pwsh-h -a searches" -ForegroundColor DarkGray
    }

    foreach ($section in (Get-PFHelpSections)) {
        if ($Only -and $section -ne $Only) { continue }
        $rows = @($reg | Where-Object Section -eq $section)
        if ($rows.Count -eq 0) { continue }
        Write-Host ""
        Write-Host $section -ForegroundColor Cyan
        if ($section -eq '🔑 YubiKey') { Show-PFYubiReference -RowsOnly; continue }
        Show-PFHelpRows $rows
    }
    Write-Host ""
}

# ── the detail view (also the fzf preview content) ────────────────────────────
function Show-PFCommandDetail {
    param($Command,[switch]$InReference)
    if ($Command.Name -in 'pfw','powerflow') { Show-PFShortHelp; return }

    Write-Host ""
    $view=Get-PFView
    $label=if ($Command.Syntax) { @($Command.Syntax) -join '  |  ' } else { $Command.Name }
    if ($Command.Aliases.Count) { $label+="  ($($Command.Aliases -join ', '))" }
    if ($Command.Platform -ne 'Both') { $label+="  [$($Command.Platform) only]" }
    Write-PFLine $label Command $view '  ' '    '
    if (!$InReference -and $Command.GroupHint) { Write-PFLine $Command.GroupHint Warning $view '  ' '  ' }
    $summary=if ($Command.Effect) { "$($Command.Effect)  $($Command.Synopsis)" } else { $Command.Synopsis }
    Write-PFLine $summary Body $view '  ' '  '
    if ($Command.Note) { Write-PFLine $Command.Note Warning $view '  ' '  ' }
    if ($Command.Hints -and $Command.Section -eq 'PowerFlow') { Write-PFLine ("Previous names  "+($Command.Hints -join ', ')) DarkGray $view '  ' '    ' }
    if ($Command.Example) { Write-PFLine $Command.Example Example $view '  e.g.  ' '        ' }
    Write-PFLine $Command.Section DarkGray $view '  ' '  '

    # If a lesson exists for this command, say so — the two systems stay linked.
    if ((Get-Command Get-LinuxLesson -ErrorAction SilentlyContinue) -and (Get-LinuxLesson -Command $Command.Name)) {
        Write-PFLine "Lesson  lesson $($Command.Name)" Cyan $view '  ' '  '
    }
    Write-Host ""
}

# ── the fzf browser ───────────────────────────────────────────────────────────
function Show-PFHelpBrowser {
    $reg = @(Get-PFHelpBrowserRows)

    # Invalidate previews even when an update changes only descriptions.
    # fzf's preview runs under cmd on Windows and sh on Linux — reading a
    # file is the one thing both do identically.
    try {
        $pvDir = Join-Path (Get-TempPath) 'powerflow-help'
        $stamp = Join-Path $pvDir 'count.txt'
        $hash = [Security.Cryptography.SHA256]::Create()
        try {
            $digest = [Convert]::ToBase64String($hash.ComputeHash(
                [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject ([ordered]@{
                    Format=3;Platform=$script:PowerFlowOS;Prefixes=$script:PFShortNames;Rows=$reg
                }) -Depth 6 -Compress))))
        } finally { $hash.Dispose() }
        $refresh=!(Test-Path -LiteralPath $stamp) -or (Get-Content -LiteralPath $stamp -ErrorAction SilentlyContinue) -cne $digest
        if ($refresh) { New-Item -ItemType Directory -Path $pvDir -Force -ErrorAction Stop | Out-Null }
        # The same digest covers preview text and selectable rows. Keep the
        # latter only in this session, and never reuse another preview path.
        if ($refresh -or $script:PFFinderRows.Digest -cne $digest -or $script:PFFinderRows.Path -cne $pvDir) {
            $searchGap=' '*[Math]::Max(120,[int](Get-PFView).Width)
            $lines=@(foreach ($c in $reg) {
                if ($c.Id -match '[\p{Cc}\p{Zl}\p{Zp}]') { throw 'Invalid finder ID' }
                $safe=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($c.Id)))
                $file=Join-Path $pvDir "$safe.txt"
                if ($refresh) {
                    $label=if ($c.Syntax) { @($c.Syntax) -join '  |  ' } else { $c.Name }
                    if ($c.Aliases.Count) { $label+='  ('+($c.Aliases -join ', ')+')' }
                    $txt=@(
                        ConvertTo-PFVisibleText $label
                        ''
                        ConvertTo-PFVisibleText "  $($c.Effect)  $($c.Synopsis)"
                        if ($c.Note) { ConvertTo-PFVisibleText "  $($c.Note)" }
                        if ($c.GroupHint) { ConvertTo-PFVisibleText "  $($c.GroupHint)" }
                        if ($c.Example) { ConvertTo-PFVisibleText "  e.g. $($c.Example)" }
                        if ($c.Platform -ne 'Both') { ConvertTo-PFVisibleText "  [$($c.Platform) only]" }
                        ''
                        ConvertTo-PFVisibleText "  $($c.Section)"
                    )
                    [IO.File]::WriteAllText($file,($txt -join "`n")+"`n")
                }
                $suffix=if ($c.Search) { $searchGap+$c.Search }
                $name=ConvertTo-PFVisibleText $c.Name
                $description=ConvertTo-PFVisibleText $c.Synopsis
                "{0}`t{1}`t{2}`t{3}`t{4}" -f $name,$description,$file,$c.Id,(ConvertTo-PFVisibleText $suffix)
            })
            if ($refresh) { $digest | Set-Content -LiteralPath $stamp -ErrorAction Stop }
            $script:PFFinderRows=@{Digest=$digest;Path=$pvDir;Lines=$lines}
        }
    } catch { Show-PFManual; return }
    $reader = if ($script:PowerFlowOS -eq 'linux') { 'cat' } else { 'type' }
    $lines=$script:PFFinderRows.Lines
    try {
        $sel = $lines | fzf `
            --delimiter "`t" --with-nth "1,2,5" --no-hscroll `
            --preview "$reader {3}" --preview-window 'down,7,wrap' `
            --reverse --border=rounded --height=80% `
            --prompt="📖 PowerFlow help: " `
            --header="$($reg.Count) commands — type to filter · Enter for details · Esc to close" `
            --header-first `
            --color="header:bold:cyan,prompt:bold:green,border:cyan"

        $fzfExit = $LASTEXITCODE
    } catch { Write-Host 'The help picker could not open. Use pwsh-h to browse.' -ForegroundColor Yellow; return }
    if ($fzfExit -eq 130) { return }
    if ($fzfExit -eq 1) {
        Write-PFNothingFound 'No command matched what you typed.' -Hint 'pwsh-h lists every section.'
        return
    }
    if ($fzfExit -ne 0 -or $sel -isnot [string] -or $sel -cnotin $lines) {
        Write-Host 'The help picker did not return a valid command. Use pwsh-h to browse.' -ForegroundColor Yellow
        return
    }
    $id = ($sel -split "`t")[3]
    $cmd = $reg | Where-Object Id -ceq $id | Select-Object -First 1
    # The legacy picker opens the full key reference, including the reset warning.
    if ($cmd.Section -eq '🔑 YubiKey') { Show-PFYubiReference; return }
    if ($cmd) { Show-PFCommandDetail $cmd }
}

# ── pwsh-h registration ───────────────────────────────────────────────────────
# pwsh-help is the long name; it takes the same flags, so `pwsh-help --advanced` == `pwsh-h -a`.
Set-Alias pwsh-help pwsh-h
Register-PFCommand -Name 'pwsh-h' -Section '⚙️ CONFIGURATION & SETTINGS' -Aliases @('pwsh-help') `
    -Synopsis 'the command manual - grouped list; -a for the fzf browser' `
    -Example 'pwsh-h · pwsh-h -a · pwsh-h git'
