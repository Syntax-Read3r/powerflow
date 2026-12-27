# Domain: Core | File: powerflow-update.ps1
# Shared by the standalone installer and the profile. No work occurs on import.
# Depends: the active platform's locations.ps1

function Invoke-PFVerifiedRemoval {
    param([string]$Root,[string]$Platform)
    $entry=Join-Path $Root 'uninstall.ps1'
    $base=Split-Path $PROFILE -Parent
    if ($base -cne $Root) { throw 'Open the verified installed profile first.' }
    $helper=Join-Path $base 'platform/common/installation-inventory.ps1'
    $record=Get-Content -LiteralPath (Join-Path $base '.powerflow-manifest.json') -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
    if (!$record.hashes -or (Get-FileHash -LiteralPath $helper -ErrorAction Stop).Hash -cne $record.hashes.'platform/common/installation-inventory.ps1') {
        throw 'Restore the verified installation inventory before removal.'
    }
    . $helper
    $inventory=Get-PFInstallationInventory $base $Platform
    foreach ($file in $helper,$entry,$PROFILE) {
        if (!$inventory.Files[$file] -or $inventory.Changed -contains $file -or
            $inventory.Files[$file] -cne (Get-PFInstallHash $file)) { throw 'Restore the original profile and removal files first.' }
    }
    & $entry -FromProfile
}

function Test-PFUpdateInteractive {
    param([switch]$Piped)
    if ($Piped -or $Host.Name -ne 'ConsoleHost' -or $env:CI -in 'true','1' -or $env:SSH_ORIGINAL_COMMAND -or
        $PSSenderInfo -or ![Environment]::UserInteractive -or [Console]::IsInputRedirected -or
        [Console]::IsOutputRedirected -or [Console]::IsErrorRedirected) { return $false }
    # A script with an allocated TTY is still a script. An ordinary SSH login is interactive.
    $cli=[Environment]::GetCommandLineArgs()
    for ($i=1; $i -lt $cli.Count; $i++) {
        if ($cli[$i] -match '^[-/](?:workingdirectory|wd|executionpolicy|ep|configurationname|settingsfile)$') { $i++; continue }
        if ($cli[$i] -match '^[-/](?:noni|c|f|e|s(?:erver|sh))' -or $cli[$i] -notmatch '^[-/]') { return $false }
    }
    # A .ps1 started *from* an interactive console is still automation.
    foreach ($frame in Get-PSCallStack) {
        if ($frame.Command -like '*.ps1' -and $frame.Command -ne 'Microsoft.PowerShell_profile.ps1') { return $false }
    }
    return $true
}

function Get-PFTerminalCapabilities {
    $width=0
    $color=$unicode=$box=$light=$false
    try {
        $width=$Host.UI.RawUI.WindowSize.Width
        $tty=![Console]::IsOutputRedirected -and $env:TERM -ne 'dumb' -and $PSStyle.OutputRendering -ne 'PlainText'
        $color=$tty -and $Host.UI.SupportsVirtualTerminal -and $null -eq $env:NO_COLOR
        $box=[Console]::OutputEncoding.CodePage -eq 65001 -and $env:TERM -ne 'dumb'
        $unicode=$tty -and $box
    } catch { $color=$unicode=$false }
    if ($width -lt 16) { $width=80 }
    if ($color) {
        try { $light=[string]$Host.UI.RawUI.BackgroundColor -in 'White','Gray','Yellow','Cyan','Green' } catch { }
    }
    $rgb=$color -and ($env:COLORTERM -in 'truecolor','24bit' -or $env:WT_SESSION -or $env:TERM -match 'direct$')
    @{Width=[int]$width; Color=$color; Unicode=$unicode; Box=$box; Light=$light; TrueColor=[bool]$rgb}
}

function Get-PFNoticeWidth { (Get-PFTerminalCapabilities).Width }
function Test-PFNoticeColor { (Get-PFTerminalCapabilities).Color }

function Test-PFReleaseVersion {
    param($Value)
    return ($Value -is [string] -and $Value -cmatch '\A(?:0|[1-9][0-9]{0,8})(?:\.(?:0|[1-9][0-9]{0,8})){2}\z')
}

function Get-PFSettingsVersion {
    param([string]$Root)
    $settings=Join-Path $Root 'config/PowerFlow.settings.ps1'
    $rows=@(Select-String -LiteralPath $settings -Pattern '^\s*\$script:POWERFLOW_VERSION\s*=\s*"([^"]+)"\s*(?:#.*)?$' -ErrorAction Stop)
    if ($rows.Count -eq 1) { return $rows[0].Matches[0].Groups[1].Value }
}

function Get-PFInstalledManifest {
    param([string]$Root=$script:PowerFlowRoot)
    if (!$Root) { return }
    try {
        $path=Join-Path $Root '.powerflow-manifest.json'
        if (!(Test-Path -LiteralPath $path -PathType Leaf)) { return }
        $record=Get-Content -Raw -LiteralPath $path -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        $profilePath=Join-Path $Root 'Microsoft.PowerShell_profile.ps1'
        if ($record -is [array] -or $record.version -isnot [string] -or !$record.version -or
            $record.installRoot -isnot [string] -or $record.profilePath -isnot [string] -or
            $record.installRoot -cne $Root -or $record.profilePath -cne $profilePath -or
            !(Test-Path -LiteralPath $profilePath -PathType Leaf) -or $record.version -cne (Get-PFSettingsVersion $Root)) { return }
        return $record
    } catch { return }
}

function Test-PFUpdateFiles {
    param([string]$Root)
    foreach ($file in 'Microsoft.PowerShell_profile.ps1','config/PowerFlow.settings.ps1','install.ps1','uninstall.ps1','platform/common/installation-inventory.ps1',
        'config/paths.windows.ps1','config/paths.linux.ps1','components/help/menu.ps1','windows-only/coreutils.ps1',
        'components/core/version.ps1','components/core/powerflow.ps1','components/core/whats-new.ps1',
        'components/core/releases.json','platform/common/powerflow-update.ps1',
        'platform/windows/adapters/locations.ps1','platform/linux/adapters/locations.ps1',
        'platform/windows/adapters/powerflow-update.ps1','platform/linux/adapters/powerflow-update.ps1') {
        if (!(Test-Path -LiteralPath (Join-Path $Root $file) -PathType Leaf)) { return $false }
    }
    foreach ($family in 'container','proxmox-management','ssh-session','reachability') {
        foreach ($dir in 'common','linux/adapters','windows/adapters') {
            if (!(Test-Path -LiteralPath (Join-Path $Root "platform/$dir/$family.ps1") -PathType Leaf)) { return $false }
        }
    }
    # Verify every ordered import, including unrelated domains, before replacing the old tree.
    $boot=Join-Path $Root 'Microsoft.PowerShell_profile.ps1'
    $imports=@(Select-String -LiteralPath $boot -Pattern '^\s*"(components[\\/][^"]+\.ps1)"' -ErrorAction Stop)
    foreach ($row in $imports) {
        if (!(Test-Path -LiteralPath (Join-Path $Root $row.Matches[0].Groups[1].Value) -PathType Leaf)) { return $false }
    }
    return ($imports.Count -gt 0)
}

function Get-PFUpgradeStorage {
    param([string]$Root)
    $key=[IO.Path]::GetFullPath($Root)
    if ($env:OS -eq 'Windows_NT') { $key=$key.ToLowerInvariant() }
    $hash=[Security.Cryptography.SHA256]::Create()
    try { $id=[BitConverter]::ToString($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes($key))).Replace('-','') }
    finally { $hash.Dispose() }
    $base=Join-Path (Get-PowerFlowDataPath) 'upgrades'
    @{Directory=$base;Lock=(Join-Path $base "$id.lock");Seen=(Join-Path $base "$id.seen")}
}

function Enter-PFUpgradeLock {
    param($Storage)
    [void][IO.Directory]::CreateDirectory($Storage.Directory)
    try { return [IO.File]::Open($Storage.Lock,'OpenOrCreate','ReadWrite','None') }
    catch [IO.IOException] { return $null }
}

function Write-PFUpgradeFile {
    param([string]$Path,[string]$Text)
    # Keep the old file intact if serialization, flush or replacement fails.
    $temp=$Path+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
    try {
        [IO.File]::WriteAllText($temp,$Text,[Text.UTF8Encoding]::new($false))
        if ([IO.File]::Exists($Path)) {
            if ([Environment]::Version.Major -ge 5) { [IO.File]::Move($temp,$Path,$true) }
            else { [IO.File]::Replace($temp,$Path,$null) }
        } else { [IO.File]::Move($temp,$Path) }
    } finally { if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) } }
}

function Get-PFUpgradeRange {
    param($Record)
    $range=$Record.lastUpgrade
    if ($range -and $range -isnot [array] -and (Test-PFReleaseVersion $range.from) -and
        (Test-PFReleaseVersion $range.to) -and $range.to -ceq $Record.version -and
        [version]$range.to -gt [version]$range.from -and $Record.noticeId -is [string] -and
        $Record.noticeId -cmatch '\A[0-9a-f]{32}\z') { return $range }
}

function Test-PFUpgradePending {
    param($Record,$Storage)
    if (!(Get-PFUpgradeRange $Record)) { return $false }
    return (![IO.File]::Exists($Storage.Seen) -or [IO.FileInfo]::new($Storage.Seen).Length -ne 32 -or
        [IO.File]::ReadAllText($Storage.Seen) -cne $Record.noticeId)
}

function Set-PFUpgradeRange {
    param($Previous,$Manifest,$Storage)
    if (!(Test-PFReleaseVersion $Previous.version) -or !(Test-PFReleaseVersion $Manifest.version)) { return }
    if ($Previous.version -ceq $Manifest.version) {
        if (Get-PFUpgradeRange $Previous) {
            $Manifest.lastUpgrade=$Previous.lastUpgrade
            $Manifest.noticeId=$Previous.noticeId
        }
    } elseif ([version]$Previous.version -lt [version]$Manifest.version) {
        $from=$Previous.version
        if (Test-PFUpgradePending $Previous $Storage) { $from=$Previous.lastUpgrade.from }
        $Manifest.lastUpgrade=[ordered]@{from=$from;to=$Manifest.version}
        $Manifest.noticeId=[guid]::NewGuid().ToString('N')
    }
}

function Get-PFVerifiedRelease {
    param([string]$Version)
    . (Join-Path $PSScriptRoot '../../install.ps1') -ReleaseFunctionsOnly
    Get-PFReleaseSelection $Version
}

function Invoke-PFUpdateInstaller {
    param([string]$ExpectedVersion,$Selection)
    if (!(Test-PFReleaseVersion $ExpectedVersion) -or $ExpectedVersion -cne $Selection.Version) { throw 'Invalid update target.' }
    $target=$ExpectedVersion
    . (Join-Path $PSScriptRoot '../../install.ps1') -ReleaseFunctionsOnly
    Invoke-PFReleaseInstall $Selection $target -AssumeYes -SkipDeps
}

function Invoke-PFVerifiedReinstall {
    $loaded=$script:POWERFLOW_VERSION
    . (Join-Path $PSScriptRoot '../../install.ps1') -ReleaseFunctionsOnly
    $selection=Get-PFReleaseSelection $loaded
    if ((Read-Host "Reinstall verified PowerFlow v$loaded? (y/N)") -ne 'y') { return }
    if ((Invoke-PFReleaseInstall $selection -AssumeYes -SkipDeps) -ne 0) { throw 'Reinstallation failed.' }
}
