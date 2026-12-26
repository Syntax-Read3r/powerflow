$temp=[IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$box=Join-Path $temp ('pf-core-'+[guid]::NewGuid().ToString('N'))
$root=Join-Path $box 'PowerShell'
$oldProfile=$PROFILE
$oldXdg=$env:XDG_DATA_HOME
$oldLocal=$env:LOCALAPPDATA
$jobs=@()
try {
    [void][IO.Directory]::CreateDirectory($root)
    $env:LOCALAPPDATA=$env:XDG_DATA_HOME=$box
    $PROFILE=Join-Path $root 'Microsoft.PowerShell_profile.ps1'
    $script:PowerFlowRoot=$root
    $manifestPath=Join-Path $root '.powerflow-manifest.json'
    $settings=Join-Path $root 'config/PowerFlow.settings.ps1'
    $storage=Get-PFUpgradeStorage $root
    $installed=Get-PFSettingsVersion $repo
    $script:POWERFLOW_VERSION=$installed
    Assert-Core (!(Test-PFUpdateInteractive)) 'noninteractive test runner'
    Assert-Core ($storage.Seen -ne (Get-PFUpgradeStorage $box).Seen) 'isolate installation roots'
    function Install-TestBuild {
        param([string]$Target)
        & (Join-Path $repo 'install.ps1') -Prefix $repo -Platform linux -Yes -NoDeps -ExpectedVersion $Target 6>$null
    }
    Set-Content -LiteralPath $PROFILE -Value '# initial test profile'
    Install-TestBuild
    $first=Get-PFInstalledManifest
    foreach ($relative in 'components/shared/terminal.ps1','components/proxmox/resource-readings.ps1',
        'components/core/recovery.ps1','platform/common/container.ps1','platform/common/proxmox-management.ps1',
        'platform/common/ssh-session.ps1','platform/common/reachability.ps1','platform/linux/adapters/reachability.ps1') {
        $required=Join-Path $root $relative
        $moved=$required+'.held'
        Move-Item -LiteralPath $required -Destination $moved
        try { Assert-Core (!(Test-PFUpdateFiles $root)) 'partial profile missing an ordered import' }
        finally { Move-Item -LiteralPath $moved -Destination $required }
    }
    Assert-Core ($first.version -eq $installed -and !$first.lastUpgrade -and $first.backup) 'first installation and backup'
    Assert-Core (@($first.files -match 'components[\\/]core[\\/]releases.json$').Count -eq 1) 'catalogue packaged'
    $first.version='5.9.1'
    # Simulate an earlier install while retaining the validated inventory.
    $first.dependencies=@(@{name='fzf';installedByPowerFlow=$true})
    $first.optionalDependencies=@(@{name='optional';installedByPowerFlow=$true})
    Write-PFUpgradeFile $manifestPath ($first | ConvertTo-Json -Depth 8)
    . "$repo/platform/common/installation-inventory.ps1"
    [IO.File]::WriteAllText((Join-Path $root '.powerflow-ownership.sha256'),(Get-PFOwnershipDigest $first))
    $raw=[IO.File]::ReadAllText($settings).Replace($installed,'5.9.1') -replace 'CHECK_PROFILE_UPDATES = \$true','CHECK_PROFILE_UPDATES = $false'
    [IO.File]::WriteAllText($settings,$raw)
    $failed=$false
    try { Install-TestBuild '0.0.1' } catch { $failed=$_.Exception.Message -match 'Expected v0.0.1' }
    Assert-Core ($failed -and (Get-PFInstalledManifest).version -eq '5.9.1') 'staged mismatch leaves original intact'
    Install-TestBuild $installed
    $upgraded=Get-PFInstalledManifest
    Assert-Core ($upgraded.lastUpgrade.from -eq '5.9.1' -and $upgraded.lastUpgrade.to -eq $installed -and
        (Test-PFUpgradePending $upgraded $storage)) 'prior version upgrade'
    Assert-Core ($upgraded.backup -eq $first.backup -and (Get-Content $upgraded.backup) -eq '# initial test profile' -and
        $upgraded.dependencies[0].installedByPowerFlow -and $upgraded.optionalDependencies[0].installedByPowerFlow -and
        [IO.File]::ReadAllText($settings).Contains('CHECK_PROFILE_UPDATES = $false')) 'ownership, original backup and preference'
    Install-TestBuild
    $again=Get-PFInstalledManifest
    Assert-Core ($again.installId -ne $upgraded.installId -and $again.noticeId -eq $upgraded.noticeId) 'same-version reinstall'
    $next=@{version='99.0.0'}
    Set-PFUpgradeRange $again $next $storage
    Assert-Core ($next.lastUpgrade.from -eq '5.9.1' -and $next.noticeId -ne $again.noticeId) 'two unseen upgrades merge'
    foreach ($target in '5.8.0','dev') {
        $back=@{version=$target}
        Set-PFUpgradeRange $again $back $storage
        Assert-Core (!$back.noticeId -and !$back.lastUpgrade) 'rollback or development clears incompatible history'
    }
    Assert-Core (!(Show-PFStartupNotice) -and !(Test-Path $storage.Seen)) 'redirect cannot consume'
    $replay=Get-CoreOutput { pfw new }
    Assert-Core ($replay -match 'pfw recovery' -and !(Test-Path $storage.Seen)) 'replay cannot consume'
    function Test-PFUpdateInteractive { $true }
    $script:POWERFLOW_VERSION='5.9.1'
    Assert-Core (!(Show-PFStartupNotice)) 'stale shell'
    $script:POWERFLOW_VERSION=$installed
    $lock=Enter-PFUpgradeLock $storage
    try { Assert-Core ((Show-PFStartupNotice) -and !(Test-Path $storage.Seen)) 'busy lock defers' }
    finally { $lock.Dispose() }
    & {
        function Show-PFUpgradeSummary { throw 'simulated output failure' }
        Show-PFStartupNotice 6>$null | Out-Null
    }
    Assert-Core (Test-PFUpgradePending $again $storage) 'failed render retries'
    & {
        function Write-PFUpgradeFile { throw 'simulated receipt failure' }
        $result=Get-CoreOutput { Show-PFStartupNotice }
        Assert-Core ($result -match 'will retry' -and (Test-PFUpgradePending $again $storage)) 'failed acknowledgement leaves notice unread'
    }

    # Independent pwsh processes share the same storage. Only the terminal predicate is simulated.
    $worker={
        param($Root,$Box)
        $ErrorActionPreference='Stop'
        $env:LOCALAPPDATA=$env:XDG_DATA_HOME=$Box
        $script:PowerFlowRoot=$Root
        $script:PowerFlowOS=if ($IsWindows) { 'windows' } else { 'linux' }
        $script:PFShortNames=@('pfw')
        . (Join-Path $Root "platform/$script:PowerFlowOS/adapters/locations.ps1")
        . (Join-Path $Root "platform/$script:PowerFlowOS/adapters/powerflow-update.ps1")
        . (Join-Path $Root 'components/shared/terminal.ps1')
        . (Join-Path $Root 'components/core/whats-new.ps1')
        $script:POWERFLOW_VERSION=Get-PFSettingsVersion $Root
        function Test-PFUpdateInteractive { $true }
        [IO.File]::WriteAllText((Join-Path $Box "$PID.ready"),'ready')
        $until=[DateTime]::UtcNow.AddSeconds(20)
        while (@(Get-ChildItem $Box -Filter '*.ready').Count -lt 3) {
            if ([DateTime]::UtcNow -gt $until) { throw 'worker rendezvous timed out' }
            Start-Sleep -Milliseconds 25
        }
        (Show-PFStartupNotice 6>&1) -join "`n"
    }
    foreach ($i in 1..3) { $jobs+=Start-Job -ScriptBlock $worker -ArgumentList $root,$box }
    $result=@($jobs | Receive-Job -Wait)
    Assert-Core (@($result -match 'What.s new').Count -eq 1 -and !(Test-PFUpgradePending $again $storage)) 'exactly one parallel delivery'
    Assert-Core (!(Show-PFStartupNotice) -and (Get-CoreOutput { pfw new }) -ceq $replay) 'seen notice remains replayable'
    $next=@{version='99.0.0'}
    Set-PFUpgradeRange $again $next $storage
    Assert-Core ($next.lastUpgrade.from -eq $installed) 'seen upgrades start a fresh range'
    [IO.File]::WriteAllText($storage.Seen,'corrupt')
    Assert-Core (Test-PFUpgradePending $again $storage) 'invalid receipt cannot discard pending notice'
    $again.lastUpgrade.to='bogus'
    Write-PFUpgradeFile $manifestPath ($again | ConvertTo-Json -Depth 8)
    Assert-Core (!(Show-PFStartupNotice)) 'bad range ignored'
    $again.installRoot=$box
    Write-PFUpgradeFile $manifestPath ($again | ConvertTo-Json -Depth 8)
    Assert-Core (!(Get-PFInstalledManifest)) 'foreign manifest ignored'
    Write-PFUpgradeFile $manifestPath '{'
    Assert-Core (!(Get-PFInstalledManifest) -and !(Show-PFStartupNotice)) 'corrupt manifest'
    $failed=$false
    try { Install-TestBuild } catch { $failed=$_.Exception.Message -match 'manifest' }
    Assert-Core ($failed -and (Test-Path $first.backup)) 'corrupt ownership blocks reinstall'
} finally {
    if ($jobs.Count) { $jobs | Remove-Job -Force }
    $PROFILE=$oldProfile
    $env:XDG_DATA_HOME=$oldXdg
    $env:LOCALAPPDATA=$oldLocal
    $resolved=[IO.Path]::GetFullPath($box)
    if ($resolved.StartsWith($temp,[StringComparison]::OrdinalIgnoreCase) -and
        (Split-Path $resolved -Leaf) -match '^pf-core-[a-f0-9]{32}$' -and (Test-Path -LiteralPath $resolved)) {
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
