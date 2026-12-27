# ==============================================================================
# PowerFlow — Terminal Tab Management
# ==============================================================================
# Domain   : Terminal
# File     : components/terminal/tabs.ps1
# Purpose  : Open, close and navigate terminal tabs
# Functions: send-keys, open-nt, close-ct, next-t, prev-t, open-t, close-t
# Depends  : New-TerminalTab, Switch-TerminalTab, Close-TerminalTabAt,
#            Send-TerminalKeys (platform/<os>/adapters/terminal.ps1)
# ==============================================================================
#
# Windows -> Windows Terminal tabs (wt + SendKeys)
# Linux   -> tmux windows
# The adapter hides the difference; this file only expresses the commands.
# ==============================================================================

function send-keys {
    param([string]$keys)
    Send-TerminalKeys $keys
}

function open-nt {
    param([string]$Shell = "pwsh")
    New-TerminalTab -Shell $Shell -Path (Get-Location).Path | Out-Null
}

function close-ct { exit }

function next-t {
    if (Switch-TerminalTab -Direction Next) {
        Write-Host "➡️ Requested switch to next tab" -ForegroundColor Cyan
    }
}

function prev-t {
    if (Switch-TerminalTab -Direction Prev) {
        Write-Host "⬅️ Requested switch to previous tab" -ForegroundColor Cyan
    }
}

function Test-PFTabIndex {
    param($Index)
    if (($Index -is [int] -or $Index -is [long] -or $Index -is [string]) -and "$Index" -cmatch '\A[1-9]\z') { return $true }
    Write-Host "❌ Tab index must be between 1–9" -ForegroundColor Red
    return $false
}

function open-t {
    param($index)
    if ($args.Count) { Write-PFFailure 'Use one tab number from 1 to 9.'; return }

    if (!(Test-PFTabIndex $index)) { return }

    if (Switch-TerminalTab -Index $index) {
        Write-Host "🔀 Requested switch to tab $index" -ForegroundColor Cyan
    }
}

function close-t {
    param($index)
    if ($args.Count) { Write-PFFailure 'Use one tab number from 1 to 9.'; return }

    if (!(Test-PFTabIndex $index)) { return }

    if (Close-TerminalTabAt -Index $index) {
        Write-Host "🗑 Closed tab $index" -ForegroundColor Yellow
    }
}

# ── pwsh-h registration ───────────────────────────────────────────────────────
Register-PFCommand -Name 'open-nt'   -Section '🪟 TERMINAL TABS' -Synopsis 'open a tab in Windows Terminal or a tmux window on Linux'
Register-PFCommand -Name 'close-ct'  -Section '🪟 TERMINAL TABS' -Synopsis 'exit this PowerShell session'
Register-PFCommand -Name 'next-t'    -Section '🪟 TERMINAL TABS' -Synopsis 'switch to the next tab'
Register-PFCommand -Name 'prev-t' -Section '🪟 TERMINAL TABS' -Synopsis 'switch to the previous tab'
Register-PFCommand -Name 'open-t'    -Section '🪟 TERMINAL TABS' -Synopsis 'switch to tab N' -Example 'open-t 3'
Register-PFCommand -Name 'close-t'   -Section '🪟 TERMINAL TABS' -Synopsis 'close tab N'
Register-PFCommand -Name 'send-keys' -Section '🪟 TERMINAL TABS' -Synopsis 'send explicit keystrokes to the active terminal'

function Invoke-PFTab {
    if (!(Test-PFTaskInvocation $MyInvocation.InvocationName)) { return }
    if (!$args.Count -or ($args.Count -eq 1 -and $args[0] -in 'help','-h','--help')) {
        Show-PFHelpMenu -Topic tab -Focused
        return
    }
    if ($args[0] -is [string]) {
        switch ($args[0]) {
            new {
                if ($args.Count -eq 1) { open-nt; return }
                if ($args.Count -eq 2 -and $args[1] -is [string] -and $args[1] -match '^[a-z0-9_-]+$' -and $args[1] -notmatch '^-') {
                    open-nt -Shell $args[1]; return
                }
            }
            go    { if ($args.Count -eq 2) { open-t -Index $args[1]; return } }
            close { if ($args.Count -eq 2) { close-t -Index $args[1]; return } }
            next  { if ($args.Count -eq 1) { next-t; return } }
            prev  { if ($args.Count -eq 1) { prev-t; return } }
        }
    }
    Write-PFFailure 'No tab action taken. Use tab new, go <1–9>, next, prev or close <1–9>.'
}

function Invoke-PFTerminal {
    if (!(Test-PFTaskInvocation $MyInvocation.InvocationName)) { return }
    if (!$args.Count -or ($args.Count -eq 1 -and $args[0] -in 'help','-h','--help')) {
        Show-PFHelpMenu -Topic terminal -Focused; return
    }
    if ($args.Count -eq 2 -and $args[0] -eq 'send' -and $args[1] -is [string] -and $args[1].Length) {
        Write-PFWarning 'Check focus before sending keys. Never send secrets.'
        try { send-keys -Keys $args[1] }
        catch { Write-PFFailure 'The terminal could not accept the key request. Check the focused terminal.' }
        return
    }
    if ($args.Count -eq 1 -and $args[0] -eq 'settings' -and $script:PowerFlowOS -eq 'windows') { pwsh-settings; return }
    if ($args.Count -eq 2 -and $args[0] -eq 'font' -and $args[1] -in 'status','install') {
        Invoke-PowerFlowCommand font $args[1]; return
    }
    Write-PFFailure 'Use terminal help to check commands and arguments.'
}
if (Get-Command Register-PFTaskName -ErrorAction SilentlyContinue) {
    Register-PFTaskName tab Invoke-PFTab '🪟 TERMINAL TABS' 'Open, switch or close a terminal tab'
    foreach ($name in 'terminal','term') {
        Register-PFTaskName $name Invoke-PFTerminal '🪟 TERMINAL' 'Terminal settings, fonts and explicit key sending'
    }
}
