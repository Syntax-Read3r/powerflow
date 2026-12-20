# All changes terminate at the in-memory process boundary in zfs-fixture.ps1.
. (Join-Path $PSScriptRoot 'zfs-fixture.ps1')
function Assert-ZfsNoChange {
    param([scriptblock]$Operation,[string]$Pattern)
    $output=Get-ZfsText $Operation
    Assert-PmxTest ($output -match $Pattern -and !$script:adds.Count -and !$script:events.Count -and !$script:locks) "Expected zero writes and $Pattern, got $($output.Substring([math]::Max(0,$output.Length-160)))"
}
function Approve-ZfsFixture {
    $script:enabled=$true
    Set-ZfsAnswers @((Get-PmxZfsConfirmation $script:record.Plan $script:id))
}
$interactive=$false
Assert-ZfsNoChange {pmx zfs plan labpool} 'interactive terminal'
$interactive=$true; $rootUser=$false
Assert-ZfsNoChange {pmx zfs plan labpool} 'local root'
Assert-ZfsNoChange {pmx zfs apply $id} 'local root'
$rootUser=$true
Set-ZfsAnswers @('','1','1','u','2','q')
Assert-ZfsNoChange {pmx zfs plan labpool} 'Cancelled'
Assert-PmxTest (!$previews.Count -and !$record) 'Incomplete selection created a plan'
Set-ZfsAnswers @('1','6','2','7','3','8','4','9','5','10','','n')
Assert-ZfsNoChange {pmx zfs plan labpool} 'Cancelled'
Assert-PmxTest ($previews.Count -eq 1 -and !$record) 'Declined preview was retained'
$null=New-ZfsSavedFixture
Assert-ZfsNoChange {pmx zfs apply $id} 'disabled'
Assert-ZfsNoChange {pmx zfs verify $id} 'Starting topology'
$enabled=$true
$interactive=$false
Assert-ZfsNoChange {pmx zfs apply $id} 'interactive'
$interactive=$true
$phrase=Get-PmxZfsConfirmation $record.Plan $id
Assert-PmxTest ($phrase -ceq "ADD labpool 5 MIRRORS $id DISPOSABLE BACKUP RESTORED") 'Incomplete confirmation'
foreach ($bad in @('','y',$phrase.ToLowerInvariant(),$phrase.Replace('5 MIRRORS','4 MIRRORS'),$phrase.Replace(' BACKUP RESTORED',''),"$phrase$([char]0x200b)")) {
    Set-ZfsAnswers @($bad)
    Assert-ZfsNoChange {pmx zfs apply $id} 'Cancelled'
}
$record.Plan.Created-=1000; $record.Plan.Expires-=1000
Assert-ZfsNoChange {pmx zfs apply $id} 'expired'
Assert-ZfsNoChange {pmx zfs verify $id} 'Starting topology'
Write-PmxTestPass 'ZFS plan, save refusal, redirected input, local root, production gate, exact consent and expiry'

$null=New-ZfsSavedFixture
Approve-ZfsFixture
$result=Get-ZfsText {pmx zfs apply $id}
Assert-PmxTest ($result -match 'Verified\.' -and $pool.Groups.Count -eq 8 -and $pool.Groups.Leaves.Count -eq 16) 'Verification failed'
Assert-PmxTest ($previews.Count -eq 2 -and $previews[0] -ceq $previews[1] -and $adds.Count -eq 1 -and $adds[0] -ceq $previews[0].Replace(' -nP ',' ') -and ($adds[0] -split ' mirror ').Count -eq 6) 'Wrong preview or command count'
Assert-PmxTest (($events -join ',') -ceq 'Attempted,Verified' -and !$locks) 'Missing durable attempt or lock leak'
[array]::Reverse($pool.Groups)
$record.Plan.Expires-=1000
$previous=$scans
foreach ($action in 'verify','apply') {
    $text=Get-ZfsText {pmx zfs $action $id}
    Assert-PmxTest ($text -match 'AlreadyApplied' -and $adds.Count -eq 1 -and $scans -eq $previous) 'Successful replay checked unused disks or submitted another add'
}
Write-PmxTestPass 'Two matching previews, one simulated add, exact original partitions and replay before unused checks'

foreach ($case in @(
    @{Hook={ $script:pool.Boot='different' }; Match='Boot'},
    @{Hook={ $script:pool.Guid='1234' }; Match='identity'},
    @{Hook={ $script:pool.Node='other' }; Match='identity'},
    @{Hook={ $script:pool.Groups[0].Ashift=13 }; Match='ashift'},
    @{Hook={ $script:pool.Groups[0].Leaves[1].Write='1' }; Match='Write errors'},
    @{Hook={ $script:media[0].Wwn='0x000000000000000f' }; Match='changed'},
    @{Hook={ $script:media[0].DiskSeq='987654' }; Match='changed'},
    @{Hook={ $script:media[0].Reasons=@('mounted') }; Match='mounted'},
    @{Hook={ $script:media[0].Eligible=$false }; Match='blocked'},
    @{Hook={ $script:preview='ambiguous' }; Match='preview'},
    @{Hook={ $script:record.Plan.Before.Guid='999' }; Match='Plan changed'},
    @{Hook={ $script:record.Attempted=$true }; Match='attempt was recorded'},
    @{Hook={ $script:pool.Groups+=$script:after.Groups[3] }; Match='Partial'},
    @{Hook={ $script:pool=Copy-ZfsFixture $script:after }; Match='AlreadyApplied'}
)) {
    $null=New-ZfsSavedFixture
    Approve-ZfsFixture
    $onLock=$case.Hook
    Assert-ZfsNoChange {pmx zfs apply $id} $case.Match
}
Write-PmxTestPass 'Locked recheck rejects concurrent plans, changed identities, hardware reuse, maintenance and preview drift'

foreach ($case in @(
    @{Commit={ throw 'lost reply' }; Match='Unverified'},
    @{Commit={ $script:pool=Copy-ZfsFixture $script:after; throw 'timeout' }; Match='Observed'},
    @{Commit={ $script:pool.Groups+=$script:after.Groups[3]; [pscustomobject]@{Success=$true} }; Match='Unverified'},
    @{Commit={ [pscustomobject]@{Success=$false} }; Match='Unverified'}
)) {
    $null=New-ZfsSavedFixture
    Approve-ZfsFixture
    $commit=$case.Commit
    $text=Get-ZfsText {pmx zfs apply $id}
    Assert-PmxTest ($text -match $case.Match -and $events[-1] -eq $case.Match -and $record.Attempted) 'Uncertain outcome incorrectly attributed'
    $null=Get-ZfsText {pmx zfs apply $id}
    $null=Get-ZfsText {pmx zfs verify $id}
    Assert-PmxTest ($adds.Count -eq 1 -and !$locks) 'Uncertain mutation retried or lock leaked'
}
$null=New-ZfsSavedFixture
Approve-ZfsFixture
function Write-ProxmoxZfsEvent { throw 'journal unavailable' }
Assert-ZfsNoChange {pmx zfs apply $id} 'journal unavailable'
Write-PmxTestPass 'ZFS lost replies, partial changes, process errors and attempt journal failure never cause automatic retries'
