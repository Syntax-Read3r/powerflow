# ==============================================================================
# PowerFlow — Power Adapter (Linux)
# ==============================================================================
# Domain   : Platform / Linux
# File     : platform/linux/adapters/power.ps1
# Purpose  : Schedule and cancel a system shutdown via shutdown(8)
# Contract : Invoke-Shutdown, Stop-Shutdown
# Depends  : Test-Admin (platform/linux/adapters/elevation.ps1)
# ==============================================================================
#
# `shutdown -h +N` schedules; `shutdown -c` cancels. Both need root, so elevate
# with sudo when the session is not already root.
# ==============================================================================

# Resolve the application before invocation. The public function has the same
# name and would otherwise receive its own native flags in a root shell.
function Invoke-PFLinuxPowerCommand {
    param([string[]]$Arguments)
    $binary = Get-Command shutdown -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (!$binary) { Write-Host 'shutdown(8) is unavailable.' -ForegroundColor Red; return $false }
    if (Test-Admin) { & $binary.Source @Arguments 2>&1 | Out-Null }
    else {
        $elevate = Get-Command sudo -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (!$elevate) { return $false }
        # Let sudo resolve the system utility on its own trusted path.
        & $elevate.Source -- shutdown @Arguments 2>&1 | Out-Null
    }
    return ($LASTEXITCODE -eq 0)
}

function Invoke-Shutdown {
    param([Parameter(Mandatory)][ValidateRange(10,360)][int]$Minutes)
    Invoke-PFLinuxPowerCommand @('-h',"+$Minutes")
}

function Stop-Shutdown { Invoke-PFLinuxPowerCommand @('-c') }
