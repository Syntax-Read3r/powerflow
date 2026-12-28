# ==============================================================================
# PowerFlow — Terminal Adapter (Windows)
# ==============================================================================
# Domain   : Platform / Windows
# File     : platform/windows/adapters/terminal.ps1
# Purpose  : Windows Terminal tab management via `wt` and SendKeys automation
# Contract : Test-TerminalSupport, Get-TerminalName, New-TerminalTab,
#            Send-TerminalKeys, Switch-TerminalTab, Close-TerminalTabAt
# Depends  : Copy-ToClipboard (platform/windows/adapters/clipboard.ps1)
# ==============================================================================

# SendKeys lives in Windows Forms — Windows-only, so it is loaded here in the
# adapter rather than in a shared component.
Add-Type -AssemblyName System.Windows.Forms -ErrorAction SilentlyContinue

function Get-TerminalName { return 'Windows Terminal' }

function Test-TerminalSupport {
    return [bool](Get-Command wt -ErrorAction SilentlyContinue)
}

function Send-TerminalKeys {
    param([Parameter(Mandatory)][string]$Keys)
    [System.Windows.Forms.SendKeys]::SendWait($Keys)
}

# Translate a Windows path to its WSL /mnt/<drive>/... equivalent.
function ConvertTo-WslPath {
    param([Parameter(Mandatory)][string]$Path)
    if ($Path -notmatch '\A[A-Za-z]:[\\/][^\r\n\x00]*\z') { throw 'Open a local Windows drive folder first.' }
    $drive = $Path.Substring(0, 1).ToLowerInvariant()
    $rest  = $Path.Substring(3) -replace '\\', '/'
    return "/mnt/$drive/$rest"
}

function Open-PFWslTerminal {
    param([string]$ProfileName, [string]$Path=(Get-Location).Path)
    try {
        $ErrorActionPreference='Stop'
        $wslPath=(ConvertTo-WslPath $Path).Replace("'", "'\''")
        $settings=Get-TerminalSettingsPath
        if (!$settings -or !(Test-Path -LiteralPath $settings -PathType Leaf)) { throw 'Windows Terminal settings.json was not found.' }
        $config=Get-Content -Raw -LiteralPath $settings | ConvertFrom-Json
        $profiles=if ($config.profiles.list) { $config.profiles.list } else { $config.profiles }
        $choices=@($profiles | Where-Object {
            !$_.hidden -and $_.name -and $(if ($ProfileName) { $_.name -eq $ProfileName } else { $_.name -match '^Ubuntu(?:$|[- ])' })
        })
        if ($choices.Count -ne 1) {
            throw 'Choose exactly one visible Windows Terminal profile with open-wsl-simple -ProfileName "Profile name".'
        }
        $name=[string]$choices[0].name
        $selector=$name
        $id=[guid]::Empty
        if ([guid]::TryParse($choices[0].guid,[ref]$id)) { $selector=$id.ToString('B') }
        elseif ($selector -match '[;"\p{C}]|^-') { throw 'Select a Terminal profile with a valid GUID.' }
        if (!(Test-TerminalSupport)) { throw 'Install Windows Terminal and enable the wt app execution alias.' }
        wt -w 0 nt -p $selector
        if ($LASTEXITCODE -ne 0) { throw 'Windows Terminal rejected the tab request.' }
        $command="cd '$wslPath'"
        Write-Host "🐧 Requested $name. Navigate with $command" -ForegroundColor Cyan
        try {
            Copy-ToClipboard $command
            Write-Host '📋 Command copied to clipboard.' -ForegroundColor Green
        } catch { Write-Host 'Clipboard copy failed. Use the command above.' -ForegroundColor Yellow }
        return $true
    } catch {
        Write-Host "❌ Could not open WSL. $($_.Exception.Message)" -ForegroundColor Red
        return $false
    }
}

# Open a new terminal tab running $Shell, starting in $Path.
# Supported shells: pwsh | cmd | wsl (ubuntu/u/bash) | default
function New-TerminalTab {
    param(
        [string]$Shell = 'pwsh',
        [string]$Path  = (Get-Location).Path
    )

    if (!(Test-TerminalSupport)) { Write-Host 'Windows Terminal is unavailable. Check the wt app execution alias.' -ForegroundColor Yellow; return $false }
    switch ($Shell.ToLower()) {
        { $_ -in @('ubuntu', 'u', 'wsl', 'bash') } {
            return Open-PFWslTerminal -Path $Path
        }

        { $_ -in @('pwsh', 'powershell', 'ps') } {
            wt -w 0 nt -p "PowerShell" --startingDirectory "$Path"
            if ($LASTEXITCODE -ne 0) { Write-Host 'Windows Terminal rejected the tab request.' -ForegroundColor Red; return $false }
            Write-Host "💻 Opened new PowerShell tab in: $Path" -ForegroundColor Green
            return $true
        }

        { $_ -in @('cmd', 'command') } {
            wt -w 0 nt -p "Command Prompt" --startingDirectory "$Path"
            if ($LASTEXITCODE -ne 0) { Write-Host 'Windows Terminal rejected the tab request.' -ForegroundColor Red; return $false }
            Write-Host "⚡ Opened new Command Prompt tab in: $Path" -ForegroundColor Green
            return $true
        }

        default {
            wt -w 0 nt --startingDirectory "$Path"
            if ($LASTEXITCODE -ne 0) { Write-Host 'Windows Terminal rejected the tab request.' -ForegroundColor Red; return $false }
            Write-Host "🆕 Opened new tab in: $Path" -ForegroundColor Green
            return $true
        }
    }
}

# Switch tabs. -Index 1..9 jumps to that tab; -Direction Next/Prev cycles.
function Switch-TerminalTab {
    param(
        [int]$Index,
        [ValidateSet('Next', 'Prev')][string]$Direction
    )

    if ($Direction -eq 'Next') { Send-TerminalKeys "^{TAB}";  return $true }
    if ($Direction -eq 'Prev') { Send-TerminalKeys "^+{TAB}"; return $true }

    # PowerFlow numbers tabs from 1. Windows Terminal's focus-tab uses
    # zero-based positions in the most recently active window (-w 0).
    if ($Index -lt 1 -or $Index -gt 9) {
        Write-Host 'Choose a tab number from 1 to 9.' -ForegroundColor Yellow
        return $false
    }
    if (!$env:WT_SESSION) {
        Write-Host 'Run this command inside Windows Terminal in the window you want to switch.' -ForegroundColor Yellow
        return $false
    }
    $wt = Get-Command wt.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (!$wt) {
        Write-Host 'Enable the wt.exe app execution alias for Windows Terminal, then try again.' -ForegroundColor Yellow
        return $false
    }
    try {
        $ErrorActionPreference = 'Stop'
        & $wt.Source -w 0 focus-tab -t ($Index - 1) | Out-Null
        if ($LASTEXITCODE -eq 0) { return $true }
    } catch {
        # Launch errors and rejected requests have the same recovery path.
    }
    Write-Host "Windows Terminal could not process the switch to tab $Index. Select it manually and check that Windows Terminal is up to date." -ForegroundColor Yellow
    return $false
}

function Close-TerminalTabAt {
    param([Parameter(Mandatory)][int]$Index)

    # A successful focus request does not establish which tab received focus.
    Write-Host "No tab closed. Windows Terminal cannot verify tab $Index. Select it, check your work and close it manually." -ForegroundColor Yellow
    return $false
}
