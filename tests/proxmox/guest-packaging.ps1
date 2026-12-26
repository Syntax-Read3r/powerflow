. (Join-Path $PSScriptRoot 'test-helpers.ps1')
$repo = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$tempParent = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$fixtureRoot = Join-Path $tempParent ('pf-guest-package-' + [guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($fixtureRoot) | Out-Null
$profilePath = Join-Path $fixtureRoot 'Microsoft.PowerShell_profile.ps1'
$originalProfile = $PROFILE
try {
    $PROFILE = $profilePath
    # The shared installer copies both platform trees in either mode. Linux's
    # no-dependency path avoids invoking the Windows Scoop prerequisite check.
    & (Join-Path $repo 'install.ps1') -Prefix $repo -Platform linux -Yes -NoDeps 6>$null
    $manifest = Get-Content -LiteralPath (Join-Path $fixtureRoot '.powerflow-manifest.json') -Raw | ConvertFrom-Json
    $paths = @('platform/common/proxmox-management.ps1','platform/common/proxmox-metrics.ps1','components/help/catalog.ps1','platform/common/ssh-session.ps1',
        'platform/common/container.ps1','platform/common/reachability.ps1','platform/common/proxmox-resource-pools.ps1','components/network/servers.ps1',
        'platform/common/proxmox-first-boot.ps1','components/proxmox/clone-deployment.ps1','components/proxmox/first-boot.ps1',
        'platform/linux/first-boot/host.ps1','platform/linux/first-boot/jobs.ps1','platform/linux/first-boot/install.sh',
        'platform/windows/adapters/proxmox-management.ps1','platform/linux/adapters/proxmox-management.ps1')
    $paths += @('catalog','model','read','change','tree','metrics','search' | ForEach-Object { "components/proxmox/resource-pool-$_.ps1" })
    $paths += @('catalog','model','read','change','live' | ForEach-Object { "components/proxmox/id-$_.ps1" })
    $paths += @('platform/common/proxmox-register.ps1','platform/linux/adapters/proxmox-register.ps1','platform/windows/adapters/proxmox-register.ps1')
    $paths += @('components/proxmox/console.ps1','components/proxmox/console-inventory.ps1',
        'platform/linux/adapters/proxmox-console.ps1','platform/windows/adapters/proxmox-console.ps1')
    $paths += @('components/proxmox/zfs-model.ps1','components/proxmox/zfs.ps1','platform/linux/adapters/proxmox-zfs.ps1',
        'platform/linux/adapters/proxmox-zfs-store.ps1','platform/windows/adapters/proxmox-zfs.ps1')
    foreach ($file in $paths) {
        Assert-PmxTest (Test-Path -LiteralPath (Join-Path $fixtureRoot $file)) "Missing installed file $file"
        Assert-PmxTest (@($manifest.files | Where-Object { "$_" -replace '\\','/' -like "*/$file" }).Count -eq 1) "Missing manifest record $file"
    }
    foreach ($path in @('components/proxmox/guest-catalog.ps1','components/proxmox/guest-operations.ps1','components/proxmox/guest-connection.ps1','components/proxmox/guest-change.ps1','components/proxmox/guest.ps1','platform/common/guest-ssh.ps1','platform/windows/adapters/guest-ssh.ps1','platform/linux/adapters/guest-ssh.ps1')) {
        Assert-PmxTest (Test-Path -LiteralPath (Join-Path $fixtureRoot $path)) "Packaged guest file missing: $path"
        Assert-PmxTest (@($manifest.files | Where-Object { "$_" -replace '\\','/' -like "*/$path" -or "$_" -replace '\\','/' -eq $path }).Count -gt 0) "Guest file absent from installer manifest: $path"
    }
    $settings = Join-Path $fixtureRoot 'config/PowerFlow.settings.ps1'
    $settingsText = [IO.File]::ReadAllText($settings) -replace '(?m)(\$script:CHECK_(?:PROFILE_UPDATES|DEPENDENCIES|UPDATES)\s*=\s*)\$true','$1$false'
    [IO.File]::WriteAllText($settings,$settingsText)
    Push-Location -LiteralPath $fixtureRoot
    try {
        function guest { 'occupied' }
        function tree { 'prior tree' }
        function pool { 'prior pool' }
        . $profilePath 6>$null
        Assert-PmxTest ((guest) -eq 'occupied') 'Profile overwrote an existing guest command.'
        $help = (pmx help 6>&1) -join "`n"
        Assert-PmxTest ($help -match 'pmx guest <vm> hostname sync' -and $help -match 'ssh fingerprint --via agent') 'Packaged help does not resolve.'
        Remove-Item -LiteralPath Function:guest
        . $profilePath 6>$null
        . $profilePath 6>$null
        Assert-PmxTest ((Get-Alias guest -ErrorAction SilentlyContinue).Definition -eq 'Invoke-PmxGuestShortcut') 'Owned guest shortcut is missing on profile reload.'
        Assert-PmxTest (@(Get-PFCommandRegistry | Where-Object Name -eq 'pmx').Count -eq 1) 'Reload duplicated PMX registration.'
        $shortHelp = (guest 102 hostname check --help 6>&1) -join "`n"
        Assert-PmxTest ($shortHelp -ceq $help) 'Shortcut help is disconnected from the main router.'
        Assert-PmxTest ((tree) -ceq 'prior tree' -and (pool) -ceq 'prior pool') 'Native command collision on reload'
        foreach ($verb in 'status','candidates','plan','apply','verify') {
            $rendered = $help -replace '\s+', ' '
            Assert-PmxTest ($rendered.Contains("pmx zfs $verb <") -and $rendered -match 'Native  *') "Missing installed ZFS topic $verb"
        }
        Assert-PmxTest (!(Test-ProxmoxZfsApplyEnabled)) 'Packaged ZFS write path enabled'
        foreach ($cmd in 'Invoke-PmxZfsCommand','Get-PmxZfsPlanState','Read-ProxmoxZfsPlan','Get-ProxmoxZfsSnapshot') {
            Assert-PmxTest ([bool](Get-Command $cmd -ErrorAction SilentlyContinue)) "Missing installed handler $cmd"
        }
        Write-PmxTestPass 'Installed ZFS topics, platform handlers and disabled live apply'
        foreach ($form in Import-Csv (Join-Path $PSScriptRoot 'fixtures/id-forms.csv')) {
            Assert-PmxTest ($rendered.Contains($form.Syntax)) "Missing installed form $($form.Syntax)"
        }
        foreach ($cmd in 'Invoke-PmxIdCommand','Get-PmxIdLive','Get-PmxRegisterRoot','Write-PmxPoolTree') {
            Assert-PmxTest ([bool](Get-Command $cmd -ErrorAction SilentlyContinue)) "Missing installed handler $cmd"
        }
        Write-PmxTestPass 'Installed VMID register, private storage adapter, tree renderer and 14 forms'
        foreach ($cmd in 'Invoke-PmxConsoleCommand','Get-PmxConsoleInventory','Get-PmxConsoleBlocker','Invoke-PmxConsoleQuery',
            'Invoke-PmxConsoleTerminal','Get-PmxConsoleTerminalResult') {
            Assert-PmxTest ([bool](Get-Command $cmd -ErrorAction SilentlyContinue)) "Missing installed console handler $cmd"
        }
        Assert-PmxTest ($rendered.Contains('pmx console --check') -and $rendered.Contains('pmx console <name>')) 'Missing installed console reference'
        Write-PmxTestPass 'Installed console inventory, session adapter and unified reference'
        foreach ($form in Import-Csv (Join-Path $PSScriptRoot 'fixtures/resource-pools/expected-help.csv')) {
            Assert-PmxTest ($rendered.Contains($form.Syntax) -and $rendered -match 'Native  *') "Missing installed action $($form.Action)"
        }
        foreach ($cmd in 'Invoke-PmxGuestSetup','New-PmxAgentSetupTokens','Show-PmxVmConfig','Get-PFServers','Show-PmxPools','Show-PmxManagedStorage','Get-PmxPoolView','Invoke-PmxPoolChange','Get-PmxVmAutostart','New-PmxPoolManagementTokens') {
            Assert-PmxTest ([bool](Get-Command $cmd -ErrorAction SilentlyContinue)) "Missing installed handler $cmd"
        }
        Write-PmxTestPass 'PF54-077..078 installed resource-pool modules, topics and retained tree/pool commands'
    } finally { Pop-Location }
} finally {
    $PROFILE = $originalProfile
    $resolvedFixture = [IO.Path]::GetFullPath($fixtureRoot)
    if ($resolvedFixture.StartsWith($tempParent, [StringComparison]::OrdinalIgnoreCase) -and (Split-Path $resolvedFixture -Leaf) -like 'pf-guest-package-*' -and [IO.Directory]::Exists($resolvedFixture)) { [IO.Directory]::Delete($resolvedFixture,$true) }
}
Write-PmxTestPass 'isolated installer manifest, actual profile load, command collision and repeated reload'
