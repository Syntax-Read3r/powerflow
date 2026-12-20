$ErrorActionPreference = 'Stop'
# Use a local echo fixture to exercise actual stream handling, without a native
# device, installer or SSH executable. Verification stdin must preserve every byte.
$shell = Join-Path $PSHOME $(if ($IsWindows) { 'pwsh.exe' } else { 'pwsh' })
$sample = [byte[]](0,10,13,127,128,255)
$echo = @'
$bytes = [IO.MemoryStream]::new()
[Console]::OpenStandardInput().CopyTo($bytes)
[Console]::Write([Convert]::ToBase64String($bytes.ToArray()))
[Console]::Error.Write('PC/SC not available')
'@
$result = Invoke-PFYubiProcess $shell @('-NoProfile','-NonInteractive','-Command',$echo) Verify -Bytes $sample -OpenSsh
Assert-Yubi ($result.Success -and $result.Text -ceq [Convert]::ToBase64String($sample)) 'Y23 byte-exact stdin and separate diagnostics'
$result = Invoke-PFYubiProcess $shell @('-NoProfile','-NonInteractive','-Command',"[Console]::Write('PIN: Not set'); [Console]::Error.Write('permission denied'); exit 1")
Assert-Yubi (!$result.Success -and $result.Kind -eq 'Denied' -and !$result.Text) 'Y11 nonzero exit overrides text'
Assert-Yubi ('ykman' -notin (Get-RequiredTools).Name -and (Get-OptionalTools).Name -eq 'ykman') 'Y12 optional only'
$psi = New-PFYubiProcessInfo (Join-Path $fixture 'fake') @('a b','x') Terminal -OpenSsh
Assert-Yubi (!$psi.RedirectStandardInput -and !$psi.RedirectStandardError -and !$psi.RedirectStandardOutput -and
    $psi.ArgumentList.Count -eq 2 -and $psi.Environment['SSH_AUTH_SOCK'] -and
    $psi.Environment['SSH_AUTH_SOCK'] -ne $env:SSH_AUTH_SOCK -and !$psi.Environment['SSH_SK_PROVIDER'] -and
    $psi.Environment['SSH_ASKPASS_REQUIRE'] -eq 'never') 'Y24 terminal and agent isolation'
foreach ($message in 'access denied','timed out','cancelled','offline','FIDO2 disabled','not supported') {
    Assert-Yubi ((Get-PFYubiFailure $message) -ne 'Failed') 'Y11 diagnostic classification'
}
$plan = [pscustomobject]@{Manager='fake';Package='fake'}
$manifest = Join-Path $fixture '.powerflow-manifest.json'
[IO.File]::WriteAllText($manifest,'{"dependencies":[{"name":"git"}],"optionalDependencies":[{"name":"other"}]}')
Save-PFYubiOwnership $plan
Save-PFYubiOwnership $plan
$stored = Get-Content -Raw -LiteralPath $manifest | ConvertFrom-Json
Assert-Yubi ($stored.dependencies.name -eq 'git' -and $stored.optionalDependencies.Count -eq 2 -and
    $stored.optionalDependencies[1].installedByPowerFlow) 'Y13 record only this package once'

# Exercise both mappings without using an installed manager, sudo or a network.
& {
    . "$root/platform/linux/adapters/packages.ps1"
    . "$root/platform/linux/adapters/yubikey.ps1"
    function Get-PackageManagerName { $managerFixture }
    function Get-PFYubiDistro { $osFixture }
    function Invoke-PFYubiProcess {
        param($File,$Arguments,$Mode)
        if ($File -eq '/usr/bin/id') { return New-PFYubiResult Ok '0' }
        if ($Mode -eq 'Terminal') { return ($Arguments -join ' ') }
        if ($managerFixture -eq 'apk') { return New-PFYubiResult Ok 'yubikey-manager-5.9.2' }
        New-PFYubiResult Ok '  Candidate: 5.9.2'
    }
    foreach ($case in @('debian apt install --no-upgrade','ubuntu apt install --no-upgrade','fedora dnf install','arch pacman -S --needed','alpine apk add')) {
        $osFixture,$managerFixture,$options = $case -split ' ',3
        $package = Get-PFYubiPackage
        Assert-Yubi ($package.Manager -eq $managerFixture -and (Install-PFYubiPackage $package) -ceq "$options yubikey-manager") "Y13 $osFixture"
    }
    $osFixture = 'other'
    Assert-Yubi (!(Get-PFYubiPackage)) 'Y15 unsupported distro'
}
& {
    . "$root/platform/windows/adapters/packages.ps1"
    . "$root/platform/windows/adapters/yubikey.ps1"
    function Test-Admin { $false }
    function Invoke-PFYubiProcess { param($File,$Arguments,$Mode) $Arguments -join ' ' }
    foreach ($m in 'scoop','winget') {
        $package = @{Manager=$m;File='test';Package=Get-PFYubiPackageName $m}
        $line = Install-PFYubiPackage $package
        if ($m -eq 'scoop') { Assert-Yubi ($line -cmatch 'install main/yubikey-manager-cli$') 'Y13 Main CLI' }
        else { Assert-Yubi ($line -ceq 'install --id Yubico.YubiKeyManagerCLI --exact --source winget --no-upgrade') 'Y13 WinGet' }
    }
    function Get-PackageManagerRoot { $fixture }
    function Get-AppxPackage {
        [pscustomobject]@{PackageFamilyName='Microsoft.DesktopAppInstaller_8wekyb3d8bbwe';InstallLocation=$fixture}
    }
    [IO.File]::WriteAllText((Join-Path $fixture 'winget.exe'),'fixture')
    if ([Runtime.InteropServices.RuntimeInformation]::OSArchitecture -eq 'X64') {
        Assert-Yubi ((Get-PFYubiPackage).Manager -eq 'winget') 'Y13 alternative package when Main is unavailable'
        foreach ($file in 'apps/scoop/current/bin/scoop.ps1','buckets/main/bucket/yubikey-manager-cli.json') {
            $path = Join-Path $fixture $file
            $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
            [IO.File]::WriteAllText($path,'fixture')
        }
        Assert-Yubi ((Get-PFYubiPackage).Manager -eq 'scoop') 'Y13 prefer Main'
    }
    function Get-PFYubiStandalonePath { Join-Path $fixture 'standalone.exe' }
    function Get-Command { @() }
    [IO.File]::WriteAllText((Get-PFYubiStandalonePath),'fixture')
    Assert-Yubi ((Resolve-PFYubiExecutable).Path -eq (Get-PFYubiStandalonePath)) 'Y14 standalone without PATH'
    [IO.File]::Delete((Get-PFYubiStandalonePath))
    $binary = Join-Path $fixture 'apps/yubikey-manager-cli/current/ykman.exe'
    $shim = Join-Path $fixture 'shims/ykman.exe'
    foreach ($path in $binary,$shim) {
        $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
        [IO.File]::WriteAllText($path,'fake')
    }
    [IO.File]::WriteAllText((Join-Path $fixture 'shims/ykman.shim'),"path = `"$binary`"")
    Assert-Yubi ((Resolve-PFYubiExecutable).Path -eq $binary) 'Y14 stale PATH'
    function Test-Admin { $true }
    function Test-PFYubiPublisher { $false }
    Assert-Yubi ((Resolve-PFYubiExecutable).Kind -eq 'Untrusted') 'Y14 elevated publisher'
    [IO.File]::WriteAllText((Get-PFYubiStandalonePath),'fake')
    Assert-Yubi ((Resolve-PFYubiExecutable).Kind -eq 'Conflict') 'Y14 duplicate installation'
}
