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
.PARAMETER ExpectedVersion
    The updater's selected release. Reject a different staged version before replacing files.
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
    [ValidateSet('windows', 'linux', 'auto')][string]$Platform = 'auto',
    [string]$ExpectedVersion,
    [switch]$ReleaseFunctionsOnly,
    [string]$StageRoot
)

# This bootstrap is also the updater's verifier. The installed profile loads only
# these definitions when resolving an update, never an installer from a moving branch.
function Get-PFReleaseSelection {
    param([string]$Version)
    if ($Version -cnotmatch '\A(?:0|[1-9]\d{0,8})\.(?:0|[1-9]\d{0,8})\.(?:0|[1-9]\d{0,8})\z') { throw 'Invalid release version.' }
    $repoName='Syntax-Read3r/powerflow'
    $metadata=Invoke-RestMethod -Uri "https://api.github.com/repos/$repoName/releases/tags/v$Version" -MaximumRedirection 0 -TimeoutSec 15 -ErrorAction Stop
    $fileName="powerflow-v$Version.zip"
    $url="https://github.com/$repoName/releases/download/v$Version/$fileName"
    $assets=@($metadata.assets | Where-Object name -EQ $fileName)
    if ($metadata.tag_name -isnot [string] -or $metadata.assets -isnot [array] -or $metadata.tag_name -cne "v$Version" -or $metadata.draft -isnot [bool] -or $metadata.draft -or
        $metadata.prerelease -isnot [bool] -or $metadata.prerelease -or "$($metadata.id)" -cnotmatch '^[1-9]\d*$' -or
        !$metadata.published_at -or $assets.Count -ne 1) { throw 'A unique published release could not be verified.' }
    $asset=$assets[0]
    if ($asset.name -isnot [string] -or $asset.browser_download_url -isnot [string] -or $asset.name -cne $fileName -or $asset.state -cne 'uploaded' -or $asset.browser_download_url -cne $url -or
        "$($asset.id)" -cnotmatch '^[1-9]\d*$' -or "$($asset.size)" -cnotmatch '^[1-9]\d{0,8}$' -or
        $asset.size -gt 128MB -or $asset.digest -isnot [string] -or $asset.digest -cnotmatch '\Asha256:[a-fA-F0-9]{64}\z') {
        throw 'The release asset or trusted SHA-256 digest is missing or invalid. No installation attempted.'
    }
    [pscustomobject]@{Version=$Version;ReleaseId=$metadata.id;AssetId=$asset.id;Url=$url;Size=[long]$asset.size;Hash=$asset.digest.Substring(7)}
}

function Save-PFReleaseArchive {
    param($Selection,[string]$Path)
    $handler=[Net.Http.HttpClientHandler]::new()
    $handler.AllowAutoRedirect=$false
    $client=[Net.Http.HttpClient]::new($handler)
    $client.DefaultRequestHeaders.UserAgent.ParseAdd('PowerFlow-installer')
    $client.MaxResponseContentBufferSize=$Selection.Size
    $uri=[uri]$Selection.Url
    try {
        for ($n=0;$n -lt 4;$n++) {
            if ($uri.Scheme -cne 'https' -or !$uri.IsDefaultPort -or $uri.UserInfo -or
                $uri.Host -notin 'github.com','release-assets.githubusercontent.com','objects.githubusercontent.com') { throw 'Unexpected download destination.' }
            $response=$client.GetAsync($uri).GetAwaiter().GetResult()
            try {
                if ([int]$response.StatusCode -in 301,302,303,307,308) {
                    $uri=[uri]::new($uri,$response.Headers.Location)
                    continue
                }
                if ([int]$response.StatusCode -ne 200) { throw 'Release download failed.' }
                $bytes=$response.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
                if ($bytes.Length -ne $Selection.Size) { throw 'Incomplete download.' }
                [IO.File]::WriteAllBytes($Path,$bytes)
                return
            } finally { $response.Dispose() }
        }
        throw 'Too many release redirects.'
    } catch { throw 'Could not securely download the selected PowerFlow archive.' }
    finally { $client.Dispose() }
}

function Expand-PFVerifiedRelease {
    param($Selection,[string]$Archive,[string]$Destination)
    $ErrorActionPreference='Stop'
    if ($Selection.Hash -notmatch '\A[0-9a-f]{64}\z' -or
        (Get-Item -LiteralPath $Archive).Length -ne $Selection.Size -or
        (Get-FileHash -LiteralPath $Archive -Algorithm SHA256).Hash -ine $Selection.Hash) { throw 'Release archive size or SHA-256 mismatch.' }
    if (Test-Path -LiteralPath $Destination) { throw 'Release staging folder already exists.' }
    $zip=[IO.Compression.ZipFile]::OpenRead($Archive)
    try {
        $seen=@{}
        $length=0L
        if ($zip.Entries.Count -gt 10000) { throw 'Release contains too many entries.' }
        foreach ($entry in $zip.Entries) {
            $name=$entry.FullName.Replace('\','/')
            $key=$name.TrimEnd('/')
            $kind=($entry.ExternalAttributes -shr 16) -band 0xF000
            if (!$key -or $key -match '(^/|//|(^|/)\.{1,2}(/|$)|[. ](/|$)|[:*?"<>|\x00-\x1f]|(^|/)(con|prn|aux|nul|com[1-9]|lpt[1-9])(\.|/|$))' -or
                $seen.ContainsKey($key) -or $kind -notin 0,0x4000,0x8000 -or ($entry.ExternalAttributes -band 0x400)) {
                throw 'Unsafe or duplicate archive entry.'
            }
            $length+=$entry.Length
            if ($entry.Length -gt 64MB -or $length -gt 256MB) { throw 'Release expansion limit exceeded.' }
            $seen[$key]=$true
        }
        foreach ($required in 'install.ps1','uninstall.ps1','Microsoft.PowerShell_profile.ps1','config/PowerFlow.settings.ps1',
            'platform/common/legacy-installation.json','docs/git-rl/README.md','components/files/replacement.ps1',
            'platform/linux/adapters/file-replacement.ps1','platform/windows/adapters/file-replacement.ps1',
            'platform/common/installation-inventory.ps1','platform/common/powerflow-update.ps1','components/core/releases.json') {
            if (!$seen.ContainsKey($required)) { throw "Incomplete release. Missing $required" }
        }
        if ([version]$Selection.Version -ge [version]'5.9.4') {
            foreach ($family in 'container','proxmox-management','ssh-session','reachability') {
                foreach ($dir in 'common','linux/adapters','windows/adapters') {
                    if (!$seen.ContainsKey("platform/$dir/$family.ps1")) { throw "Incomplete release. Missing $dir/$family.ps1" }
                }
            }
        }
        if ([version]$Selection.Version -ge [version]'5.9.5') {
            foreach ($file in 'components/shared/terminal.ps1','components/proxmox/resource-readings.ps1') {
                if (!$seen.ContainsKey($file)) { throw "Incomplete release. Missing $file" }
            }
        }
        [IO.Compression.ZipFileExtensions]::ExtractToDirectory($zip,$Destination)
    } finally { $zip.Dispose() }
    $settings=Get-Content -LiteralPath (Join-Path $Destination 'config/PowerFlow.settings.ps1')
    $versions=@($settings | Where-Object { $_ -match '^\s*\$script:POWERFLOW_VERSION\s*=' })
    $catalogue=Get-Content -Raw -LiteralPath (Join-Path $Destination 'components/core/releases.json') | ConvertFrom-Json
    $release=@($catalogue.releases | Where-Object version -CEQ $Selection.Version)
    if ($versions.Count -ne 1 -or $versions[0].Trim() -cne ('$script:POWERFLOW_VERSION = "'+$Selection.Version+'"') -or
        $catalogue.schema -ne 1 -or $catalogue.releases -isnot [array] -or $catalogue.retired -isnot [array] -or
        $release.Count -ne 1 -or $release[0].title -isnot [string] -or !$release[0].title -or
        $release[0].previous -notmatch '^\d+\.\d+\.\d+$' -or [version]$release[0].previous -ge [version]$Selection.Version -or
        $release[0].features -isnot [array] -or (!$release[0].features.Count -ne [bool]$release[0].fixesOnly)) {
        throw 'Release version or offline catalogue mismatch.'
    }
}

function Invoke-PFReleaseInstall {
    param($Selection,[string]$Target,[switch]$AssumeYes,[switch]$SkipDeps,[switch]$OfferKey,[string]$StageRoot)
    $ErrorActionPreference='Stop'
    if (!$StageRoot) { $StageRoot=[IO.Path]::GetTempPath() }
    $tmp=Join-Path $StageRoot ('powerflow-update-'+[guid]::NewGuid().ToString('N'))
    [void](New-Item -ItemType Directory -Path $tmp -ErrorAction Stop)
    try {
        if ($IsLinux) {
            & (Get-Command chmod -CommandType Application -ErrorAction Stop)[0].Source 700 -- $tmp
            if ($LASTEXITCODE -ne 0) { throw 'Cannot make the release staging directory private.' }
        }
        $archive=Join-Path $tmp 'release.zip'
        $tree=Join-Path $tmp 'verified'
        Save-PFReleaseArchive $Selection $archive
        Expand-PFVerifiedRelease $Selection $archive $tree
        $installer=Join-Path $tree 'install.ps1'
        $engine=(Get-Command pwsh -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
        $arguments=@('-NoProfile')
        if ($Target) { $arguments+='-NonInteractive' }
        $arguments+=@('-File',$installer,'-Prefix',$tree)
        if ($Target) { $arguments+=@('-ExpectedVersion',$Target) }
        if ($AssumeYes) { $arguments+='-Yes' }
        if ($SkipDeps) { $arguments+='-NoDeps' }
        if ($OfferKey) { $arguments+='-YubiKey' }
        & $engine @arguments | ForEach-Object { Write-Host $_ }
        return $LASTEXITCODE
    } finally {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
}

if ($ReleaseFunctionsOnly) { return }

$ErrorActionPreference = "Stop"
$REPO = "Syntax-Read3r/powerflow"

if ($Force) { $Yes = $true }   # -Force kept for backward compatibility

if (!$Prefix -and (!$PSScriptRoot -or !(Test-Path -LiteralPath (Join-Path $PSScriptRoot 'components')))) {
    # A standalone bootstrap is pinned to the release that shipped it.
    $bootstrapVersion='5.9.91'
    if ($ExpectedVersion -and $ExpectedVersion -cne $bootstrapVersion) { throw 'The selected release does not match this bootstrap.' }
    $selected=Get-PFReleaseSelection $bootstrapVersion
    $code=Invoke-PFReleaseInstall $selected $ExpectedVersion -AssumeYes:$Yes -SkipDeps:$NoDeps -OfferKey:$YubiKey -StageRoot $StageRoot
    if ($code -ne 0) { throw "Verified installer failed (exit $code)." }
    return
}
if ($Prefix -and !(Test-Path -LiteralPath (Join-Path $Prefix 'components') -PathType Container)) { throw 'Invalid explicit installation source.' }
if (!$ExpectedVersion) {
    Write-Host ""
    Write-Host "🚀 PowerFlow Installation" -ForegroundColor Cyan
    Write-Host "=========================" -ForegroundColor Cyan
}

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
if (!$ExpectedVersion) { Write-Host "🖥️  Platform: $Platform" -ForegroundColor White }

# ── Destination: the component tree lives beside $PROFILE ─────────────────────
#   Windows : ~/Documents/PowerShell/
#   Linux   : ~/.config/powershell/
$profilePath = $PROFILE
$profileDir  = Split-Path $profilePath -Parent
if (!$ExpectedVersion) { Write-Host "📁 Install location: $profileDir" -ForegroundColor White }

# A PowerFlow install writes this. Its presence means the profile on disk is OURS.
$manifestPath     = Join-Path $profileDir '.powerflow-manifest.json'
$alreadyInstalled = Test-Path -LiteralPath $manifestPath
$previousManifest = $null
if ($alreadyInstalled) {
    try {
        $previousManifest=Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json -ErrorAction Stop
        if (!$previousManifest -or $previousManifest -is [array] -or $previousManifest.installRoot -ne $profileDir -or
            $previousManifest.profilePath -ne $profilePath) { throw 'Invalid manifest' }
    } catch { throw 'Cannot read the installation manifest. Restore it before replacing the profile to protect backups and tool ownership.' }
}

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
    if (!$alreadyInstalled -and !$Yes) {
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
            throw "Installation requires explicit consent."
        }

        if ((Read-Host "Overwrite it? (y/n)") -ne 'y') {
            Write-Host "❌ Installation cancelled" -ForegroundColor Red
            throw "Installation cancelled."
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

$tempDir = $null
if ($Prefix -and (Test-Path (Join-Path $Prefix 'components'))) {
    $source = $Prefix
    if (!$ExpectedVersion) { Write-Host "📦 Installing from: $source" -ForegroundColor White }
}
elseif ($PSScriptRoot -and (Test-Path (Join-Path $PSScriptRoot 'components'))) {
    # $PSScriptRoot is EMPTY under `irm … | iex` — there is no script file. Without
    # the guard, Join-Path throws "Cannot bind argument to parameter 'Path' because
    # it is an empty string" and the documented Windows one-liner install dies right
    # after printing the install location. The same bug family as the Linux
    # `curl | bash` prompts: the piped path was never exercised.
    $source = $PSScriptRoot
    if (!$ExpectedVersion) { Write-Host "📦 Installing from: $source (local checkout)" -ForegroundColor White }
}
else { throw 'No verified installation source.' }

# Read the staged source, even under an installer scriptblock with no script root.
# The installed adapters can be absent or from the release we are replacing.
if ((Get-Item -LiteralPath $source).FullName -eq (Get-Item -LiteralPath $profileDir).FullName) {
    throw 'Choose a separate source directory so the installer cannot replace its own source.'
}
$source=(Get-Item -LiteralPath $source -ErrorAction Stop).FullName
. (Join-Path $source 'platform/common/installation-inventory.ps1')
. (Join-Path $source "platform/$Platform/adapters/locations.ps1")
. (Join-Path $source 'platform/common/powerflow-update.ps1')
$storage=Get-PFUpgradeStorage $profileDir
$installLock=Enter-PFUpgradeLock $storage
if (!$installLock) { throw 'Another PowerFlow installation or startup is finishing. Retry shortly.' }
try {
$transaction=$null
$committed=$false
$stagedVersion=Get-PFSettingsVersion $source
if (!$stagedVersion -or $stagedVersion -match '[\p{C}\p{Zl}\p{Zp}]' -or !(Test-PFUpdateFiles $source)) {
    throw 'Incomplete PowerFlow source. No profile files were replaced.'
}
if ($ExpectedVersion -and (!(Test-PFReleaseVersion $ExpectedVersion) -or $ExpectedVersion -cne $stagedVersion)) {
    throw "Expected v$ExpectedVersion. The downloaded files report v$stagedVersion. No profile files were replaced."
}
$priorInstall=Get-PFInstalledManifest $profileDir
if ($alreadyInstalled -ne (Test-Path -LiteralPath $manifestPath) -or
    ($alreadyInstalled -and $previousManifest.installedAt -ne (Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json).installedAt)) {
    throw 'The installation changed during preparation. Retry with the current profile.'
}
if ($ExpectedVersion -and $alreadyInstalled -and !$priorInstall) {
    throw 'The existing profile and its manifest disagree. Run pwsh-recovery before retrying.'
}
if ($priorInstall -and (Test-PFReleaseVersion $priorInstall.version) -and [version]$priorInstall.version -gt [version]$stagedVersion) {
    throw 'A newer PowerFlow version is already installed. Refusing to downgrade.'
}
if ($ExpectedVersion -and $priorInstall -and (Test-PFReleaseVersion $priorInstall.version) -and
    [version]$priorInstall.version -ge [version]$ExpectedVersion) {
    throw 'PowerFlow has already been updated. Open a new shell.'
}
if (!$ExpectedVersion) {
    $transition=if (Test-PFReleaseVersion $priorInstall.version) { "v$($priorInstall.version) → v$stagedVersion" } else { "v$stagedVersion" }
    try {
        $catalogue=Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $source 'components/core/releases.json') | ConvertFrom-Json
        $heading=($catalogue.releases | Where-Object version -CEQ $stagedVersion | Select-Object -First 1).title
        if ($heading -is [string] -and $heading -cmatch '\A[^\p{C}\p{Zl}\p{Zp}]{1,100}\z') { $transition+="  ·  $heading" }
    } catch { } # The title is optional.
    Write-Host "PowerFlow $transition" -ForegroundColor Cyan
}

# ── Copy the tree ─────────────────────────────────────────────────────────────
# platform/ and windows-only/ are REQUIRED — without them no adapters load and every
# component call fails.
if (!$ExpectedVersion) {
    Write-Host ""
    Write-Host "📂 Installing components..." -ForegroundColor Yellow
}

$inventory=Get-PFInstallationInventory $profileDir $Platform -ForInstall
if ($alreadyInstalled -and (!$priorInstall -or $inventory.Record.installId -cne $previousManifest.installId)) {
    throw 'Installation identity or settings disagree with the manifest. Restore the matching files before retrying.'
}
# Carry ownership only from the record verified under the installation lock.
$previousManifest=$inventory.Record
$manifestHash=$inventory.Digest
$backup=$inventory.Record.backup
$transaction=$null
$committed=$false
$installedFiles = New-Object System.Collections.Generic.List[string]
$hashes=[ordered]@{}
$inputs=[ordered]@{}
foreach ($relative in 'Microsoft.PowerShell_profile.ps1','install.ps1','uninstall.ps1') {
    $inputs[$relative]=Join-Path $source $relative
}
foreach ($dir in 'config','components','platform','windows-only','docs/git-rl') {
    $src=Join-Path $source $dir
    if (!(Test-Path -LiteralPath $src -PathType Container)) { throw "Missing distribution folder: $dir" }
    foreach ($f in Get-ChildItem -LiteralPath $src -File -Recurse -Force) {
        $key=$dir+'/'+$f.FullName.Substring($src.Length+1).Replace([IO.Path]::DirectorySeparatorChar,'/')
        if ($inputs.Contains($key)) { throw "Ambiguous file: $key" }
        $inputs[$key]=$f.FullName
    }
}
$previousHashes=@{}
foreach ($relative in $inputs.Keys) {
    $dest=Join-Path $profileDir $relative
    $null=Get-PFOwnedRelativePath $profileDir $dest
    Assert-PFInstallPath $inputs[$relative]
    $hashes[$relative]=Get-PFInstallHash $inputs[$relative]
    $installedFiles.Add($dest)
    if ($inventory.Files.ContainsKey($dest)) {
        if ($inventory.Changed -contains $dest -and $relative -ne 'config/PowerFlow.settings.ps1') {
            throw "An installed file was edited. Preserve your edits and restore the original before upgrading: $relative"
        }
        $previousHashes[$dest]=$inventory.Files[$dest]
    } elseif (Test-Path -LiteralPath $dest) {
        if ($dest -cne $profilePath -or $alreadyInstalled) { throw "Unowned file preserved: $dest" }
        $previousHashes[$dest]=Get-PFInstallHash $dest
        $stamp=Get-Date -Format 'yyyyMMdd-HHmmss'
        $backup="$profilePath.powerflow-backup.$stamp-$([guid]::NewGuid().ToString('N'))"
        [IO.File]::Copy($profilePath,$backup,$false)
        if ((Get-PFInstallHash $backup) -cne $previousHashes[$dest]) { throw 'Profile backup verification failed.' }
    }
}
$transaction=Start-PFInstallTransaction $profileDir
$settingsKey='config/PowerFlow.settings.ps1'
$stagedSettings=Join-Path $transaction.Dir 'settings'
[IO.File]::Copy($inputs[$settingsKey],$stagedSettings,$false)

# Carry forward the user's preferences into the staged settings, never into the release source.
$preserved = @{}
$settingsRelative = Join-Path 'config' 'PowerFlow.settings.ps1'
$existingSettings = Join-Path $profileDir $settingsRelative
if ((Test-Path -LiteralPath $existingSettings) -and (!$inventory -or $inventory.Changed -contains $existingSettings)) {
    foreach ($line in (Get-Content -LiteralPath $existingSettings)) {
        if ($line -match '^\s*\$script:([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.+?)\s*$') {
            $preserved[$Matches[1]] = $Matches[2]
        }
    }
}

$releaseOwned = @('POWERFLOW_VERSION', 'POWERFLOW_REPO')
$newSettings  = if ($transaction) { Join-Path $transaction.Dir 'settings' } else { Join-Path $profileDir $settingsRelative }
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
        if (!$ExpectedVersion) { Write-Host "   ✅ kept your settings: $($carried -join ', ')" -ForegroundColor Green }
    }
}
if ($inventory.Changed -contains $existingSettings) {
    # Keep comments, custom settings and private paths even if the shipped template changed.
    $custom=[IO.File]::ReadAllText($existingSettings)
    foreach ($key in $releaseOwned) {
        $pattern='(?m)^[ \t]*\$script:'+$key+'[ \t]*=[^\r\n]*'
        $replacement=[regex]::Match([IO.File]::ReadAllText($newSettings),$pattern)
        if (!$replacement.Success -or [regex]::Matches($custom,$pattern).Count -ne 1) { throw 'Review the release-owned settings before upgrading.' }
        $custom=[regex]::Replace($custom,$pattern,{param($match) $replacement.Value})
    }
    [IO.File]::WriteAllText($newSettings,$custom)
}
$inputs[$settingsKey]=$newSettings
$hashes[$settingsKey]=Get-PFInstallHash $newSettings
foreach ($relative in $inputs.Keys) {
    $dest=Join-Path $profileDir $relative
    if ($previousHashes[$dest] -ceq $hashes[$relative]) { continue }
    Set-PFInstallEntry $transaction $dest $previousHashes[$dest] $inputs[$relative] $hashes[$relative]
}
foreach ($old in $inventory.Files.Keys) {
    if (!$installedFiles.Contains($old) -and $inventory.Files[$old] -and $inventory.Changed -notcontains $old) {
        Set-PFInstallEntry $transaction $old $inventory.Files[$old]
    }
}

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
    if (!$ExpectedVersion) {
        Write-Host ""
        Write-Host "📦 Checking Windows prerequisite..." -ForegroundColor Yellow
    }
    if (Test-PackageManager) {
        if (!$ExpectedVersion) { Write-Host "   ✅ Scoop (already present)" -ForegroundColor DarkGray }
    } else {
        Write-Host "   Installing Scoop..." -ForegroundColor DarkGray
        if (-not (Install-PackageManager) -or -not (Test-PackageManager)) {
            Write-Host "   ❌ Scoop is required by PowerFlow and could not be installed." -ForegroundColor Red
            Write-Host "      Retry in a new PowerShell window, or visit https://scoop.sh" -ForegroundColor DarkGray
            throw "Installer prerequisite failed."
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
            throw "Installer prerequisite failed."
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
        $dependencies = @($previousManifest.dependencies)
    }
}

# ── Manifest ──────────────────────────────────────────────────────────────────
# The uninstaller reads this. Without it, uninstall is guesswork — which is how
# the old Ubuntu port ended up deleting people's ~/.bashrc outright.
$version=Get-PFSettingsVersion $profileDir
if ($version -cne $stagedVersion -or !(Test-PFUpdateFiles $profileDir)) {
    throw 'Installed files do not match the staged PowerFlow version. Check the profile before retrying.'
}

foreach ($key in $hashes.Keys) {
    if ((Get-PFInstallHash (Join-Path $profileDir $key)) -cne $hashes[$key]) { throw "Installed file mismatch: $key" }
}
$manifest = [ordered]@{
    inventorySchema = 1
    customSettings = ($inventory.Changed -contains $existingSettings)
    hashes       = $hashes
    backupHash   = if ($backup) { Get-PFInstallHash $backup }
    version      = $version
    installId    = [guid]::NewGuid().ToString('N')
    platform     = $Platform
    installedAt  = (Get-Date).ToUniversalTime().ToString('o')
    profilePath  = $profilePath
    installRoot  = $profileDir
    backup       = $backup
    files        = @($installedFiles)
    dependencies = @($dependencies)
    optionalDependencies = $optionalDependencies
}

Set-PFUpgradeRange $priorInstall $manifest $storage
$recordFile=Join-Path $transaction.Dir 'manifest'
Write-PFUpgradeFile $recordFile ($manifest | ConvertTo-Json -Depth 8)
$receiptFile=Join-Path $transaction.Dir 'ownership'
[IO.File]::WriteAllText($receiptFile,(Get-PFOwnershipDigest (Get-Content -Raw -LiteralPath $recordFile | ConvertFrom-Json)))
Set-PFInstallEntry $transaction $inventory.ReceiptPath $inventory.ReceiptHash $receiptFile (Get-PFInstallHash $receiptFile)
Set-PFInstallEntry $transaction $manifestPath $manifestHash $recordFile (Get-PFInstallHash $recordFile)
if ((Get-PFInstalledManifest $profileDir).installId -cne $manifest.installId) {
    throw 'The PowerFlow installation record could not be verified.'
}
$committed=$true
} finally {
    try { Close-PFInstallTransaction $transaction -Commit:$committed }
    finally { $installLock.Dispose() }
    if ($tempDir -and (Test-Path -LiteralPath $tempDir)) {
        Remove-Item -LiteralPath $tempDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}
if ($ExpectedVersion) { return } # The parent verifies success and reports the result.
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
