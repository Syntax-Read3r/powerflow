#Requires -Version 7.0

<#
.SYNOPSIS
    PowerFlow uninstaller — shared by Windows and Linux.
.DESCRIPTION
    Reads the manifest written at install time and removes EXACTLY what PowerFlow
    placed — nothing else.

    The rule that makes this safe:

        A dependency with installedByPowerFlow = false is NEVER touched.

    If you already had fzf before installing PowerFlow, uninstalling PowerFlow does
    not remove fzf. The old Ubuntu port's uninstaller deleted ~/.bashrc outright,
    and the old Windows one ripped out shared Scoop tools regardless of who
    installed them. A manifest is precisely what prevents that class of mistake.
.PARAMETER Yes
    Assume yes; no prompts (CI-safe).
.PARAMETER Purge
    Also remove user data (bookmarks).
.PARAMETER KeepDeps
    Do not remove any dependencies, even ones PowerFlow installed.

Scoop is kept by default, including under -Yes. On an interactive Windows uninstall,
PowerFlow asks separately whether Scoop should also be removed. Answering yes displays
the shared-package-manager risks before Scoop asks for final confirmation.
#>

param(
    [switch]$Yes,
    [switch]$Purge,
    [switch]$KeepDeps,
    [switch]$FromProfile
)

$ErrorActionPreference = "Stop"

Write-Host ""
Write-Host "🗑️  PowerFlow Uninstall" -ForegroundColor Cyan
Write-Host "======================" -ForegroundColor Cyan
Write-Host ""

$profileDir   = Split-Path $PROFILE -Parent
$manifestPath = Join-Path $profileDir '.powerflow-manifest.json'

$platformName=if ($IsWindows) { 'windows' } else { 'linux' }
if (!$PSScriptRoot -or !(Test-Path -LiteralPath (Join-Path $PSScriptRoot 'platform/common/installation-inventory.ps1'))) {
    throw 'Run uninstall.ps1 from the installed profile or a complete trusted PowerFlow distribution.'
}
. (Join-Path $PSScriptRoot 'platform/common/installation-inventory.ps1')
$inventory=Get-PFInstallationInventory $profileDir $platformName
$manifest=$inventory.Record
if ($inventory.Changed -contains $PROFILE) { throw 'The profile has been edited. Preserve your changes and restore the matching PowerFlow profile before removing it.' }
if ($PSScriptRoot -ceq $profileDir) {
    foreach ($relative in 'platform/common/powerflow-update.ps1',"platform/$platformName/adapters/locations.ps1",
        "platform/$platformName/adapters/packages.ps1","platform/$platformName/adapters/fonts.ps1") {
        $helper=Join-Path $profileDir $relative
        if (!$inventory.Files[$helper] -or $inventory.Changed -contains $helper) { throw "Restore the matching adapter before removal: $relative" }
    }
}
. (Join-Path $PSScriptRoot "platform/$platformName/adapters/locations.ps1")
. (Join-Path $PSScriptRoot 'platform/common/powerflow-update.ps1')
$storage=Get-PFUpgradeStorage $profileDir
$installLock=Enter-PFUpgradeLock $storage
if (!$installLock) { throw 'Another operation is using the profile. Retry later.' }
$transaction=$null
$committed=$false
try {
$removeFiles=@($manifest.files | Where-Object { $inventory.Files[$_] -and $inventory.Changed -notcontains $_ })
$removableDeps = @()
$keptDeps      = @()
if ($manifest.dependencies) {
    if (-not $KeepDeps) {
        $removableDeps = @($manifest.dependencies | Where-Object { $_.installedByPowerFlow })
    }
    $keptDeps = @($manifest.dependencies | Where-Object { $KeepDeps -or -not $_.installedByPowerFlow })
}
# A font is not a package-manager package — it uninstalls via the fonts adapter, not
# `apt remove nerd-font`. Split it out from the CLI tools.
$removableFonts = @($removableDeps | Where-Object { $_.kind -eq 'font' })
$removableTools = @($removableDeps | Where-Object { $_.kind -ne 'font' })

# ── Show exactly what will happen BEFORE doing any of it ──────────────────────
Write-Host "PowerFlow v$($manifest.version) ($($manifest.platform))" -ForegroundColor White
Write-Host "Installed: $($manifest.installedAt)" -ForegroundColor DarkGray
Write-Host ""
Write-Host "Will REMOVE:" -ForegroundColor Yellow
Write-Host "  • $($removeFiles.Count) verified PowerFlow files in $profileDir" -ForegroundColor DarkGray
Write-Host '  • Untracked files, private data and backups stay in place.' -ForegroundColor DarkGray
foreach ($file in $inventory.Changed) { Write-Host "  Keep edited file: $file" -ForegroundColor Yellow }
if ($manifest.optionalDependencies) {
    Write-Host '  • Optional tools stay installed.' -ForegroundColor DarkGray
}
if ($removableDeps.Count -gt 0) {
    Write-Host "  • dependencies PowerFlow installed: $(($removableDeps.name) -join ', ')" -ForegroundColor DarkGray
}
if ($Purge) { Write-Host "  • user data: bookmarks, navigation roots and SSH server list (-Purge)" -ForegroundColor DarkGray }

if ($keptDeps.Count -gt 0) {
    Write-Host ""
    Write-Host "Will KEEP:" -ForegroundColor Green
    Write-Host "  • $(($keptDeps.name) -join ', ')" -ForegroundColor DarkGray
}

if ($manifest.backup) {
    Write-Host ""
    Write-Host "Will RESTORE your previous profile from:" -ForegroundColor Cyan
    Write-Host "  • $($manifest.backup)" -ForegroundColor DarkGray
}

Write-Host ""
if (!$Yes) {
    $confirmed=if ($FromProfile) { (Read-Host 'Type yes to uninstall PowerFlow') -eq 'yes' }
               else { (Read-Host 'Proceed? (y/N)') -eq 'y' }
    if (!$confirmed) { Write-Host 'Cancelled. Nothing was removed.'; return }
    if ($FromProfile -and $removableDeps.Count -and (Read-Host 'Also remove the listed PowerFlow-installed tools? (y/N)') -ne 'y') {
        $removableTools=@()
        $removableFonts=@()
    }
}
if ((Get-PFInstallHash $manifestPath) -cne $inventory.Digest -or
    ($inventory.ReceiptHash -and (Get-PFInstallHash $inventory.ReceiptPath) -cne $inventory.ReceiptHash) -or
    ($manifest.backup -and (Get-PFInstallHash $manifest.backup) -cne $inventory.BackupHash)) {
    throw 'Installation or original backup changed. Review again.'
}
foreach ($file in $removeFiles) {
    Assert-PFInstallPath $file
    if ((Get-PFInstallHash $file) -cne $inventory.Files[$file]) { throw "File changed since preview: $file" }
}
$transaction=Start-PFInstallTransaction $profileDir

# Scoop is a prerequisite but also shared infrastructure: it may now own tools the
# user installed for completely unrelated work. Never infer permission from -Yes,
# -Purge, or from removing PowerFlow-owned dependencies. Ask separately, show the
# consequences only after opt-in, and leave Scoop's own final y/N gate intact.
$removePackageManager = $false
$packageAdapter = Join-Path $PSScriptRoot "platform/$platformName/adapters/packages.ps1"
if (!$KeepDeps -and $manifest.platform -eq 'windows' -and (Test-Path -LiteralPath $packageAdapter)) {
    . $packageAdapter
    if (Test-PackageManager) {
        if ($Yes -or [Console]::IsInputRedirected) {
            Write-Host "📦 Scoop will be kept (automatic uninstall never removes the shared package manager)." -ForegroundColor Green
        }
        elseif (Confirm-PackageManagerRemoval) {
            $removePackageManager = $true
        } else {
            Write-Host "✅ Scoop will be kept." -ForegroundColor Green
        }
    }
}

# ── 1. Remove dependencies FIRST (the adapters live in files we're about to delete)
if ($removableTools.Count -gt 0) {
    Write-Host ""
    Write-Host "📦 Removing dependencies PowerFlow installed..." -ForegroundColor Yellow

    $adapter = Join-Path $PSScriptRoot "platform/$platformName/adapters/packages.ps1"
    if (Test-Path $adapter) {
        . $adapter
        if (Uninstall-Dependency @($removableTools.name)) {
            Write-Host "✅ Removed: $(($removableTools.name) -join ', ')" -ForegroundColor Green
        } else {
            Write-Host "⚠️  Some could not be removed — remove manually: $(($removableTools.name) -join ', ')" -ForegroundColor Yellow
        }
    } else {
        Write-Host "⚠️  Packages adapter missing — remove manually: $(($removableTools.name) -join ', ')" -ForegroundColor Yellow
    }
}

# The Nerd Font — via the fonts adapter, and only PowerFlow's own copy.
if ($removableFonts.Count -gt 0) {
    $fontAdapter = Join-Path $PSScriptRoot "platform/$platformName/adapters/fonts.ps1"
    if (Test-Path $fontAdapter) {
        . $fontAdapter
        Uninstall-NerdFont | Out-Null
        Write-Host "✅ Removed the Nerd Font PowerFlow installed" -ForegroundColor Green
    } else {
        Write-Host "⚠️  Fonts adapter missing — remove the Nerd Font manually if you want it gone." -ForegroundColor Yellow
    }
}

# ── Optional Scoop removal ───────────────────────────────────────────────────
# Remove Scoop only after all PowerFlow-owned Scoop packages have had their normal
# uninstall hooks, and before deleting the adapter that owns this platform action.
if ($removePackageManager) {
    Write-Host ""
    Write-Host "📦 Handing off to Scoop's own uninstaller..." -ForegroundColor Yellow
    if (Uninstall-PackageManager) {
        Write-Host "✅ Scoop removed at your explicit request." -ForegroundColor Green
    } else {
        Write-Host "✅ Scoop was kept — its final confirmation was cancelled or removal did not complete." -ForegroundColor Green
    }
}

# Recheck every file at removal. Preserve the manifest until restoration succeeds.
$folders=@{}
foreach ($file in $removeFiles) {
    if ($file -ceq $PROFILE -and $manifest.backup) {
        Set-PFInstallEntry $transaction $file $inventory.Files[$file] $manifest.backup $inventory.BackupHash
    } else { Set-PFInstallEntry $transaction $file $inventory.Files[$file] }
    for ($dir=[IO.Path]::GetDirectoryName($file); $dir -and $dir -cne $profileDir; $dir=[IO.Path]::GetDirectoryName($dir)) {
        if ($dir -cne (Join-Path $profileDir 'docs')) { $folders[$dir]=$true }
    }
}
if ($manifest.backup -and $removeFiles -notcontains $PROFILE) {
    Set-PFInstallEntry $transaction $PROFILE '' $manifest.backup $inventory.BackupHash
}
if ($inventory.ReceiptHash) { Set-PFInstallEntry $transaction $inventory.ReceiptPath $inventory.ReceiptHash }
Set-PFInstallEntry $transaction $manifestPath $inventory.Digest
$committed=$true
} finally {
    try { Close-PFInstallTransaction $transaction -Commit:$committed }
    finally { $installLock.Dispose() }
}
foreach ($folder in ($folders.Keys | Sort-Object Length -Descending)) {
    try {
        Assert-PFInstallPath $folder
        if (![IO.Directory]::GetFileSystemEntries($folder).Length) { [IO.Directory]::Delete($folder) }
    } catch { Write-Warning "Kept folder: $folder" }
}
if ($manifest.backup) { Write-Host 'Restored the previous profile.' -ForegroundColor Green }

$navigationDataPath = if (-not [string]::IsNullOrWhiteSpace($env:POWERFLOW_DATA_HOME)) {
    $env:POWERFLOW_DATA_HOME
} else {
    $HOME
}
$userData = @(
    @{ Label = 'bookmarks';   Path = (Join-Path $navigationDataPath '.nav_bookmarks.json') }
    @{ Label = 'nav roots';   Path = (Join-Path $navigationDataPath '.nav_roots.json') }
    @{ Label = 'SSH servers'; Path = (Join-Path $HOME '.powerflow-servers.json') }
)
if ($Purge) {
    Write-Host ""
    Write-Host "🧹 Purging user data..." -ForegroundColor Yellow
    foreach ($d in $userData) {
        Assert-PFInstallPath $d.Path
        if (Test-Path -LiteralPath $d.Path -PathType Leaf) { Remove-Item -LiteralPath $d.Path -Force -ErrorAction Stop; Write-Host "  ✅ $($d.Label)" -ForegroundColor Green }
    }
}
else {
    $kept = @($userData | Where-Object { Test-Path $_.Path } | ForEach-Object Label)
    if ($kept.Count) {
        Write-Host ""
        Write-Host "💾 Kept your $($kept -join ', '). Use -Purge to remove them." -ForegroundColor DarkGray
    }
}



Write-Host ""
Write-Host "✅ PowerFlow uninstalled" -ForegroundColor Green
Write-Host "🔄 Restart your shell to apply" -ForegroundColor Cyan
Write-Host "🙏 Thanks for using PowerFlow!" -ForegroundColor DarkGray
Write-Host ""
