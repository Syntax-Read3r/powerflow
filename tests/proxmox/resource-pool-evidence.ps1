# Produce reviewable output from the same public router and synthetic process boundary as the tests.
param([Parameter(Mandatory)][string]$EvidencePath)
. (Join-Path $PSScriptRoot 'resource-pool-fixture.ps1')
$script:forbid=$true
$lines = @(
    'POWERFLOW v5.4.0 DEVELOPMENT CHECKOUT'
    'Offline help and simulated Proxmox replies. No live server or guest.'
    ''
    foreach ($cmd in @('pmx help','pmx help vm') + @((Import-Csv (Join-Path $fixtureDir 'expected-help.csv')).Topic)) {
        $cmd
        $tokens=@($cmd.Split(' ') | Select-Object -Skip 1)
        Get-PoolText {pmx @tokens}
        ''
    }
    'SIMULATED CLUSTER'
    Reset-PoolFixture
    foreach ($cmd in 'pmx tree','pmx pool list','pmx pool status Web','pmx pool status Web/Demo -j','pmx pool status Unknown') {
        $cmd
        $tokens=@($cmd.Split(' ') | Select-Object -Skip 1)
        Get-PoolText {pmx @tokens}
        ''
    }
    'SIMULATED LIMITED VISIBILITY'
    Reset-PoolFixture hidden-membership
    'pmx tree'
    Get-PoolText {pmx tree}
)
[IO.File]::WriteAllLines([IO.Path]::GetFullPath($EvidencePath), [string[]]$lines)
foreach ($test in 'resource-pool-existing','resource-pool-changes','vm-autostart') {
    & (Join-Path $PSHOME 'pwsh') -NoProfile -NonInteractive -File (Join-Path $PSScriptRoot "$test.ps1") -EvidencePath $EvidencePath
    if ($LASTEXITCODE) { throw "Evidence failed for $test" }
}
