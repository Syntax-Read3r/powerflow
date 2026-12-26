# Standalone, offline, on both release runners. No hardware or native tools required.
$ErrorActionPreference = 'Stop'
$root = Split-Path (Split-Path $PSScriptRoot)
$PowerFlowOS = if ($IsWindows) { 'windows' } else { 'linux' }
$fixture = Join-Path ([IO.Path]::GetTempPath()) "pf-yubi-$([guid]::NewGuid().ToString('N'))"
$null = [IO.Directory]::CreateDirectory($fixture)
$PowerFlowRoot = $fixture
$script:checks = 0
function Assert-Yubi([bool]$Ok,[string]$Name) {
    if (!$Ok) { throw "$Name failed at $($MyInvocation.ScriptName):$($MyInvocation.ScriptLineNumber)" }
    $script:checks++
}

try {
    . "$root/platform/$PowerFlowOS/adapters/packages.ps1"
    . "$root/platform/$PowerFlowOS/adapters/yubikey.ps1"
    . "$root/components/help/registry.ps1"
    . "$root/components/help/catalog.ps1"
    . "$root/components/core/dependencies.ps1"
    . "$root/components/shared/flags.ps1"
    . "$root/components/shared/terminal.ps1"
    . "$root/components/help/menu.ps1"
    . "$root/components/yubikey/catalog.ps1"
    . "$root/components/yubikey/setup.ps1"
    . "$root/components/yubikey/ssh.ps1"
    . "$root/components/yubikey/command.ps1"
    & { . "$PSScriptRoot/adapters.ps1" }
    . "$PSScriptRoot/fixtures.ps1"
    function Test-PFHelpBrowserAvailable { $false }
    Reset-Fixture
    $rows = @('yubi','yubi setup','yubi list','yubi status','yubi pin','yubi ssh','yubi reset --dry-run','yubi reset')
    Assert-Yubi (@(Get-PFCommandRegistry | Where-Object Name -eq 'yubi').Count -eq 1 -and
        (Get-Alias yubikey).Definition -eq 'yubi') 'Single registration and alias'
    foreach ($call in @({pwsh-help},{pwsh-h},{pwsh-help --advanced},{pwsh-h -a})) {
        $out = Invoke-Scenario $call
        Assert-Yubi ($out -match '🔑 YubiKey' -and $out -match 'Use yubi or yubikey for any command') 'Y01 visible section'
        foreach ($row in $rows) {
            Assert-Yubi ([regex]::Matches($out, '(?m)^    '+[regex]::Escape($row)+'  +\S').Count -eq 1) "Y01 $row"
        }
    }
    $reference = Invoke-Scenario {yubi}
    foreach ($width in 40,60,80,120) {
        & {
            function Get-PFYubiWidth { $width }
            $lines = (Invoke-Scenario {yubi}) -split '\r?\n'
            Assert-Yubi (!($lines | Where-Object { $_.Length -gt $width })) "Y02 wrap at $width"
        }
    }
    foreach ($call in @({pwsh-h yubi},{pwsh-help yubikey},{yubikey},{yubi help},{yubi --help},{yubikey --help},
        {yubi setup --help},{yubi ssh --help},{yubikey ssh --help},{yubikey reset --help},{yubi reset --help},
        {yubi setup -h extra},{yubi --help reset --force},{yubi pin --help SENSITIVE-MARKER})) {
        Assert-Yubi ((Invoke-Scenario $call) -ceq $reference) 'Y02 identical help'
    }
    $index = @(Get-PFHelpBrowserRows | Where-Object Section -eq '🔑 YubiKey')
    Assert-Yubi (($index.Name -join ',') -ceq ($rows -join ',') -and @($index.Id | Sort-Object -Unique).Count -eq 8) 'Y02 stable rows'
    foreach ($term in 'yubi','YubiKey','setup','install','ykman','PIN','FIDO','SSH','hardware key','status','reset') {
        $hits = @($index | Where-Object { "$($_.Name) $($_.Synopsis) $($_.Search)" -match $term })
        Assert-Yubi ($hits.Count -ge 1 -and ($term -notin 'SSH','hardware key' -or $hits.Count -eq 1)) "Y02 $term"
    }
    foreach ($text in 'yubi s','yubikey s','yubi reset --d','yubikey reset --d') {
        $completions = (TabExpansion2 $text $text.Length).CompletionMatches.CompletionText
        Assert-Yubi ('ssh' -in $completions -or '--dry-run' -in $completions) 'Y02 completion'
    }
    & {
        function Get-TempPath { $fixture }
        function fzf { $global:LASTEXITCODE=0; $input | Where-Object { $_ -match '^yubi reset --dry-run\t' } }
        function Test-PFHelpBrowserAvailable { $true }
        Assert-Yubi ((Invoke-Scenario { pwsh-h -a }) -ceq $reference) 'Y02 browser selection passive'
    }
    foreach ($call in @({yubi pin SENSITIVE-MARKER},{yubi reset --force},{yubi reset --dry-run extra},
        {yubikey reset --pin SENSITIVE-MARKER},{yubi ssh --new-pin SENSITIVE-MARKER},{yubi foo},{yubi 'reset --dry-run'},
        {yubi reset -n},{yubi setup x},{yubi ssh --dry-run},{yubi reset --dry-run --dry-run})) {
        Assert-Yubi ((Invoke-Scenario $call) -match 'Unsupported') 'Y07 invalid input'
    }
    Assert-Yubi ((Invoke-Scenario {'SENSITIVE-MARKER' | yubi setup}) -match 'interactive terminal') 'Y06 pipeline refused'
    $sim.Terminal = $false
    foreach ($call in @({yubi setup},{yubi pin},{yubi ssh},{yubikey reset})) {
        Assert-Yubi ((Invoke-Scenario $call) -match 'interactive terminal') 'Y06 unattended'
    }
    Assert-Yubi (!$sim.ResolveCount -and !$sim.Commands.Count) 'Y02/Y07 no probes'
    . "$PSScriptRoot/device.ps1"
    . "$PSScriptRoot/ssh.ps1"
    & (Join-Path $PSHOME ('pwsh' + $(if ($IsWindows) { '.exe' }))) -NoProfile -NonInteractive -File "$PSScriptRoot/profile.ps1" -Fixture $fixture
    Assert-Yubi ($LASTEXITCODE -eq 0) 'Y12 isolated install and profile'
    Write-Host "Y01–Y24 passed on $PowerFlowOS ($checks assertions, simulated devices and native commands)."
} finally {
    $resolved = [IO.Path]::GetFullPath($fixture)
    if ([IO.Path]::GetFileName($resolved) -cmatch '^pf-yubi-[a-f0-9]{32}$' -and
        [IO.Path]::GetDirectoryName($resolved) -eq [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetTempPath()) -and
        !(Get-Item -LiteralPath $resolved).LinkType) {
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
