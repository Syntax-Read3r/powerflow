# ==============================================================================
# PowerFlow — Version Management
# ==============================================================================
# Domain   : Core
# File     : components/core/version.ps1
# Purpose  : Handles PowerFlow update checking, version display, and self-update
# Functions: Check-PowerFlowUpdates, powerflow-update, Get-PowerFlowVersion, powerflow-version
# Depends  : config/PowerFlow.settings.ps1
# ==============================================================================


# ── update-check plumbing ─────────────────────────────────────────────────────

<#
.SYNOPSIS
    The newest published PowerFlow version, WITHOUT spending API quota.
.DESCRIPTION
    github.com/<repo>/releases/latest 302-redirects to .../tag/vX.Y.Z. Reading that
    Location header is the website, not the API — no meaningful rate limit. The API is
    only the fallback, and an anonymous-API 403 is precisely what silently killed the
    v3.3.2 release, so avoiding it by default is not a micro-optimisation.
#>
function Get-LatestPowerFlowVersion {
    try {
        $resp = Invoke-WebRequest -Uri "https://github.com/$script:POWERFLOW_REPO/releases/latest" `
                    -MaximumRedirection 0 -SkipHttpErrorCheck -TimeoutSec 3 -ErrorAction Stop
        $loc = @($resp.Headers.Location)[0]
        if ($loc -match '/tag/v?([\d][\d.]*)$') {
            return [pscustomobject]@{ Version = [Version]$matches[1]; Url = "$loc" }
        }
    } catch {}

    # Fallback: the API (rate-limited when anonymous — hence the cooldown handling
    # in the caller).
    $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$script:POWERFLOW_REPO/releases/latest" `
               -TimeoutSec 3 -ErrorAction Stop
    return [pscustomobject]@{ Version = [Version]($rel.tag_name -replace '^v'); Url = $rel.html_url }
}

# The snooze marker holds an ISO date; checks are suppressed until it passes.
# (The old file held today's date and compared equality — "defer" could only ever
# mean "until midnight".)
function Test-UpdateSnoozed {
    $f = Join-Path (Get-TempPath) '.powerflow_update_check'
    if (-not (Test-Path $f)) { return $false }
    try {
        $until = [DateTime](Get-Content $f -ErrorAction Stop | Select-Object -First 1)
        return ((Get-Date) -lt $until)
    } catch { return $false }   # unreadable/legacy marker -> just check again
}

function Set-UpdateSnooze {
    param([int]$Days = 1)
    (Get-Date).Date.AddDays($Days).ToString('yyyy-MM-dd') |
        Set-Content (Join-Path (Get-TempPath) '.powerflow_update_check')
}

function Check-PowerFlowUpdates {
    if (!$script:CHECK_PROFILE_UPDATES -or !(Test-PFUpdateInteractive) -or (Test-UpdateSnoozed)) { return }
    $cooldown=Join-Path (Get-TempPath) '.powerflow_rate_limit'
    if (Test-Path -LiteralPath $cooldown) {
        try {
            $until=(Get-Content -Raw -LiteralPath $cooldown -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop).cooldownUntil
            if ((Get-Date) -lt [DateTime]$until) { return }
        } catch { }
        Remove-Item -LiteralPath $cooldown -ErrorAction SilentlyContinue
    }
    Invoke-PFUpdateFlow -Mode Startup
}

function Read-PFUpdateChoice {
    param([switch]$Startup)
    while ($true) {
        if ($Startup) { $choice=Read-Host 'Choose 1–4 [2]' }
        else { $choice=Read-Host 'Install now? [y/N]' }
        if ($null -eq $choice) { return 'cancel' }
        $answer=$choice.Trim()
        if ($answer -in 'y','yes') { return 'install' }
        if ($Startup) {
            switch ($answer) {
                '1' { return 'install' }
                ''  { return 'tomorrow' }
                '2' { return 'tomorrow' }
                '3' { return 'week' }
                '4' { return 'off' }
            }
            Write-Host 'Please choose 1–4, y or yes. Enter means tomorrow.' -ForegroundColor Yellow
        } else {
            if ($answer -in '','n','no') { return 'cancel' }
            Write-Host 'Please enter y, yes, n or no. Enter cancels.' -ForegroundColor Yellow
        }
    }
}

function Invoke-PFUpdateFlow {
    param([ValidateSet('Manual','Startup','Check')][string]$Mode='Manual',[switch]$Yes)
    $startup=$Mode -eq 'Startup'
    if ($startup -and !(Test-PFUpdateInteractive)) { return }
    $loaded=$script:POWERFLOW_VERSION
    if (!(Test-PFReleaseVersion $loaded)) {
        if (!$startup) { Write-PFWarning 'This build has no stable release version. Check the release notes before updating.' }
        return
    }
    try {
        $latest=Get-LatestPowerFlowVersion
        $target="$($latest.Version)"
        if (!(Test-PFReleaseVersion $target)) { throw 'Missing release version' }
    } catch {
        $limited=$_.Exception.Message -match '403|rate.?limit' -or $_.Exception.Response.StatusCode -eq 403
        if ($startup) {
            if ($limited) {
                try {
                    @{cooldownUntil=(Get-Date).AddDays(3).ToString('o')} | ConvertTo-Json |
                        Set-Content -LiteralPath (Join-Path (Get-TempPath) '.powerflow_rate_limit') -ErrorAction Stop
                    Write-Host 'PowerFlow update checks paused for three days due to a GitHub rate limit.' -ForegroundColor DarkGray
                } catch { }
            }
        } else {
            $reason=if ($limited) { 'GitHub rate limit reached.' } else { 'The latest PowerFlow release could not be verified.' }
            Write-PFFailure $reason -Hint "Retry later or visit https://github.com/$script:POWERFLOW_REPO/releases"
        }
        return
    }

    $before=Get-PFInstalledManifest
    $current=if ($before) { $before.version } else { $loaded }
    if ($current -cne $loaded) {
        if (!$startup) { Write-PFWarning "Loaded v$loaded. Installed v$current. Latest v$target. Open a new shell before updating." }
        return
    }
    if ([version]$target -le [version]$current) {
        if ($startup) { Set-UpdateSnooze -Days 1 }
        elseif ($target -ceq $current) { Write-Host "✓ PowerFlow v$current is up to date." -ForegroundColor Green }
        else { Write-Host "PowerFlow v$current is a development version ahead of v$target." -ForegroundColor Cyan }
        return
    }
    if ($Mode -ne 'Check') {
        try { $selection=Get-PFVerifiedRelease $target }
        catch {
            if (!$startup) { Write-PFFailure 'Cannot verify the selected release.' -Hint 'Retry when GitHub release metadata and checksums are available.' }
            return
        }
    }
    $title=(Get-PFReleaseCatalogue | Where-Object version -CEQ $target | Select-Object -First 1).title
    $suffix=if ($title) { "  ·  $title" }
    Write-PFNoticeLine "PowerFlow v$current → v$target$suffix" -Color Cyan
    Write-PFNoticeLine "  https://github.com/$script:POWERFLOW_REPO/releases/tag/v$target" -Color DarkGray
    if ($Mode -eq 'Check') { return }
    if (!$Yes) {
        if (!(Test-PFUpdateInteractive)) {
            Write-PFWarning 'Confirmation requires an interactive terminal. Use powerflow-update --yes only to approve installation.'
            return
        }
        if ($startup) {
            Write-Host '  1  Install now (y or yes)'
            Write-Host '  2  Remind me tomorrow (default)'
            Write-Host '  3  Snooze for a week'
            Write-Host '  4  Turn off update reminders'
        }
        switch (Read-PFUpdateChoice -Startup:$startup) {
            'install'  { break }
            'tomorrow' { Set-UpdateSnooze -Days 1; Write-Host 'Reminder set for tomorrow.'; return }
            'week'     { Set-UpdateSnooze -Days 7; Write-Host 'Reminder set for next week.'; return }
            'off'      { Set-PFReminderPreference $false; return }
            default    { Write-PFCancelled; return }
        }
    }

    Write-Host 'Installing PowerFlow…' -ForegroundColor Cyan
    $hint='Review the installer output and run pwsh-recovery if needed.'
    try {
        $code=Invoke-PFUpdateInstaller -ExpectedVersion $target -Selection $selection
        if ($null -eq $code -or $code -ne 0) {
            Write-PFFailure "The installer reported failure (exit $code)." -Hint $hint
            return
        }
        $after=Get-PFInstalledManifest
        if (!$after -or $after.installId -cnotmatch '\A[0-9a-f]{32}\z' -or $after.installId -eq $before.installId -or
            !(Test-PFUpdateFiles $script:PowerFlowRoot)) {
            Write-PFFailure 'The installer exited but a completed installation could not be verified.' -Hint $hint
            return
        }
        if ($after.version -cne $target) {
            Write-PFFailure "Expected v$target. The installed files report v$($after.version)." -Hint $hint
            return
        }
        if (!$title) {
            $installedTitle=(Get-PFReleaseCatalogue | Where-Object version -CEQ $target | Select-Object -First 1).title
            if ($installedTitle) { Write-PFNoticeLine "  $installedTitle" -Color DarkGray }
        }
        Write-PFNoticeLine "✓ PowerFlow v$target installed. Open a new PowerShell session to use it." -Color Green
    } catch { Write-PFFailure 'PowerFlow could not complete the update.' -Detail $_.Exception.Message -Hint $hint }
}

# Validate before prefix expansion, duplicate folding or positional splatting.
# In particular, PowerShell delivers -Yes:$false as two tokens, '-Yes:' and a Boolean.
function Invoke-PFUpdateRequest {
    param([object[]]$Argv,[string]$Command,[switch]$Piped)
    foreach ($item in $Argv) {
        if ($null -eq $item -or $item -is [array]) { Write-PFFailure 'Supply one option at a time.'; return }
    }
    $request=Split-PFEducateFlag -Argv $Argv -Command $Command
    $tokens=$request.Argv
    $normal=@()
    $approved=$false
    if ($tokens.Count) {
        $first=$tokens[0]
        if ($tokens.Count -eq 1 -and $first -is [string] -and $first -match '\A--?yes(?:=(true|false))?\z') {
            $approved=$Matches[1] -ne 'false'
            $normal+=@($first)
        } elseif ($tokens.Count -eq 2 -and $first -is [string] -and $first -match '\A-yes:\z' -and $tokens[1] -is [bool]) {
            $approved=$tokens[1]
            $normal+="--yes=$approved"
        } else {
            Write-PFFailure "$Command received an unexpected option or extra argument." -Hint 'Use one update action and optionally --yes.'
            return
        }
    }
    if ($Piped -and !$approved) { Write-PFWarning 'Run interactively or explicitly approve the update with --yes.'; return }
    if ($request.Educate) { $normal+='--educate' }
    Invoke-PFParamCommand -Target 'Invoke-PFSelfUpdate' -Command $Command -Argv $normal
}

function Invoke-PFSelfUpdate {
    param([switch]$Yes)
    Invoke-PFUpdateFlow -Mode Manual -Yes:$Yes
}

function powerflow-update {
    Invoke-PFUpdateRequest -Command 'powerflow-update' -Argv $args -Piped:($MyInvocation.ExpectingInput -or $MyInvocation.PipelineLength -gt 1)
}

<#
.SYNOPSIS
    Get detailed PowerFlow version information
.DESCRIPTION
    Shows current PowerFlow version, repository info, and installation status
.EXAMPLE
    Get-PowerFlowVersion     # Shows detailed version info
#>
function Get-PowerFlowVersion {
    Write-Host ""
    Write-Host "╭─ 🚀 POWERFLOW VERSION INFO ─────────────────────────────────────────────╮" -ForegroundColor Cyan
    Write-Host "│                                                                          │" -ForegroundColor Cyan
   Write-Host "│  📦 Version: ${script:POWERFLOW_VERSION}".PadRight(73) + "│" -ForegroundColor Cyan
Write-Host "│  📍 Repository: ${script:POWERFLOW_REPO}".PadRight(73) + "│" -ForegroundColor Cyan
    Write-Host "│  📄 Profile: $PROFILE".PadRight(73) + "│" -ForegroundColor Cyan

    # Check installation status
    $profileExists = Test-Path $PROFILE
    $depsInstalled = @("starship", "fzf", "zoxide", "lsd", "git") | ForEach-Object {
        Get-Command $_ -ErrorAction SilentlyContinue
    } | Measure-Object | Select-Object -ExpandProperty Count

    Write-Host "│  ✅ Profile Loaded: $profileExists".PadRight(73) + "│" -ForegroundColor Cyan
    Write-Host "│  🔧 Dependencies: $depsInstalled/5 installed".PadRight(73) + "│" -ForegroundColor Cyan

    # Check last update
    if (Test-Path $script:BookmarkFile) {
        $bookmarkCount = (Get-Bookmarks).Count
        Write-Host "│  🔖 Bookmarks: $bookmarkCount configured".PadRight(73) + "│" -ForegroundColor Cyan
    }

    Write-Host "│                                                                          │" -ForegroundColor Cyan
    Write-Host "╰──────────────────────────────────────────────────────────────────────────╯" -ForegroundColor Cyan
    Write-Host ""
}

<#
.SYNOPSIS
    Show PowerFlow version (short format)
.DESCRIPTION
    Quick version display for status checks
.EXAMPLE
    powerflow-version     # Shows version info
#>
function powerflow-version {
    Write-Host "🚀 PowerFlow v${script:POWERFLOW_VERSION}" -ForegroundColor Cyan
    Write-Host "📍 Repository: ${script:POWERFLOW_REPO}" -ForegroundColor DarkGray
    Write-Host "📄 Profile: $PROFILE" -ForegroundColor DarkGray
}

function Set-PFReminderPreference {
    param([bool]$Enabled)
    $path=Join-Path $script:PowerFlowRoot 'config/PowerFlow.settings.ps1'
    try {
        $raw=Get-Content -Raw -LiteralPath $path -ErrorAction Stop
        $pattern='(?m)^\s*\$script:CHECK_PROFILE_UPDATES\s*=\s*\$(?:true|false)\b'
        if ($raw -notmatch $pattern) { throw 'Missing reminder setting' }
        $replacement='$script:CHECK_PROFILE_UPDATES = $'+$Enabled.ToString().ToLowerInvariant()
        $updated=$raw -replace $pattern,$replacement
        Set-Content -LiteralPath $path -Value $updated -Encoding UTF8 -NoNewline -ErrorAction Stop
        $script:CHECK_PROFILE_UPDATES=$Enabled
        if ($Enabled) {
            Remove-Item -LiteralPath (Join-Path (Get-TempPath) '.powerflow_update_check') -ErrorAction SilentlyContinue
            Write-Host 'Update reminders enabled.' -ForegroundColor Green
        } else { Write-Host 'Update reminders disabled. Run pwsh-reminders to re-enable.' -ForegroundColor Yellow }
    } catch { Write-PFFailure 'Could not save the update reminder preference.' -Hint 'Check your profile settings and permissions.' }
}

function pwsh-reminders {
    if (!(Test-PFUpdateInteractive)) { Write-PFWarning 'Open a terminal to change reminders.'; return }
    $change=if ($script:CHECK_PROFILE_UPDATES) { 'off' } else { 'on' }
    $choice=Read-Host "Turn $change update reminders? [y/N]"
    if ($choice -in 'y','yes') { Set-PFReminderPreference (!$script:CHECK_PROFILE_UPDATES) }
    else { Write-Host 'No change.' -ForegroundColor DarkGray }
}

# ── pwsh-h registration ───────────────────────────────────────────────────────
Register-PFCommand -Name 'powerflow-version'   -Section '⚙️ CONFIGURATION & SETTINGS' -Synopsis 'show the PowerFlow version'
Register-PFCommand -Name 'powerflow-update'    -Section '⚙️ CONFIGURATION & SETTINGS' -Synopsis 'full-tree update via the real installer'
Register-PFCommand -Name 'Get-PowerFlowVersion' -Section '⚙️ CONFIGURATION & SETTINGS' -Synopsis 'detailed version and install status'
Register-PFCommand -Name 'pwsh-reminders'      -Section '⚙️ CONFIGURATION & SETTINGS' -Synopsis 'toggle the startup update reminder'
