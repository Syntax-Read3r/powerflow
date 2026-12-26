# ==============================================================================
# PowerFlow — WSL Launcher
# ==============================================================================
# Domain   : Terminal
# File     : windows-only/wsl.ps1
# Purpose  : Open Ubuntu/WSL tabs with path bridging from Windows to WSL filesystem
# Functions: open-ubuntu, open-wsl-simple
# Depends  : platform/windows/adapters/terminal.ps1
# ==============================================================================

function open-ubuntu {
    Open-PFWslTerminal | Out-Null
}

function open-wsl-simple {
    param([string]$ProfileName)
    Open-PFWslTerminal -ProfileName $ProfileName | Out-Null
}

# ── pwsh-h registration ───────────────────────────────────────────────────────
Register-PFCommand -Name 'open-ubuntu'     -Section '🐧 WSL (WINDOWS-ONLY)' -Synopsis 'open a WSL Ubuntu tab in Windows Terminal' -Platform 'Windows'
Register-PFCommand -Name 'open-wsl-simple' -Section '🐧 WSL (WINDOWS-ONLY)' -Synopsis 'open a named Windows Terminal profile' -Example 'open-wsl-simple -ProfileName "Demo Linux"' -Platform 'Windows'
