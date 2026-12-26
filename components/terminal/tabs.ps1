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
        Write-Host "➡️ Switched to next tab" -ForegroundColor Cyan
    }
}

function prev-t {
    if (Switch-TerminalTab -Direction Prev) {
        Write-Host "⬅️ Switched to previous tab" -ForegroundColor Cyan
    }
}

function Test-PFTabIndex {
    param([int]$Index)
    if ($Index -ge 1 -and $Index -le 9) { return $true }
    Write-Host "❌ Tab index must be between 1–9" -ForegroundColor Red
    return $false
}

function open-t {
    param([int]$index)

    if (!(Test-PFTabIndex $index)) { return }

    if (Switch-TerminalTab -Index $index) {
        Write-Host "🔀 Switched to tab $index" -ForegroundColor Cyan
    }
}

function close-t {
    param([int]$index)

    if (!(Test-PFTabIndex $index)) { return }

    if (Close-TerminalTabAt -Index $index) {
        Write-Host "🗑 Closed tab $index" -ForegroundColor Yellow
    }
}

# ── pwsh-h registration ───────────────────────────────────────────────────────
Register-PFCommand -Name 'open-nt'   -Section '🪟 TERMINAL TABS' -Synopsis 'open a tab in Windows Terminal or a tmux window on Linux'
Register-PFCommand -Name 'close-ct'  -Section '🪟 TERMINAL TABS' -Synopsis 'exit this PowerShell session'
Register-PFCommand -Name 'next-t'    -Aliases @('prev-t') -Section '🪟 TERMINAL TABS' -Synopsis 'switch to the next / previous tab'
Register-PFCommand -Name 'open-t'    -Section '🪟 TERMINAL TABS' -Synopsis 'switch to tab N' -Example 'open-t 3'
Register-PFCommand -Name 'close-t'   -Section '🪟 TERMINAL TABS' -Synopsis 'close tab N'
Register-PFCommand -Name 'send-keys' -Section '🪟 TERMINAL TABS' -Synopsis 'send explicit keystrokes to the active terminal'
