# ==============================================================================
# PowerFlow — Settings
# ==============================================================================
# Domain   : Core
# File     : config/PowerFlow.settings.ps1
# Purpose  : Declares all top-level configuration variables used across the profile
# Functions: (none — variables only)
# Depends  : none
# ==============================================================================

# Version management
$script:POWERFLOW_VERSION = "5.9.3"
$script:POWERFLOW_REPO = "Syntax-Read3r/powerflow"
$script:CHECK_PROFILE_UPDATES = $true
$script:CHECK_DEPENDENCIES = $true
$script:CHECK_UPDATES = $true

# Legacy settings retained for upgrades. Generated projects use their own ignored environment files.
$script:DB_USERNAME = ''
$script:DB_PASSWORD = ''

# Suppress progress bars for faster installation
$ProgressPreference = 'SilentlyContinue'












