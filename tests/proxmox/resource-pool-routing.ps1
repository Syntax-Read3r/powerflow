. (Join-Path $PSScriptRoot 'resource-pool-fixture.ps1')
$script:forbid=$true
function Write-PmxAuditRecord { throw 'Unexpected audit' }
function Invoke-ProxmoxManagementChange { throw 'Unexpected proposal or change' }
function Invoke-PmxGuestSsh { throw 'Unexpected guest access' }
$overview = Get-PoolText { pmx help }
foreach ($form in Import-Csv (Join-Path $fixtureDir 'expected-help.csv')) {
    Assert-PmxTest ($overview.Contains($form.Syntax)) "Missing overview $($form.Syntax)"
    $topic = $form.Topic.Split(' ') | Select-Object -Skip 1
    $expected = Get-PoolText { pmx @topic }
    foreach ($label in 'PURPOSE','SYNTAX','EXAMPLE','NATIVE','SAFETY') {
        Assert-PmxTest ($expected.Contains($label)) "$label missing in $($form.Topic)"
    }
    foreach ($flag in '-h','--help','/?') {
        $with = @($form.InlineHelp.Split(' ') | Select-Object -Skip 1)
        $with[-1]=$flag
        $without = @($form.Topic.Split(' ') | Select-Object -Skip 2) + $flag
        $first = @($flag) + @($with | Select-Object -SkipLast 1)
        foreach ($tokens in $with,$without,$first) {
            Assert-PmxEqual $expected (Get-PoolText { pmx @tokens }) "Mismatched help $tokens"
        }
    }
}
Assert-PmxTest ($overview -match 'storage/ZFS' -and (Get-PoolText { pmx pool }) -ceq (Get-PoolText { pmx help pool })) 'Lost pool family distinction'
Assert-PmxEqual (Get-PoolText {pmx help vm rename}) (Get-PoolText {pmx vm rename 204 demo-two --help}) 'Rename topic'
Assert-PmxTest (!$script:calls.Count) 'Help reached the adapter'
Write-PmxTestPass 'PF54-001..004,009 offline catalog, flags, family and unchanged rename'

function Test-ProxmoxSupport { $true }
function Show-PmxPools { 'storage-zfs' }
function Show-PmxManagedStorage { 'vm-storage' }
Assert-PmxTest ((pmx pools) -eq 'storage-zfs' -and (pmx storage) -eq 'storage-zfs' -and (pmx storage list) -eq 'vm-storage') 'Storage route changed'
foreach ($bad in 'pool list --json -j','tree -j -t','pool move 204','pool delete Web','pool move 204 Development --force','pool create Demo --yes','pool create Web -j','pool move 204 205 Web','pool status','pool move 204,205 Web','pool create Web/9demo','pool move -1 Web','tree -J','pool list --dry-run') {
    $tokens=$bad.Split(' ')
    Assert-PmxTest ((Get-PoolText { pmx @tokens }) -match 'Usage|Invalid|Use one|Unknown pool action') "Invalid route accepted $bad"
}
foreach ($id in @('A/B/C/D','/A','A//B','A/','.','..','A/../B','A%2FB','A\B','A B','A|id','A/-b','--force',"A$([char]10)","A$([char]0x200B)","A$([char]0x202e)")) {
    Assert-PmxTest (!(Test-PmxPoolId $id)) 'Unsafe pool path'
    pmx pool status $id 6>$null
}
foreach ($id in 'Web/Demo/QA','Future-Apps/Test_2','Root/New.2') { Assert-PmxTest (Test-PmxPoolId $id -New) "Rejected $id" }
Assert-PmxTest (!$script:calls.Count) 'Invalid request reached adapter'
$script:forbid=$false
$legacy = pmx list --json
$canonical = pmx vm list --json
Assert-PmxTest ($legacy -ceq $canonical -and $legacy -notmatch 'qa-worker|poolId|membership' -and $legacy -match 'demo-stage') 'Legacy VM JSON changed'
Write-PmxTestPass 'PF54-005..007,010..014,038..040 compatibility, strict pool paths and rejection before discovery'
