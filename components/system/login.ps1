# ==============================================================================
# PowerFlow — Login Launch
# ==============================================================================
# Domain   : System
# File     : components/system/login.ps1
# Purpose  : pwsh-autologin — turn "start PowerFlow on login" on or off, without
#            re-running the installer
# Functions: pwsh-autologin
# Depends  : login adapter — Get-LoginLaunchState, Enable-LoginLaunch,
#            Disable-LoginLaunch
# ==============================================================================
#
# The runtime twin of install.sh --auto-login. On Linux it toggles the guarded
# ~/.bashrc hook (the adapter writes the identical block the installer does). On
# Windows there is nothing to toggle — pwsh always loads $PROFILE — and the command
# says so. All ~/.bashrc work is in the adapter; this only renders.
# ==============================================================================

<#
.SYNOPSIS
    pwsh-autologin — start PowerFlow automatically when you log in (Linux).
.DESCRIPTION
    pwsh-autologin          turn it on (the common case)
    pwsh-autologin on       same
    pwsh-autologin off      turn it off — you'll land in bash; run `pwsh` by hand
    pwsh-autologin status   show the current setting, change nothing

    Guarded so it can never lock you out: if pwsh is ever removed you still get bash.
.EXAMPLE
    pwsh-autologin
#>
function pwsh-autologin {
    param([ValidateSet('', 'on', 'off', 'status')][string]$Mode = '')

    $state = Get-LoginLaunchState

    # Windows: no login-shell hook exists — PowerFlow loads on every pwsh start.
    if ($state -eq 'always') {
        Write-Host ""
        Write-Host "ℹ️  On Windows, PowerFlow loads automatically every time PowerShell 7 runs —" -ForegroundColor Cyan
        Write-Host "   there is no login hook to toggle." -ForegroundColor DarkGray
        Write-Host "   If a new terminal opens Windows PowerShell 5.1 or cmd instead, set" -ForegroundColor DarkGray
        Write-Host "   'PowerShell' (7+) as your terminal's default profile." -ForegroundColor DarkGray
        Write-Host ""
        return
    }

    if ($Mode -eq 'status') {
        $view=Get-PFView
        $root=$script:PFShortNames | Select-Object -First 1
        $command=if ($root) { "$root autostart" } else { 'pwsh-autologin' }
        if ($state -eq 'on') {
            Write-PFLine 'PowerFlow starts automatically after Bash login.' Command $view
            Write-PFLine "Turn it off with $command off" Example $view
        } else {
            Write-PFLine 'Automatic startup is off. You stay in Bash at login.' Secondary $view
            Write-PFLine "Turn it on with $command on" Example $view
        }
        return
    }

    if ($Mode -eq 'off') {
        if ($state -eq 'off') {
            Write-Host "⭕ Already off — PowerFlow does not start on login." -ForegroundColor Yellow
            return
        }
        if (Disable-LoginLaunch) {
            Write-Host "✅ Off. Your next login lands in bash." -ForegroundColor Green
            Write-Host "   Start PowerFlow by hand with 'pwsh', or re-enable:  pwsh-autologin" -ForegroundColor DarkGray
        } else {
            Write-Host "❌ Could not update ~/.bashrc." -ForegroundColor Red
        }
        return
    }

    # default / 'on' → enable
    if ($state -eq 'on') {
        Write-Host "✅ PowerFlow already starts on login. (pwsh-autologin off to undo)" -ForegroundColor Green
        return
    }
    if (Enable-LoginLaunch) {
        Write-Host "✅ PowerFlow will now start automatically on login." -ForegroundColor Green
        Write-Host "   Test it WITHOUT logging out:  bash -l" -ForegroundColor Cyan
        Write-Host "   Undo any time:  pwsh-autologin off" -ForegroundColor DarkGray
    } else {
        Write-Host "❌ Could not write the login hook to ~/.bashrc." -ForegroundColor Red
    }
}

<#
.SYNOPSIS
    pwsh-exit — step out of PowerFlow to bash WITHOUT closing your SSH session.
.DESCRIPTION
    When --auto-login is on, the ~/.bashrc hook runs `exec pwsh`, which REPLACES bash —
    so pwsh IS your login shell and a plain `exit` ends the whole SSH session. There is no
    bash underneath to fall back to. `pwsh-exit` starts one: you drop to a bash prompt with
    the connection still open, and PowerFlow steps aside until you leave that bash.

    (pwsh has no native `exec`, so bash runs as a child and pwsh resumes — then exits —
    when you leave it. Practically: you're in bash, still connected, PowerFlow out of the
    way.)
.EXAMPLE
    pwsh-exit          # → bash prompt, SSH still up.  'pwsh' returns; 'exit' disconnects.
#>
function pwsh-exit {
    if ($script:PowerFlowOS -ne 'linux') {
        Write-Host ""
        Write-Host "ℹ️  pwsh-exit is for Linux servers where PowerFlow is your SSH login shell." -ForegroundColor Cyan
        Write-Host "   On Windows, PowerFlow isn't your shell — just type 'exit' or close the tab." -ForegroundColor DarkGray
        Write-Host ""
        return
    }
    if (-not (Get-Command bash -CommandType Application -ErrorAction SilentlyContinue)) {
        Write-Host "❌ bash not found on this system." -ForegroundColor Red
        return
    }
    Write-Host "🐚 Stepping out to bash — your SSH connection stays open." -ForegroundColor Cyan
    Write-Host "   'pwsh' brings PowerFlow back  ·  'exit' from bash ends the session" -ForegroundColor DarkGray
    & bash
    exit
}

# ── pwsh-h registration ───────────────────────────────────────────────────────
Register-PFCommand -Name 'pwsh-autologin' -Platform 'Linux' -Section '⚙️ CONFIGURATION & SETTINGS' -Synopsis 'start PowerFlow on login (on/off) - no installer re-run' -Example 'pwsh-autologin · pwsh-autologin off'
Register-PFCommand -Name 'pwsh-exit' -Platform 'Linux' -Section '⚙️ CONFIGURATION & SETTINGS' -Synopsis 'drop to bash without closing your SSH session (exit closes it)' -Example 'pwsh-exit'
