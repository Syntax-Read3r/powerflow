# ==============================================================================
# PowerFlow — Startup Items
# ==============================================================================
# Domain   : System
# File     : components/system/startup.ps1
# Purpose  : start-folder — see and manage everything that runs at login, from one
#            list, without hunting for the Startup folder
# Functions: start-folder, Resolve-PFStartupChoice, Show-StartupList, Invoke-StartupAction
# Depends  : Get-StartupEntry, Set-StartupEntryState, Remove-StartupEntry,
#            Add-StartupEntry, Get-StartupFolderPath
#            (platform/<os>/adapters/startup.ps1) ; Open-Path ; fzf (optional)
# ==============================================================================
#
# WHY THIS EXISTS
#
# The Startup folder is buried (shell:startup, or six levels into AppData) and it is only
# PART of the story: on Windows most autostart entries live in the registry Run keys, and
# Task Manager's "disable" doesn't delete them, it flags them. So "what starts with my
# machine?" has no single answer anywhere in the OS. start-folder is that single answer.
#
# DISABLE FIRST, DELETE SECOND
#
# The default action (Enter) TOGGLES an entry, because "stop this starting up" is what
# people actually want and it is completely reversible — Windows keeps the entry and
# clears a flag; Linux keeps the .desktop and clears Hidden=true. Deleting is a separate,
# confirmed key (ctrl-d), and it shows the full command first: a deleted registry Run
# value cannot be recovered, since nothing records what its command line was.
# That is the same reasoning as installed-apps' size bands — never put an unreviewable
# list in front of a destructive action.
# ==============================================================================

<#
.SYNOPSIS
    start-folder — manage what runs at login.
.DESCRIPTION
    start-folder            the picker: Enter toggles · ctrl-d deletes · ctrl-o opens
    start-folder list       print the list (no fzf needed; also what pipes get)
    start-folder add <path> add a program to your Startup folder
    start-folder open       open the Startup folder in your file manager

    Windows shows the Startup folders AND the registry Run keys, with each entry's real
    enabled/disabled state (Task Manager disables by flag, not deletion). Linux shows XDG
    autostart .desktop entries, where Hidden=true is the same idea.
.EXAMPLE
    start-folder
    start-folder add "C:\Tools\thing.exe"
#>
function start-folder {
    param([Parameter(Position = 0)][string]$Action, [Parameter(Position = 1)][string]$Target)

    $view=Get-PFView
    switch ($Action.ToLower()) {
        'open' {
            $p = Get-StartupFolderPath
            Write-PFLine $p Example $view
            Open-Path $p
            return
        }
        'add' {
            if (-not $Target) { Write-PFLine "Which program? e.g. start-folder add C:\Tools\thing.exe" Danger $view; return }
            if (Add-StartupEntry -Path $Target) {
                Write-PFLine "Added to startup: $Target" Command $view
                Write-PFLine "(start-folder to see it · Enter there toggles it off)" Secondary $view
            } else {
                Write-PFLine "Could not add '$Target' (does the path exist?)" Danger $view
            }
            return
        }
    }

    $entries = @(Get-StartupEntry)
    if ($entries.Count -eq 0) {
        Write-Host ""
        Write-PFLine 'No desktop startup entries were returned.' Secondary
        Write-PFLine 'Add a program with start-folder add <path>' Example
        Write-Host ""
        return
    }

    # Print mode: asked for explicitly, piped, or no fzf. Never launches a picker.
    $interactive = -not [Console]::IsInputRedirected -and -not [Console]::IsOutputRedirected -and (Get-Command fzf -ErrorAction SilentlyContinue)
    if ($Action -eq 'list' -or -not $interactive) { Show-StartupList $entries; return }

    # ── the picker is a MANAGER ────────────────────────────────────────────────
    # --expect reports which key ended the selection, so one picker does three verbs.
    $lines = @(for ($index=0;$index -lt $entries.Count;$index++) {
        $item=$entries[$index]
        $mark = if ($item.State -eq 'disabled') { '○' } else { '●' }
        $adm  = if ($item.Scope -eq 'machine') { ' 🔒' } else { '' }
        $label=ConvertTo-PFVisibleText "$mark $($item.Name)$adm  ·  $($item.Source)  ·  $($item.Command)"
        "$index`t$label"
    })

    $sel = $lines | fzf `
        --delimiter "`t" --with-nth 2 `
        --expect=ctrl-d,ctrl-o `
        --reverse --border=rounded --height=70% `
        --prompt="🚀 Startup: " `
        --header="● on · ○ off · 🔒 needs admin — Enter toggles · ctrl-d deletes · ctrl-o opens folder · Esc closes" `
        --header-first `
        --color="header:bold:cyan,prompt:bold:green,border:cyan"

    $fzfExit = $LASTEXITCODE
    if ($fzfExit -eq 130) { return }
    if ($fzfExit -eq 1) { Write-PFNothingFound 'No startup entry matched what you typed.'; return }
    $choice=Resolve-PFStartupChoice $lines $sel
    if ($fzfExit -ne 0 -or !$choice) {
        Write-PFLine 'The startup picker did not return a valid entry. Nothing was changed.' Warning
        return
    }
    Invoke-StartupAction -Entry $entries[$choice.Index] -Key $choice.Key
}

function Resolve-PFStartupChoice {
    param([string[]]$Lines,[object[]]$Selection)
    # fzf --expect returns an empty string for Enter, then the exact selected line.
    if ($Selection.Count -ne 2 -or $Selection[0] -isnot [string] -or $Selection[0] -cnotin '','ctrl-d','ctrl-o' -or
        $Selection[1] -isnot [string] -or $Selection[1] -cnotmatch '\A([0-9]+)\t') { return }
    $index=0
    if (![int]::TryParse($Matches[1],[ref]$index) -or $index -ge $Lines.Count -or
        ![string]::Equals($Selection[1],$Lines[$index],[StringComparison]::Ordinal)) { return }
    @{Index=$index;Key=$Selection[0]}
}

function Show-StartupList {
    param($Entries)
    $view=Get-PFView
    $total=if ($Entries.Count -eq 1) { '1 entry' } else { "$($Entries.Count) entries" }
    Write-PFHeading "Desktop startup  $total" $view
    foreach ($group in ($Entries | Group-Object Source)) {
        Write-Host ''
        Write-PFLine $group.Name Heading $view
        foreach ($e in $group.Group) {
            $on=$e.State -ne 'disabled'
            $state=if ($on) { '[on]' } else { '[off]' }
            if ($e.Scope -eq 'machine') { $state+=' [admin]' }
            $mark=if ($view.Unicode) { if ($on) { '● ' } else { '○ ' } }
            $ink=if ($on) { 'Command' } else { 'Secondary' }
            Write-PFPair "$mark$($e.Name) $state" $e.Command 28 $view $ink
        }
    }
    Write-Host ''
    Write-PFLine 'Use start-folder to manage entries or start-folder add <path> to add one.' Example $view
    if ($script:PowerFlowOS -eq 'linux') {
        Write-PFLine 'XDG autostart runs at desktop login. SSH sessions are separate. See systemctl --user for services.' Secondary $view
    }
}

# Apply whichever verb the picker's key selected.
function Invoke-StartupAction {
    param([Parameter(Mandatory)]$Entry, [string]$Key)

    $view=Get-PFView
    switch ($Key) {
        'ctrl-o' {
            $p = Get-StartupFolderPath -Machine:($Entry.Scope -eq 'machine')
            Write-PFLine $p Example $view
            Open-Path $p
        }
        'ctrl-d' {
            Write-Host ""
            Write-PFLine "Delete this startup entry?" Warning $view
            Write-PFLine "$($Entry.Name)" Body $view
            Write-PFLine "$($Entry.Source)" Secondary $view
            Write-PFLine "$($Entry.Command)" Secondary $view
            if ($Entry.Kind -eq 'registry') {
                Write-PFLine "A registry entry cannot be restored — nothing records its command line." Danger $view
                Write-PFLine "Enter (toggle off) is reversible and usually what you want." Secondary $view
            }
            if ([Console]::IsInputRedirected) { Write-PFLine "(need a terminal to confirm)" Secondary $view; return }
            if ((Read-Host "    Type the name to confirm") -ne $Entry.Name) {
                Write-PFLine "Not deleted." Warning $view; return
            }
            if (Remove-StartupEntry -Entry $Entry) { Write-PFLine "Deleted: $($Entry.Name)" Command $view }
            else { Write-PFLine "Could not delete '$($Entry.Name)'." Danger $view }
        }
        '' {
            # Enter → toggle. The reversible verb, so no confirmation.
            $turnOn = ($Entry.State -eq 'disabled')
            $verb   = if ($turnOn) { 'ON' } else { 'OFF' }
            Write-Host ""
            Write-PFLine "Turning $($Entry.Name) $verb ..." Secondary $view
            if (Set-StartupEntryState -Entry $Entry -Enabled $turnOn) {
                Write-PFLine "$($Entry.Name) is now $verb at login" Command $view
                Write-PFLine "(run start-folder again and press Enter to put it back)" Secondary $view
            } else {
                Write-PFLine "Could not change '$($Entry.Name)'." Danger $view
                if ($Entry.Scope -eq 'machine') { Write-PFLine "It is machine-wide — approve the UAC prompt, or run elevated." Secondary $view }
            }
        }
    }
}

$startupOwner=Get-Command startup -ErrorAction SilentlyContinue
$startupAliases=@()
if (!$startupOwner -or ($startupOwner.CommandType -eq 'Alias' -and $startupOwner.Definition -eq 'start-folder')) {
    if (!$startupOwner) { Set-Alias startup start-folder }
    $startupAliases=@('startup')
}

# ── registration ──────────────────────────────────────────────────────────────
Register-PFCommand -Name 'start-folder' -Section '⚙️ CONFIGURATION & SETTINGS' -Aliases $startupAliases `
    -Synopsis 'manage what runs at login - Enter toggles, ctrl-d deletes' `
    -Example 'start-folder · start-folder list · start-folder add C:\t.exe'
