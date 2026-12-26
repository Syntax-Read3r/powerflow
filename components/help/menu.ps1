# ==============================================================================
# PowerFlow — Help
# ==============================================================================
# Domain   : Help
# File     : components/help/menu.ps1
# Purpose  : pwsh-h — rendered entirely from the command registry
# Functions: pwsh-h, Show-PFManual, Show-PFHelpSections, Show-PFCommandDetail,
#            Show-PFHelpBrowser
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
    param([Parameter(Position = 0)][string]$Topic = '', [switch]$a, [switch]$advanced, [switch]$all)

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
        if ($root -and $Topic -match '^pmx(?: ([\w-]+))?$' -and (Test-Path Function:Get-PmxHelpTopics)) {
            $key=$Matches[1]
            $pmxRows=@($reg | Where-Object Id -like 'pmx:*')
            if (!$key -or $key -in (Get-PmxHelpTopics $pmxRows).Key) {
                Show-PmxHelpFocus $pmxRows $key $root $view
                return
            }
        }
        if ($Topic -eq 'yubikey') { $Topic='yubi' }
        if ($Topic -like 'yubikey *') { $Topic=$Topic -replace '^yubikey ','yubi ' }
        $hit=Get-PFHelpMatch $Topic $reg
        if ($hit) {
            Show-PFCommandDetail $hit
            if ($hit.Section -eq '🔑 YubiKey') { return }
            $children=@($reg | Where-Object { $_.Name.StartsWith($hit.Name+' ',[StringComparison]::OrdinalIgnoreCase) })
            if ($children.Count) { Show-PFHelpRows $children }
            return
        }
        $module=Get-PFHelpIndex $reg | Where-Object Key -eq $Topic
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
            Write-Host "🔍 Commands matching '$Topic':" -ForegroundColor Cyan
            Show-PFHelpRows $near
            Write-Host ""
            return
        }

        Write-Host "❌ Nothing called '$Topic'. Try:  pwsh-h" -ForegroundColor Red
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
            Write-Host ($Indent+(ConvertTo-PFVisibleText $Entry.Name)) -NoNewline -ForegroundColor Green
            Write-Host ((ConvertTo-PFVisibleText $aliases)+$gap) -NoNewline -ForegroundColor DarkGray
            Write-Host $summary
        } else { Write-Host ($Indent+$label+$gap+$summary) }
    } else {
        Write-PFLine $label Green $View $Indent ($Indent+'  ')
        Write-PFLine $summary '' $View ($Indent+'  ') ($Indent+'  ')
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
function Show-PFManual {
    param([switch]$Detailed)
    $reg=@(Get-PFHelpBrowserRows)
    $view=Get-PFView
    $groups=@(Get-PFHelpIndex $reg)
    $root=$script:PFShortNames | Select-Object -First 1
    Write-Host ''
    Write-PFLine "PowerFlow / Command manual   v$script:POWERFLOW_VERSION   $script:PowerFlowOS" Green $view
    if ($root) {
        Write-PFLine "Focus   $root -h <module>   |   $root -h <module> <topic>" Cyan $view
        Write-PFLine "Search  $root find    Try  $root -h pmx console" Cyan $view
    } else { Write-PFLine 'Search  pwsh-h -a    Try  pwsh-h git' Cyan $view }
    Write-Host ''
    $indexWide=$view.Width -ge 72
    if ($indexWide) { Write-PFLine ('MODULE'.PadRight(14)+'WHAT IT COVERS'.PadRight(35)+'EXAMPLE') DarkGray $view }
    $category=''
    foreach ($group in $groups) {
        if ($category -ne $group.Category) { $category=$group.Category; Write-PFLine $category Cyan $view }
        if ($indexWide) {
            Write-PFLine ($group.Key.PadRight(14)+$group.Title.PadRight(35)+$group.Example) '' $view '  ' '    '
        } else {
            Write-PFLine "$($group.Key)  $($group.Title)" Green $view '  ' '    '
            Write-PFLine $group.Example Cyan $view '    ' '    '
        }
    }
    Write-Host ''
    Write-PFLine 'Command reference' Green $view
    Write-PFLine 'Angle brackets mark required values. Square brackets mark options.' DarkGray $view
    foreach ($group in $groups) {
        Write-Host ''
        if ($group.Key -eq 'yubi') {
            Write-PFLine '🔑 YubiKey' Cyan $view
            Show-PFYubiReference -RowsOnly
            continue
        }
        Write-PFLine "$($group.Key)  /  $($group.Title)" Cyan $view
        $previous=''
        foreach ($row in $group.Rows) {
            if ($Detailed) { Show-PFCommandDetail $row; continue }
            if ($row.Group -and $row.Group -ne $previous) {
                $previous=$row.Group
                Write-PFLine "Proxmox / $previous" Cyan $view '  ' '  '
            }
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
            if ($row.Name -in 'git-bd-force','git-next','git-f') { $summary="Warning  $summary" }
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
    param($Command)
    if ($Command.Name -in 'pfw','powerflow') { Show-PFShortHelp; return }
    if ($Command.Section -eq '🔑 YubiKey') { Show-PFYubiReference; return }

    Write-Host ""
    $view=Get-PFView
    $label=if ($Command.Syntax) { @($Command.Syntax) -join '  |  ' } else { $Command.Name }
    if ($Command.Aliases.Count) { $label+="  ($($Command.Aliases -join ', '))" }
    if ($Command.Platform -ne 'Both') { $label+="  [$($Command.Platform) only]" }
    Write-PFLine $label Green $view '  ' '    '
    Write-PFLine $Command.Synopsis '' $view '  ' '  '
    if ($Command.Note) { Write-PFLine $Command.Note Yellow $view '  ' '  ' }
    if ($Command.Hints -and $Command.Section -eq 'PowerFlow') { Write-PFLine ("Previous names  "+($Command.Hints -join ', ')) DarkGray $view '  ' '    ' }
    if ($Command.Example) { Write-PFLine $Command.Example Cyan $view '  e.g.  ' '        ' }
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
                [Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $reg -Compress))))
        } finally { $hash.Dispose() }
        if (-not (Test-Path $stamp) -or (Get-Content $stamp -ErrorAction SilentlyContinue) -cne $digest) {
            New-Item -ItemType Directory -Path $pvDir -Force -ErrorAction Stop | Out-Null
            foreach ($c in $reg) {
                $safe = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($c.Id)))
                $txt  = @("$($c.Name)" + $(if ($c.Aliases.Count) { "  ($($c.Aliases -join ', '))" } else { "" }))
                $txt += ""
                $txt += "  $($c.Synopsis)"
                if ($c.Example)            { $txt += "  e.g. $($c.Example)" }
                if ($c.Platform -ne 'Both'){ $txt += "  [$($c.Platform) only]" }
                $txt += ""
                $txt += "  $($c.Section)"
                $txt -join "`n" | Set-Content -LiteralPath (Join-Path $pvDir "$safe.txt") -Encoding UTF8 -ErrorAction Stop
            }
            $digest | Set-Content -LiteralPath $stamp -ErrorAction Stop
        }

    } catch { Show-PFManual; return }
    $reader = if ($script:PowerFlowOS -eq 'linux') { 'cat' } else { 'type' }
    $lines  = $reg | ForEach-Object {
        $safe = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($_.Id)))
        $suffix = if ($_.Search) { " · $($_.Search)" }
        "{0}`t{1}{2}`t{3}`t{4}" -f $_.Name, $_.Synopsis, $suffix, (Join-Path $pvDir "$safe.txt"), $_.Id
    }

    try {
        $sel = $lines | fzf `
            --delimiter "`t" --with-nth "1,2" --nth 1,2 `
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
    if ($cmd) { Show-PFCommandDetail $cmd }
}

# ── pwsh-h registration ───────────────────────────────────────────────────────
# pwsh-help is the long name; it takes the same flags, so `pwsh-help --advanced` == `pwsh-h -a`.
Set-Alias pwsh-help pwsh-h
Register-PFCommand -Name 'pwsh-h' -Section '⚙️ CONFIGURATION & SETTINGS' -Aliases @('pwsh-help') `
    -Synopsis 'the command manual - grouped list; -a for the fzf browser' `
    -Example 'pwsh-h · pwsh-h -a · pwsh-h git'
