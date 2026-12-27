# Compare independent public inventories with data, without running a catalogue example.
function Register-PFCommand {}
foreach ($part in 'shared','guest-catalog','id-catalog','id-model','resource-pool-catalog','help') { . (Join-Path $repo "components/proxmox/$part.ps1") }
$pmx=@(Get-PmxCommandInventory)
$top=@(Get-ChildItem -LiteralPath (Join-Path $repo 'components'),(Join-Path $repo 'windows-only') -Recurse -Filter '*.ps1' |
    Select-String -Pattern '(?:^|\{)\s*Register-PFCommand\s+-Name\s+[''"]([^''"]+)[''"]' |
    ForEach-Object {
        $name=$_.Matches[0].Groups[1].Value
        if ($name.StartsWith('$c ')) { $name.Replace('$c','dkr'); $name.Replace('$c','pman') }
        elseif ($name -ne 'powerflow') { $name } # same actions as pfw
    } | Sort-Object -Unique)

$fixture=Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'fixtures/public-routes.json') | ConvertFrom-Json
$file=Join-Path $repo 'components/core/releases.json'
$data=Get-Content -LiteralPath $file -Raw -Encoding UTF8 | ConvertFrom-Json
$parsed=@(Get-PFReleaseCatalogue)
Assert-Core ($parsed.Count -eq $data.releases.Count -and $parsed.Count -gt 0) 'all entries valid, unique and renderable'
$latest=$parsed | Sort-Object { [version]$_.version } -Descending | Select-Object -First 1
$required=if ($env:GITHUB_REF_TYPE -eq 'tag') { $env:GITHUB_REF_NAME -replace '^v','' } else { Get-PFSettingsVersion $repo }
# During development only, verify the pending catalogue against the exact
# previous settings and the explicit unreleased entry. Tag checks stay exact.
if ($env:GITHUB_REF_TYPE -ne 'tag' -and $required -ceq '5.9.91' -and $latest.version -ceq '5.10.1' -and
    $latest.previous -ceq $required -and (Get-Content "$repo/CHANGELOG.md" -Raw) -match '(?m)^## \[5\.10\.1\] - Unreleased') {
    Assert-Core ($required -in $parsed.version) 'installed version still covered'
} else { Assert-Core ($latest.version -ceq $required) "catalogue covers v$required" }
$bindings=@('tab','pc','terminal','term','shell','room','teach','wslo','file','f','pgit')
$top+=$bindings
Assert-Core ('create-next' -in $fixture.registered -and 'create-next' -notin $top) 'only approved project generator is retired'
foreach ($prior in $fixture.registered) {
    if ($prior -ne 'create-next') { Assert-Core ($prior -in $top) "retained public command $prior" }
}
Assert-Core ($fixture.baseline -ceq $latest.previous) 'roll the fixture forward to the previous release'
Assert-Core ($top -contains 'pfw' -and $top -contains 'pmx') 'both command families registered'

$shortcuts=@(foreach ($form in Get-PFShortForms) {
    if ($form.StartsWith('-')) { continue } # documented aliases do not inflate example counts
    if ($form -in 'keys','edit','system','path','startup','font','autostart','bash') { continue }
    if ($form -eq 'new') { 'pfw new <version>' }
    if ($form -eq 'help') { 'pfw help [topic]' } else { "pfw $form" }
})
$allPreferences=@(foreach ($os in 'windows','linux') {
    & { $saved=$script:PowerFlowOS
        try { $script:PowerFlowOS=$os; Get-PFPreferenceActions pfw } finally { $script:PowerFlowOS=$saved }
    }
})
$additions=@(
    $top | Where-Object { $_ -notin $fixture.registered -and $_ -notin $fixture.priorAliases -and $_ -notin $bindings }
    $shortcuts | Where-Object { $_ -notin $fixture.shortcuts }
    foreach ($id in $pmx.Id) { if ($id -notin $fixture.pmx) { "pmx $id" } }
    $fixture.reviewedAdditions
)
$current=@(foreach ($feature in $latest.features) { $feature.commands.syntax })
foreach ($addition in $additions) {
    Assert-Core ($addition -in $current) "new public form needs a release example: $addition"
}
Assert-Core (!$latest.fixesOnly -or !$additions.Count) 'fixes-only cannot hide new routes'
$pmxRoutes=@($pmx.Id | ForEach-Object { "pmx $_" })
foreach ($release in $parsed) {
    $ids=@{}
    foreach ($feature in $release.features) {
        foreach ($row in $feature.commands) {
            $id="$($feature.id).$($row.id)"
            Assert-Core (!$ids[$id]) "unique route id $id"
            $ids[$id]=$true
            $route=$row.syntax
            $example=$row.example
            $family=($route -split ' ')[0]
            Assert-Core ($family -in $top -and ($example -split ' ')[0] -eq $family) "implemented family $route"
            if ($release.version -eq '5.10.1') {
                Assert-Core ($route -cin $fixture.reviewedAdditions -and $example.StartsWith(($route -split ' <')[0])) "reviewed task $route"
            } elseif ($release.version -eq '5.9.6' -and $family -eq 'pfw') {
                $entry=$allPreferences | Where-Object { $_.Syntax -ceq $route -or $_.Name -ceq $route } | Select-Object -First 1
                Assert-Core ($entry -and ($example -ceq $entry.Name -or $example.StartsWith($entry.Name+' '))) "implemented preference $route"
            } elseif ($release.version -eq '5.9.6' -and $family -eq 'pmx') {
                $entry=$pmx | Where-Object { $example -cin $_.Example }
                Assert-Core ($entry -and ($route -ceq $example -or ($entry.Syntax -join ' ').Contains($route))) "implemented resource form $route"
            } elseif ($release.version -eq '5.9.91' -and $family -eq 'pfw') {
                # module-help.ps1 checks the actual pages with a fully loaded profile.
                Assert-Core ($route -cmatch '^pfw help [a-z-]+ [a-z-]+$' -and $example -ceq $route -and
                    $feature.platform -ceq 'Both') "offline task example $route"
            } elseif ($family -eq 'pfw') {
                Assert-Core ($route -in (@('pfw')+$shortcuts)) "implemented shortcut $route"
                $expected=$route.Replace('<version>','5.9.1').Replace('[topic]','pfw')
                Assert-Core ($example -ceq $expected) "matching shortcut $route"
            } elseif ($family -eq 'pmx') {
                $base=$route -replace ' --explain$',''
                Assert-Core ($base -in $pmxRoutes) "implemented PMX route $base"
                $item=$pmx | Where-Object { "pmx $($_.Id)" -eq $base }
                Assert-Core ($example -in $item.Example -or ($example -eq $route -and
                    ($item.Syntax -join ' ').Contains(($base)) -and ($route -notmatch '--explain' -or
                    ($item.Syntax -join ' ').Contains('--explain')))) "matching PMX example $example"
            } else {
                Assert-Core ($example.StartsWith($family) -and ($route -in $top -or $route -in $fixture.reviewedAdditions)) "reviewed form $route"
            }
        }
    }
}
