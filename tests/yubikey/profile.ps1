# Only run from the suite's private temporary root, in a separate PowerShell process.
param([Parameter(Mandatory)][string]$Fixture)
$ErrorActionPreference = 'Stop'
if ([IO.Path]::GetFileName($Fixture) -cnotmatch '^pf-yubi-[a-f0-9]{32}$' -or
    [IO.Path]::GetDirectoryName($Fixture) -ne [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetTempPath()) -or
    (Get-Item -LiteralPath $Fixture).LinkType) { throw 'Expected isolated test directory' }
$root = Split-Path (Split-Path $PSScriptRoot)
$os = if ($IsWindows) { 'windows' } else { 'linux' }
$source = Join-Path $Fixture 'source'
$destination = Join-Path $Fixture 'installed'
$PROFILE = Join-Path $destination 'Microsoft.PowerShell_profile.ps1'
$env:LOCALAPPDATA = $env:XDG_DATA_HOME = Join-Path $Fixture 'data'
$null = New-Item -ItemType Directory -Path $source,$destination
# The full-tree installer checks the uninstaller before replacing any files.
foreach ($name in 'components','platform','config','windows-only','Microsoft.PowerShell_profile.ps1','install.ps1','uninstall.ps1') {
    Copy-Item -LiteralPath (Join-Path $root $name) -Destination $source -Recurse
}
[void][IO.Directory]::CreateDirectory((Join-Path $source 'docs'))
Copy-Item -LiteralPath (Join-Path $root 'docs/git-rl') -Destination (Join-Path $source 'docs') -Recurse
# Suppress unrelated shell integrations and network checks only in the staged tree.
$settings = Join-Path $source 'config/PowerFlow.settings.ps1'
Add-Content -LiteralPath $settings -Value ''
Add-Content -LiteralPath $settings -Value '$script:CHECK_UPDATES=$script:CHECK_PROFILE_UPDATES=$script:CHECK_DEPENDENCIES=$false'
[IO.File]::WriteAllText((Join-Path $source "config/paths.$os.ps1"),'')
$adapter = Join-Path $source "platform/$os/adapters"
@'
function Test-PackageManager { $true }
function Get-PackageManagerName { 'fixture' }
function Test-Dependency { $true }
'@ | Set-Content -LiteralPath "$adapter/packages.ps1"
@'
function Test-NerdFont { $true }
function Get-NerdFontName { 'fixture-font' }
'@ | Set-Content -LiteralPath "$adapter/fonts.ps1"
@'

function Test-PFYubiTerminal { $true }
function Resolve-PFYubiExecutable {
    if ($script:approved) { return New-PFYubiResult Ok -Path 'fake' }
    New-PFYubiResult Missing
}
function Get-PFYubiPackage { @{Description='fixture'; Manager='dummy'; Package='test-cli'} }
function Read-Host { param($Prompt) if ($Prompt -notlike 'Install YubiKey*') { throw 'Unexpected prompt' }; 'y' }
function Install-PFYubiPackage { $script:approved=$true; New-PFYubiResult Ok }
function Invoke-PFYubiProcess {
    param($File,$Arguments)
    if ($File -ne 'fake' -or $Arguments[0] -ne '-v') { throw 'Unexpected native operation' }
    New-PFYubiResult Ok 'YubiKey Manager (ykman) version: 5.9.2'
}
'@ | Add-Content -LiteralPath "$adapter/yubikey.ps1"
$first = & "$root/install.ps1" -Prefix $source -Platform $os -Yes -YubiKey *>&1 | Out-String
if ($first -notmatch '5.9.2 verified') { throw 'Install option did not verify the CLI' }
Copy-Item -LiteralPath "$root/platform/$os/adapters/yubikey.ps1" -Destination "$adapter/yubikey.ps1" -Force
@'

function Resolve-PFYubiExecutable { $script:probed=$true; New-PFYubiResult Missing }
function Invoke-PFYubiProcess { throw 'Unexpected native operation' }
'@ | Add-Content -LiteralPath "$adapter/yubikey.ps1"
$null = & "$root/install.ps1" -Prefix $source -Platform $os -Yes -NoDeps -YubiKey *>&1
$manifest = Get-Content -LiteralPath "$destination/.powerflow-manifest.json" -Raw | ConvertFrom-Json
if (!(Test-Path -LiteralPath "$destination/uninstall.ps1" -PathType Leaf)) { throw 'Missing installed uninstaller' }
if ($manifest.optionalDependencies.Count -ne 1 -or $manifest.optionalDependencies[0].name -ne 'ykman' -or
    !$manifest.optionalDependencies[0].installedByPowerFlow -or $manifest.dependencies.name -contains 'ykman') {
    throw 'Ownership lost in upgrade'
}
$script:probed=$false
. $PROFILE 6>$null
$manual = pwsh-h 6>&1 | Out-String -Width 180
if ($manual -notmatch 'yubi reset --dry-run' -or $manual -notmatch 'pwsh-help' -or
    $manual -notmatch 'pmx' -or $manual -notmatch 'srv' -or $script:probed) { throw 'Passive profile import failed' }
if ((yubikey setup 6>&1 | Out-String) -notmatch 'interactive terminal' -or $script:probed) { throw 'Unattended mode failed' }
Write-Host 'Isolated install, upgrade, ownership and profile smoke passed.'
