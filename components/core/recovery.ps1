# ==============================================================================
# PowerFlow — Recovery
# ==============================================================================
# Domain   : Core
# File     : components/core/recovery.ps1
# Purpose  : Provides an interactive recovery and diagnostics menu for fixing PowerFlow issues
# Functions: pwsh-recovery, powerflow-uninstall
# Depends  : components/core/version.ps1, components/help/menu.ps1
# ==============================================================================

<#
.SYNOPSIS
    PowerFlow recovery and diagnostics
.DESCRIPTION
    Provides recovery options when PowerFlow has issues
.EXAMPLE
    pwsh-recovery     # Shows recovery options
#>
function pwsh-recovery {
    Write-Host ""
    Write-Host "🚑 PowerFlow Recovery Options:" -ForegroundColor Red
    Write-Host "═══════════════════════════════" -ForegroundColor Red
    Write-Host ""
    Write-Host "🔄 Quick Fixes:" -ForegroundColor Cyan
    Write-Host "  1. Reload profile: . `$PROFILE" -ForegroundColor DarkGray
    Write-Host "  2. Check dependencies: Get-Command starship,fzf,zoxide,lsd,git" -ForegroundColor DarkGray
    Write-Host "  3. Reinstall tools: $(Get-DependencyInstallHint 'starship fzf zoxide lsd git')" -ForegroundColor DarkGray
    Write-Host ""
    Write-Host "🔧 Recovery Actions:" -ForegroundColor Cyan
    Write-Host '  4. Reinstall from a verified PowerFlow release' -ForegroundColor DarkGray
    Write-Host '  5. Open a clean session without loading your profile' -ForegroundColor DarkGray
    Write-Host "  6. Edit profile manually: code `$PROFILE" -ForegroundColor DarkGray
    Write-Host ""
    Write-Host "📋 Diagnostics:" -ForegroundColor Cyan
    Write-Host "  7. Version info: Get-PowerFlowVersion" -ForegroundColor DarkGray
    Write-Host "  8. Check for PowerFlow updates without installing" -ForegroundColor DarkGray
    Write-Host "  9. Full help: pwsh-h" -ForegroundColor DarkGray
    Write-Host ""

    $choice = Read-Host "Choose an option (1-9) or 'q' to quit"

    switch ($choice) {
        "1" {
            Write-Host "🔄 Reloading profile..." -ForegroundColor Yellow
            . $PROFILE
        }
        "2" {
            Write-Host "🔍 Checking dependencies..." -ForegroundColor Yellow
            $tools = @("starship", "fzf", "zoxide", "lsd", "git")
            foreach ($tool in $tools) {
                $found = Get-Command $tool -ErrorAction SilentlyContinue
                Write-Host "  $tool : $(if ($found) { '✅ Found' } else { '❌ Missing' })" -ForegroundColor $(if ($found) { 'Green' } else { 'Red' })
            }
        }
        "3" {
            Write-Host "📦 Installing dependencies..." -ForegroundColor Yellow
            foreach ($tool in (Get-RequiredTools)) {
                if (Install-Dependency $tool.Name) {
                    Write-Host "  ✅ $($tool.Name)" -ForegroundColor Green
                } else {
                    Write-Host "  ❌ $($tool.Name) — try: $(Get-DependencyInstallHint $tool.Name)" -ForegroundColor Red
                }
            }
        }
        "4" {
            Write-Host "🔄 Reinstalling PowerFlow..." -ForegroundColor Yellow
            Invoke-PFVerifiedReinstall
        }
        "5" {
            Write-Host 'Opening safe mode. Exit to return to this shell.' -ForegroundColor Cyan
            & pwsh -NoProfile
        }
        "6" {
            Open-Editor $PROFILE
        }
        "7" {
            Get-PowerFlowVersion
        }
        "8" {
            Invoke-PFUpdateFlow -Mode Check
        }
        "9" {
            pwsh-h
        }
        "q" {
            Write-Host "👋 Recovery menu closed" -ForegroundColor DarkGray
        }
        default {
            Write-Host "❌ Invalid option" -ForegroundColor Red
        }
    }
}

function powerflow-uninstall {
    $entry=Join-Path $script:PowerFlowRoot 'uninstall.ps1'
    if (!(Test-Path -LiteralPath $entry -PathType Leaf)) {
        Write-Host 'Uninstaller missing. Restore a complete verified installation before removal.' -ForegroundColor Red
        return
    }
    try {
        if ($args.Count -or $MyInvocation.ExpectingInput -or $MyInvocation.PipelineLength -gt 1) {
            throw 'Run the removal command interactively without arguments.'
        }
        Invoke-PFVerifiedRemoval -Root $script:PowerFlowRoot -Platform $script:PowerFlowOS
    }
    catch { Write-Host "Uninstall stopped. $($_.Exception.Message)" -ForegroundColor Red }
}

# ── pwsh-h registration ───────────────────────────────────────────────────────
Register-PFCommand -Name 'pwsh-recovery'       -Section '⚙️ CONFIGURATION & SETTINGS' -Synopsis 'PowerFlow recovery and diagnostics menu'
Register-PFCommand -Name 'powerflow-uninstall' -Section '⚙️ CONFIGURATION & SETTINGS' -Synopsis 'remove PowerFlow; keeps tools you already had'
