# Domain: Proxmox | File: proxmox-console.ps1
# Purpose: Keep console access local to the owning Linux node.
# Functions: Get-PmxConsoleBlocker, Invoke-PmxConsoleQuery, Invoke-PmxConsoleTerminal, Get-PmxConsoleTerminalResult
# Depends: none

function Get-PmxConsoleBlocker {
    param([switch]$Check,[switch]$Piped)
    'Sign in as root on the Proxmox node that owns the VM and run pmx console there. Windows cannot open a local Proxmox console.'
}
function Invoke-PmxConsoleQuery {
    param([string]$Operation,[string]$Node,[string[]]$Vmid,[int]$Limit)
    throw (Get-PmxConsoleBlocker)
}
function Invoke-PmxConsoleTerminal { param([string]$Vmid,[string]$Port) }
function Get-PmxConsoleTerminalResult { @{Kind='Unavailable';ExitCode=$null} }
