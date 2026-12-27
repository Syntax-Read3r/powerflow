# ==============================================================================
# PowerFlow — Directory Utilities
# ==============================================================================
# Domain   : Navigation
# File     : components/navigation/directory.ps1
# Purpose  : Parent-directory shortcuts, home navigation, back, copy-pwd, and here command
# Functions: here, .., ..., ...., ....., ~, back, copy-pwd
# Depends  : components/navigation/nav.ps1
# ==============================================================================

# ============================================================================
# ENHANCED DIRECTORY INFO
# ============================================================================

<#
.SYNOPSIS
    Show detailed information about current directory
.EXAMPLE
    here    # Show current directory info
#>
$previousHere=Get-Command here -ErrorAction SilentlyContinue
if (!$previousHere -or $previousHere.ScriptBlock.File -eq $PSCommandPath) {
function here {
    if ($args.Count) {
        if ($args.Count -eq 1 -and $args[0] -in 'copy','c') { copy-pwd; return }
        if ($args.Count -eq 1 -and $args[0] -in 'open','o') { open-pwd; return }
        Write-PFFailure 'Use here, here copy or here open.'
        return
    }
    $location = Get-Location
    $items = Get-ChildItem -Force
    $dirs = $items | Where-Object { $_.PSIsContainer }
    $files = $items | Where-Object { -not $_.PSIsContainer }
    $size = ($files | Measure-Object -Property Length -Sum).Sum

    Write-Host "`n📍 Current Location Info:" -ForegroundColor Cyan
    Write-Host "  📁 Path: $($location.Path)" -ForegroundColor Green
    Write-Host "  📊 Contents: $($dirs.Count) directories, $($files.Count) files" -ForegroundColor Green
    Write-Host "  💾 Total Size: $([math]::Round($size / 1MB, 2)) MB" -ForegroundColor Green

    # Show Git info if in repository
    $gitBranch = git rev-parse --abbrev-ref HEAD 2>$null
    if ($gitBranch) {
        Write-Host "  🌳 Git Branch: $gitBranch" -ForegroundColor Green
    }

    # Show project type
    if (Test-Path "package.json") { Write-Host "  📦 Node.js Project" -ForegroundColor Yellow }
    if (Test-Path "Cargo.toml") { Write-Host "  🦀 Rust Project" -ForegroundColor Yellow }
    if (Test-Path "requirements.txt") { Write-Host "  🐍 Python Project" -ForegroundColor Yellow }
    if (Test-Path "go.mod") { Write-Host "  🐹 Go Project" -ForegroundColor Yellow }
}
}

# ============================================================================
# FAST PARENT DIRECTORY SHORTCUTS
# ============================================================================

function Move-PFParentDirectory {
    param([ValidateRange(1,4)][int]$Depth,[string[]]$Target)
    Set-Location -LiteralPath ((@('..') * $Depth) -join '/') -ErrorAction Stop
    if (!$Target) { return }
    $directory=$Target -join ' '
    Write-Host "🔍 Going up $Depth level(s) → '$directory'" -ForegroundColor DarkGray
    $parent=(Get-Location).Path
    nav $directory
    if ($parent -eq (Get-Location).Path) {
        Write-Host "`n📁 Current directory contents:" -ForegroundColor Cyan
        ls
    }
}

function .. {
    param([Parameter(ValueFromRemainingArguments)][string[]]$targetDirParts)
    Move-PFParentDirectory 1 $targetDirParts
}
function ... {
    param([Parameter(ValueFromRemainingArguments)][string[]]$targetDirParts)
    Move-PFParentDirectory 2 $targetDirParts
}
function .... {
    param([Parameter(ValueFromRemainingArguments)][string[]]$targetDirParts)
    Move-PFParentDirectory 3 $targetDirParts
}
function ..... {
    param([Parameter(ValueFromRemainingArguments)][string[]]$targetDirParts)
    Move-PFParentDirectory 4 $targetDirParts
}

function ~ { Set-Location $HOME }

function back {
    try {
        if ($global:NAV_HISTORY -and $global:NAV_HISTORY.Count -ge 2) {
            Set-Location -LiteralPath $global:NAV_HISTORY[-2] -ErrorAction Stop
        } elseif ($PSVersionTable.PSVersion.Major -ge 7) {
            Set-Location -Path '-' -ErrorAction Stop
        } else {
            Write-Host 'No previous directory in history. Session history requires PowerShell 7.' -ForegroundColor Yellow
            return
        }
        Write-Host "🔙 Navigated back to: $((Get-Location).Path)" -ForegroundColor Yellow
    } catch {
        Write-Host 'No previous directory in history or the folder is no longer available.' -ForegroundColor Yellow
    }
}

Set-Alias cd- back              # Traditional cd- syntax

function copy-pwd {
    $path = (Get-Location).Path
    try {
        Copy-ToClipboard $path
        Write-Host "📋 Copied path: $path" -ForegroundColor Green
    } catch { Write-Host 'Clipboard copy failed. Check clipboard access.' -ForegroundColor Yellow }
}

# ── pwsh-h registration ───────────────────────────────────────────────────────
Register-PFCommand -Name '..'       -Aliases @('...', '....', '.....') -Section '🧭 SMART NAVIGATION & BOOKMARKS' -Synopsis 'up one level (each extra dot goes one deeper)'
if ((Get-Command here).ScriptBlock.File -eq $PSCommandPath) { Register-PFCommand -Name 'here'     -Section '🧭 SMART NAVIGATION & BOOKMARKS' -Synopsis 'show the current path, contents and project details' }
Register-PFCommand -Name 'back'     -Aliases @('cd-') -Section '🧭 SMART NAVIGATION & BOOKMARKS' -Synopsis 'return to the previous directory'
Register-PFCommand -Name '~'        -Section '🧭 SMART NAVIGATION & BOOKMARKS' -Synopsis 'go home'
Register-PFCommand -Name 'copy-pwd' -Section '🧭 SMART NAVIGATION & BOOKMARKS' -Synopsis 'copy the current path to the clipboard'
