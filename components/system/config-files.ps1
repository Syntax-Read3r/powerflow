# ==============================================================================
# PowerFlow — Configuration File Utilities
# ==============================================================================
# Domain   : System
# File     : components/system/config-files.ps1
# Purpose  : Open the PowerShell profile, Starship config, and terminal settings
# Functions: pwsh-profile, pwsh-starship, pwsh-settings
# Depends  : Open-Editor, Get-StarshipConfigPath, Get-TerminalSettingsPath
#            (platform/<os>/adapters/)
# ==============================================================================

function Open-PFConfigurationFile {
    param([ValidateSet('Profile','Starship','Terminal')][string]$Kind)
    try {
        $ErrorActionPreference='Stop'
        $path=switch ($Kind) {
            Profile { $PROFILE }
            Starship { Get-StarshipConfigPath }
            Terminal { Get-TerminalSettingsPath }
        }
        if (!$path) {
            Write-Host 'Windows Terminal settings are unavailable here. Configure your terminal emulator directly.' -ForegroundColor Yellow
            return
        }
        if (!(Test-Path -LiteralPath $path -PathType Leaf)) {
            Write-Host "Could not find $Kind settings at $path." -ForegroundColor Yellow
            return
        }
        Open-Editor $path
        Write-Host "📄 Opened $Kind settings in your editor." -ForegroundColor Cyan
    } catch { Write-Host "Could not open $Kind settings. $($_.Exception.Message)" -ForegroundColor Red }
}

function pwsh-profile  { Open-PFConfigurationFile Profile }
function pwsh-starship { Open-PFConfigurationFile Starship }
function pwsh-settings { Open-PFConfigurationFile Terminal }

# ── pwsh-h registration ───────────────────────────────────────────────────────
Register-PFCommand -Name 'pwsh-profile'  -Section '⚙️ CONFIGURATION & SETTINGS' -Synopsis 'open the PowerShell profile in your editor'
Register-PFCommand -Name 'pwsh-starship' -Section '⚙️ CONFIGURATION & SETTINGS' -Synopsis 'open the Starship prompt config'
Register-PFCommand -Name 'pwsh-settings' -Section '⚙️ CONFIGURATION & SETTINGS' -Synopsis 'open the terminal settings' -Platform 'Windows'
