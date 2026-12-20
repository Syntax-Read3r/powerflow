param([string]$EvidencePath)
. (Join-Path $PSScriptRoot 'resource-pool-fixture.ps1')
function Get-PmxIdRegisters { throw 'Tree opened the register' }
function lsd { throw 'Tree invoked lsd' }
function Get-PmxTextWidth { 92 }
$script:plainStyle=Get-PmxTreeStyle
function Get-PmxTreeStyle { @{More='├── ';Last='└── ';Guide='│   ';Tree='';Folder='';Icons=$false;Box=$true;Color=$false} }
function Save-TreeCapture {
    param($Name,$Text)
    if ($EvidencePath) { Set-Content -LiteralPath (Join-Path $EvidencePath $Name) -Value $Text }
}
function New-TreeGuest {
    param($Id,$Name,$Pool,$State='running',$Kind='qemu',[int]$Template=0)
    [pscustomobject]@{vmid=$Id;name=$Name;pool=$Pool;status=$State;node='lab-a';type=$Kind;template=$Template}
}
$sample.poolList=@('Development','Infrastructure','Templates','Web','Web/Example','Web/Future' | ForEach-Object { @{poolid=$_} })
$sample.vmList=@(
    New-TreeGuest 401 lab-box Development stopped
    New-TreeGuest 1101 resolver Infrastructure
    New-TreeGuest 1102 metrics Infrastructure running lxc
    New-TreeGuest 9101 base-image Templates stopped qemu 1
    New-TreeGuest 4101 example-api Web/Example
    New-TreeGuest 4102 example-worker Web/Example stopped
)
$wide=Get-PoolText { pmx tree }
if ([Console]::IsOutputRedirected) {
    Assert-PmxTest (!$plainStyle.Icons -and !$plainStyle.Color -and !$plainStyle.Tree) 'Decorated redirected output'
}
$styled=& {
    function Get-PmxTreeStyle { @{More='├── ';Last='└── ';Guide='│   ';Tree='🌳  ';Folder="$([char]0xf115)  ";Icons=$true;Box=$true;Color=$true} }
    Get-PoolText { pmx tree }
}
Assert-PmxTest ($styled.Contains([char]0xf115) -and $styled.Contains([char]0xf108) -and $styled.Contains([char]0xf1b2) -and
    $styled.Contains([char]0xf5fd) -and $styled.Contains('◆ template')) 'Interactive glyphs'
$ascii=& {
    function Get-PmxTreeStyle { @{More='|-- ';Last='\-- ';Guide='|   ';Tree='';Folder='';Icons=$false;Box=$false;Color=$false} }
    Get-PoolText { pmx tree }
}
Assert-PmxTest ($ascii -notmatch '[^\x00-\x7f]' -and $ascii.Contains('|-- Development')) 'ASCII fallback'
Save-TreeCapture 'tree-wide.txt' $wide
$expected=@'
lab-a  ·  Resource pools  ·  complete
├── Development
│   └── VM  401  lab-box  ○ stopped
├── Infrastructure
│   ├── VM  1101  resolver  ● running
│   └── CT  1102  metrics  ● running
├── Templates
│   └── VM  9101  base-image  ◆ template
└── Web
    ├── Example
    │   ├── VM  4101  example-api  ● running
    │   └── VM  4102  example-worker  ○ stopped
    └── Future  empty

6 guests  ·  3 running  ·  2 stopped  ·  1 template
'@
Assert-PmxEqual ($expected -replace ' +',' ' -replace '\r','') ($wide -replace ' +',' ' -replace '\r','') 'Reference tree'
$columns=@($wide -split '\r?\n' | Where-Object { $_ -match '[●○◆]' } | ForEach-Object { $_.IndexOfAny([char[]]'●○◆') } | Sort-Object -Unique)
Assert-PmxTest ($columns.Count -eq 1 -and $wide.Contains('VM   401') -and $calls.Count -eq 9) 'ID, status alignment or extra inventory calls'
$sample.poolList+=@(@{poolid='Web/Next'},@{poolid='Web/Lab'})
$sample.vmList+=@((New-TreeGuest 4103 test Web/Lab stopped),(New-TreeGuest 4104 demo Web/Lab),(New-TreeGuest 4105 dev Web/Lab stopped))
$second=Get-PoolText { pmx tree }
Assert-PmxTest ($second -match '9 guests  ·  4 running  ·  4 stopped  ·  1 template' -and ($second -split '  empty').Count -eq 3) 'Second tree workload totals'
$sample.vmList[1].status='paused'
# The privacy filter intentionally omits non-DNS guest names in the public model.
# Exercise Unicode display cells at the renderer boundary without broadening it.
$unicode=pmx tree -j | ConvertFrom-Json
$unicode.guests[0].name='東京-long-guest-name-for-narrow-view'
$narrow=& { function Get-PmxTextWidth { 36 }; Get-PoolText { Write-PmxPoolTree $unicode } }
Save-TreeCapture 'tree-narrow.txt' $narrow
Assert-PmxTest ($narrow -match '東京-long' -and $narrow -match 'paused' -and $narrow -notmatch '[\x1b\ue000-\uf8ff]' -and
    !@($narrow -split '\r?\n' | Where-Object { (Get-PmxCells $_) -gt 36 }).Count -and
    (Get-PmxCells "東京e$([char]0x301)") -eq 5) 'Cell wrapping or plain text'
Write-PmxTestPass 'T01, T03 reference branches, 6 and 9 guests, empty leaves, Unicode and narrow layout'

foreach ($case in 'base','hidden-membership','missing-parent') {
    if ($case -eq 'base') { Reset-PoolFixture } else { Reset-PoolFixture $case }
    foreach ($extra in '','-full') {
        $expectedJson=(Get-Content (Join-Path $fixtureDir "$case$extra.json") -Raw).TrimEnd() -replace '\r',''
        $options=@(if ($extra) { '--show-native'; '--explain' })
        foreach ($flag in '-j','--json') {
            $calls.Clear()
            $actual=pmx tree $flag @options
            Assert-PmxEqual $expectedJson ($actual -replace '\r','') "Schema v1 drift $case $extra $flag"
            Assert-PmxTest ($calls.Count -eq 3) 'JSON query count changed'
            if (!$extra) { Save-TreeCapture "tree-$case.json" $actual }
        }
    }
    $calls.Clear()
    $config.Output='json'
    $table=Get-PoolText { pmx tree --table --explain --show-native }
    Assert-PmxTest ($calls.Count -eq 3 -and ($table -split 'pvesh get /pools').Count -eq 2 -and
        ($table -split 'pvesh get /cluster/resources').Count -eq 2 -and $table -match 'raw state' -and $table -match 'owner lab-') 'Native, explanatory or table options'
    if ($case -eq 'hidden-membership') {
        $partial=Get-PoolText { pmx tree -t }
        Save-TreeCapture 'tree-partial.txt' $partial
        Assert-PmxTest ($partial -match 'Membership unknown' -and $partial -match 'Observed  1 guest' -and $partial -match 'Warning:') 'Partial tree'
    }
}
Reset-PoolFixture
$replyOverrides['pvesh get /pools --output-format json']='null'
$replyOverrides['pvesh get /cluster/resources --type vm --output-format json']='null'
$unavailable=Get-PoolText { pmx tree }
Assert-PmxTest ($unavailable -match 'unavailable' -and $unavailable -match 'counts unknown' -and $unavailable -notmatch '0 guests') 'Unavailable totals'
Reset-PoolFixture
$sample.poolList+=@(@{poolid='Media/Demo'},@{poolid='Media/demo'})
$sample.vmList+=@((New-TreeGuest 870 repeat Media/Demo),(New-TreeGuest 871 distinct Media/demo))
$sample.vmList[0].node=$null
$mixed=Get-PoolText { pmx tree }
Assert-PmxTest ($mixed -match 'unknown owner' -and ($mixed -csplit '── Demo').Count -eq 3 -and
    $mixed -cmatch '── demo' -and ($mixed -split '\b870\b').Count -eq 2 -and $mixed -match 'Unassigned') 'Ordinal identity and unknown owner'
Reset-PoolFixture
$sample.vmList=@(1000..1999 | ForEach-Object { New-TreeGuest $_ "demo-$_" Web })
$big=Get-PoolText { pmx tree }
Assert-PmxTest ($calls.Count -eq 3 -and ($big -split 'demo-').Count -eq 1001 -and $big -match '1000 guests') 'Large tree'
Write-PmxTestPass 'T02-T04 original JSON, explanations, native calls, ordinal groups, missing owners and 1000 guests'

. (Join-Path $PSScriptRoot 'id-fixture.ps1')
try {
    $script:EvidencePath=''
    $before=Get-PoolText { pmx tree }
    Invoke-IdDialog { pmx id add 200-299 Private/Example --register Local } @('n','','','','y','n')
    Assert-PmxTest ((pmx id -j | ConvertFrom-Json).ranges.Count -eq 1) 'Register fixture not saved'
    function Get-PmxIdRegisters { throw 'Tree consulted private planning records' }
    Assert-PmxEqual $before (Get-PoolText { pmx tree }) 'Private data changed tree output'
    Write-PmxTestPass 'T05 independent register and pool tree'
} finally { Remove-IdFixture }
