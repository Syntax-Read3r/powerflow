#Requires -Version 7.0

<#
.SYNOPSIS
    PowerFlow installer — shared by Windows and Linux.
.DESCRIPTION
    THE installer. install.sh is only a bootstrap that installs pwsh and then calls
    this file, so there is exactly one installer codebase for both platforms.

    Installs the full component tree next to $PROFILE, installs dependencies via
    the platform's package manager, and writes a manifest recording precisely what
    was placed and which tools PowerFlow itself installed — so uninstall can undo
    exactly that and nothing more.
.PARAMETER Yes
    Assume yes; no prompts (CI-safe).
.PARAMETER YubiKey
    Offer the optional YubiKey Manager CLI in an interactive terminal. No device access.
.PARAMETER NoDeps
    Skip managed tools and the Nerd Font. On Windows, Scoop is still verified or installed
    because it is a PowerFlow prerequisite rather than an optional dependency.
.PARAMETER Prefix
    Directory holding the PowerFlow source to install from. When omitted, the
    source is downloaded from GitHub.
.PARAMETER Platform
    Override platform detection (windows|linux). Defaults to auto-detect.
.EXAMPLE
    irm https://github.com/Syntax-Read3r/powerflow/releases/latest/download/install.ps1 | iex
.EXAMPLE
    ./install.ps1 -Yes -NoDeps
#>

param(
    [switch]$Yes,
    [switch]$Force,
    [switch]$NoDeps,
    [switch]$YubiKey,
    [string]$Prefix,
    [ValidateSet('windows', 'linux', 'auto')][string]$Platform = 'auto'
)

$ErrorActionPreference = "Stop"
$REPO = "Syntax-Read3r/powerflow"

if ($Force) { $Yes = $true }   # -Force kept for backward compatibility

Write-Host ""
Write-Host "🚀 PowerFlow Installation" -ForegroundColor Cyan
Write-Host "=========================" -ForegroundColor Cyan

# ── Platform detection ────────────────────────────────────────────────────────
# $IsWindows does not exist on PowerShell 5.1 (it is $null, which is falsy), so
# check the edition first — 5.1 is always Desktop and always Windows.
if ($Platform -eq 'auto') {
    $Platform =
        if     ($PSVersionTable.PSEdition -eq 'Desktop') { 'windows' }
        elseif ($IsWindows)                              { 'windows' }
        elseif ($IsLinux)                                { 'linux' }
        else                                             { 'unsupported' }
}
if ($Platform -eq 'unsupported') {
    Write-Host "❌ Unsupported platform. PowerFlow supports Windows and Linux." -ForegroundColor Red
    exit 1
}
Write-Host "🖥️  Platform: $Platform" -ForegroundColor White

# ── Destination: the component tree lives beside $PROFILE ─────────────────────
#   Windows : ~/Documents/PowerShell/
#   Linux   : ~/.config/powershell/
$profilePath = $PROFILE
$profileDir  = Split-Path $profilePath -Parent
Write-Host "📁 Install location: $profileDir" -ForegroundColor White

# A PowerFlow install writes this. Its presence means the profile on disk is OURS.
$manifestPath     = Join-Path $profileDir '.powerflow-manifest.json'
$alreadyInstalled = Test-Path $manifestPath

# ── Is there a profile in the way, and may we replace it? ─────────────────────
#
# Three genuinely different situations, which the old code collapsed into one prompt:
#
#   1. PowerFlow is already installed. The profile is OURS. This is an UPGRADE — asking
#      "overwrite it?" is asking whether you'd like to install the thing you just asked to
#      install. It now says what it is doing and gets on with it.
#
#   2. Someone else's profile, and we can actually ask. Prompt, as before.
#
#   3. Someone else's profile, and stdin is a PIPE — i.e. `curl … | bash`. Read-Host reads
#      EOF, returns "", "" -ne 'y', and the install cancels. It could NEVER have succeeded
#      that way, and it did not say why. Now it explains and gives the exact command.
if (Test-Path $profilePath) {
    if ($alreadyInstalled) {
        # The version being INSTALLED is not known yet — it is read from the settings file
        # after the tree is copied. Only report what is actually true here.
        $installedVersion = try { (Get-Content $manifestPath -Raw | ConvertFrom-Json).version } catch { $null }
        if ($installedVersion) {
            Write-Host "🔄 PowerFlow v$installedVersion is already installed — upgrading it." -ForegroundColor Cyan
        } else {
            Write-Host "🔄 PowerFlow is already installed — reinstalling it." -ForegroundColor Cyan
        }
    }
    elseif (-not $Yes) {
        Write-Host "⚠️  A PowerShell profile already exists, and it is not PowerFlow's." -ForegroundColor Yellow
        Write-Host "   It will be backed up, and uninstall restores it." -ForegroundColor DarkGray

        # [Console]::IsInputRedirected is true when stdin is a pipe — there is no one to
        # answer, so do not pretend to ask.
        if ([Console]::IsInputRedirected) {
            Write-Host ""
            Write-Host "❌ Cannot ask for confirmation: this installer is being piped, so it has no terminal to read from." -ForegroundColor Red
            Write-Host "   Re-run it with --yes to accept the backup-and-replace:" -ForegroundColor DarkGray
            Write-Host ""
            Write-Host "   curl -fsSL <install.sh url> | bash -s -- --yes" -ForegroundColor Cyan
            Write-Host ""
            exit 1
        }

        if ((Read-Host "Overwrite it? (y/n)") -ne 'y') {
            Write-Host "❌ Installation cancelled" -ForegroundColor Red
            exit 1
        }
    }
}

if (-not (Test-Path $profileDir)) {
    New-Item -ItemType Directory -Path $profileDir -Force | Out-Null
}

# ── Back up an existing profile so uninstall can restore it ───────────────────
#
# The subtlety: on a RE-install the profile sitting on disk is PowerFlow's own. Backing
# that up would make the backup a copy of PowerFlow — and uninstall, which restores the
# backup, would then put PowerFlow back after deleting components/ and platform/. The
# user would be left with a profile that errors on every shell start.
#
# So: back up only what we did not write. If PowerFlow is already installed, keep
# pointing at the ORIGINAL pre-PowerFlow backup recorded in the existing manifest —
# which may legitimately be $null, meaning the user had no profile to begin with.

$backup = $null
if (Test-Path $profilePath) {
    if ($alreadyInstalled) {
        try {
            $backup = (Get-Content $manifestPath -Raw | ConvertFrom-Json).backup
        } catch {
            $backup = $null
        }
        if ($backup -and (Test-Path $backup)) {
            Write-Host "💾 Reinstall — keeping your original backup: $(Split-Path $backup -Leaf)" -ForegroundColor Yellow
        } else {
            $backup = $null
        }
    }
    else {
        $stamp  = Get-Date -Format 'yyyyMMdd-HHmmss'
        $backup = "$profilePath.powerflow-backup.$stamp"
        Copy-Item $profilePath $backup -Force
        Write-Host "💾 Backed up existing profile -> $(Split-Path $backup -Leaf)" -ForegroundColor Yellow
    }
}

# ── Source: local tree if we have one, else download ──────────────────────────
$tempDir = $null
if ($Prefix -and (Test-Path (Join-Path $Prefix 'components'))) {
    $source = $Prefix
    Write-Host "📦 Installing from: $source" -ForegroundColor White
}
elseif ($PSScriptRoot -and (Test-Path (Join-Path $PSScriptRoot 'components'))) {
    # $PSScriptRoot is EMPTY under `irm … | iex` — there is no script file. Without
    # the guard, Join-Path throws "Cannot bind argument to parameter 'Path' because
    # it is an empty string" and the documented Windows one-liner install dies right
    # after printing the install location. The same bug family as the Linux
    # `curl | bash` prompts: the piped path was never exercised.
    $source = $PSScriptRoot
    Write-Host "📦 Installing from: $source (local checkout)" -ForegroundColor White
}
else {
    Write-Host "⬇️  Downloading PowerFlow..." -ForegroundColor Yellow
    $tempDir = Join-Path ([System.IO.Path]::GetTempPath()) "powerflow-$(Get-Random)"
    New-Item -ItemType Directory -Path $tempDir -Force | Out-Null
    $zip = Join-Path $tempDir 'powerflow.zip'

    Invoke-WebRequest -Uri "https://github.com/$REPO/archive/refs/heads/main.zip" -OutFile $zip
    Expand-Archive -Path $zip -DestinationPath $tempDir -Force
    $source = (Get-ChildItem -Path $tempDir -Directory -Filter 'powerflow-*' | Select-Object -First 1).FullName

    if (-not $source) {
        Write-Host "❌ Unexpected archive layout." -ForegroundColor Red
        exit 1
    }
    Write-Host "✅ Downloaded" -ForegroundColor Green
}

# ── Copy the tree ─────────────────────────────────────────────────────────────
# platform/ and windows-only/ are REQUIRED — without them no adapters load and every
# component call fails.
Write-Host ""
Write-Host "📂 Installing components..." -ForegroundColor Yellow

$installedFiles = New-Object System.Collections.Generic.List[string]

Copy-Item (Join-Path $source 'Microsoft.PowerShell_profile.ps1') $profilePath -Force
$installedFiles.Add($profilePath)

# ------------------------------------------------------------------------------
# Capture the user's settings BEFORE the copy wipes config/
# ------------------------------------------------------------------------------
# config/ is deleted and replaced wholesale below, which is right for code — a stale
# component left behind is worse than a missing one. But config/PowerFlow.settings.ps1 is
# not code: `pwsh-reminders` and the update prompt REWRITE IT IN PLACE to persist what the
# user chose (components/core/version.ps1). So turning update reminders off, then
# upgrading, silently turned them back on, with nothing on screen to say why.
#
# The names are DERIVED from the two files rather than kept in a list here. A hand-kept
# list is a rule that depends on remembering, and this repository has already had one drift
# five names behind reality; a setting added later would simply not be preserved, and
# nobody would find out until they had lost it.
#
# Only values the user actually CHANGED are carried over: if the old file matches the new
# default, there is nothing to preserve, and a new release is free to change that default.
$preserved = @{}
$settingsRelative = Join-Path 'config' 'PowerFlow.settings.ps1'
$existingSettings = Join-Path $profileDir $settingsRelative
if (Test-Path $existingSettings) {
    foreach ($line in (Get-Content $existingSettings)) {
        if ($line -match '^\s*\$script:([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.+?)\s*$') {
            $preserved[$Matches[1]] = $Matches[2]
        }
    }
}

foreach ($dir in @('config', 'components', 'platform', 'windows-only')) {
    $src = Join-Path $source $dir
    if (-not (Test-Path $src)) { continue }

    $dst = Join-Path $profileDir $dir
    if (Test-Path $dst) { Remove-Item $dst -Recurse -Force }
    Copy-Item $src $dst -Recurse -Force

    Get-ChildItem $dst -Recurse -File | ForEach-Object { $installedFiles.Add($_.FullName) }
    Write-Host "   ✅ $dir/" -ForegroundColor Green
}

# ------------------------------------------------------------------------------
# Put the user's settings back
# ------------------------------------------------------------------------------
# POWERFLOW_VERSION and POWERFLOW_REPO belong to the RELEASE, not the user. Carrying an old
# version number forward would make the profile announce a version it is not, and would
# defeat the update check that reads it.
$releaseOwned = @('POWERFLOW_VERSION', 'POWERFLOW_REPO')
$newSettings  = Join-Path $profileDir $settingsRelative
if ($preserved.Count -gt 0 -and (Test-Path $newSettings)) {
    $lines   = @(Get-Content $newSettings)
    $carried = @()
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -notmatch '^(\s*\$script:([A-Za-z_][A-Za-z0-9_]*)\s*=\s*)(.+?)\s*$') { continue }
        $prefix = $Matches[1]
        $name   = $Matches[2]
        $shipped = $Matches[3]

        if ($name -in $releaseOwned) { continue }
        if (-not $preserved.ContainsKey($name)) { continue }   # new setting: keep its default
        if ($preserved[$name] -eq $shipped)     { continue }   # unchanged: nothing to carry

        $lines[$i] = $prefix + $preserved[$name]
        $carried += $name
    }
    if ($carried.Count -gt 0) {
        Set-Content -LiteralPath $newSettings -Value $lines -Encoding UTF8
        Write-Host "   ✅ kept your settings: $($carried -join ', ')" -ForegroundColor Green
    }
}

# Runtime docs. `release setup` READS docs/git-rl/ at runtime to print the setup prompt and
# write the guide into a user's project — so these are not documentation, they are a
# dependency. Without them, release setup has to fall back to fetching from GitHub, which
# fails offline. The rest of docs/ (logs, plans) is deliberately NOT installed.
$docsSrc = Join-Path $source 'docs/git-rl'
if (Test-Path $docsSrc) {
    $docsDst = Join-Path $profileDir 'docs/git-rl'
    if (Test-Path $docsDst) { Remove-Item $docsDst -Recurse -Force }
    New-Item -ItemType Directory -Path $docsDst -Force | Out-Null
    Copy-Item "$docsSrc/*" $docsDst -Recurse -Force

    Get-ChildItem $docsDst -Recurse -File | ForEach-Object { $installedFiles.Add($_.FullName) }
    Write-Host "   ✅ docs/git-rl/  (release setup reads these at runtime)" -ForegroundColor Green
}

# uninstall.ps1 ships alongside so the profile can remove itself later
$uninstallSrc = Join-Path $source 'uninstall.ps1'
if (Test-Path $uninstallSrc) {
    $uninstallDst = Join-Path $profileDir 'uninstall.ps1'
    Copy-Item $uninstallSrc $uninstallDst -Force
    $installedFiles.Add($uninstallDst)
}

# ── Windows prerequisite + managed dependencies ──────────────────────────────
# Scoop is a Windows prerequisite, not a removable PowerFlow-owned tool. Load the
# platform adapter rather than hardcoding its bootstrap implementation here.
$dependencies = @()

# WHO OWNS EACH TOOL, ACROSS RE-INSTALLS.
#
# "Did PowerFlow install this?" cannot be answered by looking at the system, because on a
# SECOND install the tool is present — precisely because the FIRST install put it there.
# Recording `installedByPowerFlow = (-not $preExisting)` therefore flipped every tool to
# `false` on any re-install, and uninstall then dutifully left all of them behind. Running
# the installer twice permanently disabled its own cleanup.
#
# The previous manifest is the only record of who put a tool there, so carry it forward.
# (Same reasoning as the profile backup above: on a re-install, trust what we wrote last
# time over what the system looks like now.)
$priorlyOwned = @{}
$optionalDependencies = @()
if ($alreadyInstalled) {
    try {
        $previousManifest = Get-Content $manifestPath -Raw | ConvertFrom-Json
        $prior = $previousManifest.dependencies
        if ($previousManifest.optionalDependencies) {
            $optionalDependencies = @($previousManifest.optionalDependencies)
        }
        foreach ($d in @($prior)) {
            if ($d.installedByPowerFlow) { $priorlyOwned[$d.name] = $true }
        }
    }
    catch {
        Write-Host "⚠️  Could not read the previous manifest — dependency ownership may be lost." -ForegroundColor Yellow
    }
}

. (Join-Path $profileDir "platform/$Platform/adapters/packages.ps1")

if ($Platform -eq 'windows') {
    Write-Host ""
    Write-Host "📦 Checking Windows prerequisite..." -ForegroundColor Yellow
    if (Test-PackageManager) {
        Write-Host "   ✅ Scoop (already present)" -ForegroundColor DarkGray
    } else {
        Write-Host "   Installing Scoop..." -ForegroundColor DarkGray
        if (-not (Install-PackageManager) -or -not (Test-PackageManager)) {
            Write-Host "   ❌ Scoop is required by PowerFlow and could not be installed." -ForegroundColor Red
            Write-Host "      Retry in a new PowerShell window, or visit https://scoop.sh" -ForegroundColor DarkGray
            exit 1
        }
        Write-Host "   ✅ Scoop installed and active" -ForegroundColor Green
    }
}

if (-not $NoDeps) {
    Write-Host ""
    Write-Host "📦 Installing dependencies..." -ForegroundColor Yellow

    if ($Platform -eq 'linux') {
        . (Join-Path $profileDir "platform/$Platform/adapters/locations.ps1")
    }

    if (-not (Test-PackageManager)) {
        Write-Host "   Setting up package manager..." -ForegroundColor DarkGray
        if (-not (Install-PackageManager)) {
            Write-Host "   ❌ No usable package manager — dependency installation cannot continue." -ForegroundColor Red
            exit 1
        }
    }

    foreach ($tool in @('starship', 'fzf', 'zoxide', 'lsd', 'git')) {
        # Record whether PowerFlow installed it — uninstall must NEVER remove a
        # tool the user already had.
        $preExisting = Test-Dependency $tool
        $weOwnIt     = $priorlyOwned.ContainsKey($tool)   # we installed it on an earlier run

        if ($preExisting) {
            if ($weOwnIt) {
                Write-Host "   ✅ $tool (installed by PowerFlow earlier)" -ForegroundColor DarkGray
            } else {
                Write-Host "   ✅ $tool (already present)" -ForegroundColor DarkGray
            }
        }
        else {
            Write-Host "   Installing $tool..." -ForegroundColor DarkGray
            if (Install-Dependency $tool) {
                Write-Host "   ✅ $tool installed" -ForegroundColor Green
                $weOwnIt = $true
            } else {
                Write-Host "   ⚠️  $tool failed — try: $(Get-DependencyInstallHint $tool)" -ForegroundColor Yellow
            }
        }

        $dependencies += @{
            name    = $tool
            manager = (Get-PackageManagerName)
            # Ours iff we actually installed it — this run ($weOwnIt set on success at the
            # Install-Dependency branch) or a previous run (carried in via $priorlyOwned).
            # NOT `(-not $preExisting) -or $weOwnIt`: when a fresh install FAILS, $preExisting
            # is $false and that disjunct still records ownership of a tool that is not on the
            # system — which uninstall would then try to remove (and for a font, could delete
            # one the user installed themselves). $weOwnIt alone is correct in every branch.
            installedByPowerFlow = $weOwnIt
        }
    }

    # ── Nerd Font ─────────────────────────────────────────────────────────────
    # Starship and lsd draw with Nerd Font glyphs. Without it the prompt shows tofu
    # boxes / CJK fallback and lsd's icons overlap filenames. Cosmetic, so a failure
    # here is a warning, never fatal. Tracked in the manifest ('kind: font') so
    # uninstall removes it via the fonts adapter, and only if PowerFlow installed it.
    . (Join-Path $profileDir "platform/$Platform/adapters/fonts.ps1")

    $fontPre   = Test-NerdFont
    $fontOwned = $priorlyOwned.ContainsKey('nerd-font')

    if ($fontPre) {
        Write-Host "   ✅ $(Get-NerdFontName) (already present)" -ForegroundColor DarkGray
    } else {
        Write-Host "   Installing $(Get-NerdFontName)..." -ForegroundColor DarkGray
        if (Install-NerdFont) {
            Write-Host "   ✅ $(Get-NerdFontName) installed" -ForegroundColor Green
            $fontOwned = $true
        } else {
            Write-Host "   ⚠️  Font not installed automatically — run 'pwsh-font' later." -ForegroundColor Yellow
        }
    }

    $dependencies += @{
        name    = 'nerd-font'
        kind    = 'font'
        manager = (Get-PackageManagerName)
        # $fontOwned alone — set true ONLY on a successful install this run, or carried
        # from a prior owned install. `(-not $fontPre) -or …` would record ownership of a
        # font that merely failed to install, and uninstall could then delete a font the
        # user installed themselves (on Windows, `scoop uninstall FiraCode-NF-Mono`).
        installedByPowerFlow = $fontOwned
    }

    # The one step no installer can do: set the terminal's font. Only nag when we
    # actually just added the font — an existing one is presumably already selected.
    if (-not $fontPre) {
        Write-Host "   🎨 Set your terminal font to '$(Get-NerdFontName)' — run 'pwsh-font' for the exact step." -ForegroundColor Cyan
    }
}
else {
    # -NoDeps means "install nothing" — it must NOT mean "forget who owns what".
    # The manifest below is written either way, and writing it with an empty
    # dependencies list would erase ownership: uninstall would then keep every tool
    # forever. powerflow-update upgrades with -NoDeps, so this path is the NORMAL
    # upgrade path, not an edge case.
    if ($alreadyInstalled) {
        try { $dependencies = @((Get-Content $manifestPath -Raw | ConvertFrom-Json).dependencies) } catch {}
    }
}

# ── Manifest ──────────────────────────────────────────────────────────────────
# The uninstaller reads this. Without it, uninstall is guesswork — which is how
# the old Ubuntu port ended up deleting people's ~/.bashrc outright.
$version = 'unknown'
$settings = Join-Path $profileDir 'config/PowerFlow.settings.ps1'
if (Test-Path $settings) {
    $m = Select-String -Path $settings -Pattern '\$script:POWERFLOW_VERSION\s*=\s*"([^"]+)"'
    if ($m) { $version = $m.Matches[0].Groups[1].Value }
}

$manifest = [ordered]@{
    version      = $version
    platform     = $Platform
    installedAt  = (Get-Date).ToUniversalTime().ToString('o')
    profilePath  = $profilePath
    installRoot  = $profileDir
    backup       = $backup
    files        = @($installedFiles)
    dependencies = @($dependencies)
    optionalDependencies = $optionalDependencies
}

$manifestPath = Join-Path $profileDir '.powerflow-manifest.json'
$manifest | ConvertTo-Json -Depth 5 | Set-Content $manifestPath -Encoding UTF8
Write-Host ""
Write-Host "📝 Manifest written ($($installedFiles.Count) files tracked)" -ForegroundColor DarkGray

if ($YubiKey -and !$NoDeps) {
    # Use a child scope so the installer never changes the live profile's settings.
    & {
        $PowerFlowRoot = $profileDir
        . (Join-Path $profileDir 'components/core/dependencies.ps1')
        . (Join-Path $profileDir "platform/$Platform/adapters/elevation.ps1")
        . (Join-Path $profileDir "platform/$Platform/adapters/yubikey.ps1")
        . (Join-Path $profileDir 'components/yubikey/setup.ps1')
        if (Test-PFYubiTerminal) {
            try { $null = Get-PFYubiTool -OfferInstall }
            catch { Write-Warning 'Optional installation incomplete. Run yubi setup to check.' }
        } else { Write-Host 'Run yubi setup in an interactive terminal to install YubiKey Manager CLI.' }
    }
}

if ($tempDir -and (Test-Path $tempDir)) { Remove-Item $tempDir -Recurse -Force -ErrorAction SilentlyContinue }

# ── Done ──────────────────────────────────────────────────────────────────────
Write-Host ""
Write-Host "🎉 PowerFlow v$version installed!" -ForegroundColor Green
Write-Host "   Platform : $Platform" -ForegroundColor DarkGray
Write-Host "   Profile  : $profilePath" -ForegroundColor DarkGray
if ($backup) { Write-Host "   Backup   : $backup" -ForegroundColor DarkGray }
Write-Host ""
if ($Platform -eq 'linux') {
    # "Restart your shell" is WRONG on Linux and used to send people in circles:
    # PowerFlow is a PowerShell profile, so restarting bash does nothing at all. The
    # caller (install.sh) then offers to wire pwsh into login.
    Write-Host "🐚 PowerFlow is a PowerShell profile — start it with:  pwsh" -ForegroundColor Cyan
    Write-Host "💡 Then type 'pwsh-h' for the full command reference" -ForegroundColor Yellow
    Write-Host "🐧 Note: rm/mv/cp/cat stay as the GNU tools. PowerFlow's versions are 'del' and 'mvf'." -ForegroundColor DarkGray
}
else {
    Write-Host "🔄 Restart your shell to activate PowerFlow" -ForegroundColor Cyan
    Write-Host "💡 Then type 'pwsh-h' for the full command reference" -ForegroundColor Yellow
}

# `bash install.sh --uninstall` only works if install.sh is ON DISK — and the documented
# install is `curl … | bash`, which leaves no file behind. Telling people to run a script
# they do not have sends them straight to "No such file or directory". uninstall.ps1 IS
# installed, so point at that.
Write-Host ""
Write-Host "🗑️  To uninstall:  " -NoNewline -ForegroundColor DarkGray
Write-Host "pwsh -NoProfile -File `"$profileDir/uninstall.ps1`"" -ForegroundColor DarkGray
Write-Host "   or from inside PowerFlow:  " -NoNewline -ForegroundColor DarkGray
Write-Host "powerflow-uninstall" -ForegroundColor DarkGray
Write-Host ""
