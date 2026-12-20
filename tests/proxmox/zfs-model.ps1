# Public help and exact topology behaviour with the handoff's 3 + 5 synthetic mirrors.
. (Join-Path $PSScriptRoot 'zfs-fixture.ps1')
function Assert-ZfsBlocked {
    param([scriptblock]$Action,[string]$Message)
    $caught=$null
    try { $null=& $Action } catch { $caught=$_.Exception.Message }
    Assert-PmxTest ($caught -match $Message) "Expected $Message, got $caught"
}
$overview=Get-ZfsText { pmx help }
foreach ($verb in 'status','candidates','plan','apply','verify') {
    $topic=Get-ZfsText { pmx help zfs $verb }
    Assert-PmxTest ($overview.Contains("pmx zfs $verb") -and $topic.Contains('NATIVE') -and $topic.Contains('SAFETY')) "Missing $verb"
    foreach ($flag in '-h','--help','/?') {
        Assert-PmxEqual $topic (Get-ZfsText {pmx zfs $verb labpool $flag}) 'Inline help'
        Assert-PmxEqual $topic (Get-ZfsText {pmx $flag zfs $verb}) 'Leading help'
    }
}
Assert-PmxEqual (Get-ZfsText {pmx help zfs}) (Get-ZfsText {pmx zfs}) 'Family help'
foreach ($bad in 'status','status -f','status ../lab','status a/b','plan tank --yes','plan tank --force','plan tank --dry-run','apply ./plan','verify tool','delete tank','apply tank','status a b','status a;id') {
    $words=$bad.Split(' ')
    Assert-PmxTest ((Get-ZfsText { pmx zfs @words }) -match 'Expected one') "Accepted $bad"
}
Assert-PmxTest (!$reads -and !$scans -and !$previews.Count -and !$adds.Count) 'Help or invalid commands performed work'
Write-PmxTestPass 'ZFS family, five routes, all offline help forms and strict operands'

$status=Get-ZfsText { pmx zfs status labpool }
Assert-PmxTest ($status -match 'lab-node' -and $status -match 'mirror-2' -and $status -match 'pool free' -and $status -match 'SCRUB FINISHED' -and $status -match 'part3') 'Incomplete status'
$media[1].Reasons=@('mounted in another namespace')
$media[1].Eligible=$false
$candidates=Get-ZfsText {pmx zfs candidates labpool}
Assert-PmxTest ($candidates -match 'Blocked' -and $candidates -match 'mounted' -and $candidates -match '512/512' -and $candidates -match '1200243695616' -and $candidates -match 'unverified') 'Candidate evidence'
$media[1].Eligible=$true
$media[1].Reasons=@()
foreach ($variant in @(
    { $trial.Groups[0].Ashift=$null },{ $trial.Groups[1].Ashift=13 },
    { $trial.Groups[0].Type='raidz' },{ $trial.Groups[1].Leaves=$trial.Groups[1].Leaves[0..0] },
    { $trial.Groups[1].Leaves[1].Checksum='1' },{ $trial.Groups[1].State='DEGRADED' },
    { $trial.Groups[0].Leaves[0].State='OFFLINE' },{ $trial.DataErrors=$null },
    { $trial.Issues=@('active resilver') },{ $trial.Groups[0].Leaves[0].Parent=$null },
    { $trial.Groups[0].Leaves[1].Guid=$trial.Groups[0].Leaves[0].Guid }
)) {
    $trial=Copy-ZfsFixture $before
    & $variant
    Assert-ZfsBlocked {Assert-PmxZfsTopology $trial} 'ashift|mirror|errors|ONLINE|resilver|identity|parent'
}
foreach ($variant in @(
    { $selection[0].Right=$selection[0].Left },{ $selection[0].Right=$null },
    { $selection[1].Left.Wwn=$selection[1].Right.Wwn },{ $selection[1].Left.ReadOnly=$true },
    { $selection[1].Left.Physical=8192 },{ $selection[0].Left.Size=512 },
    { $selection[1].Left.Serial='changed' },{ $selection[0].Right.MajorMinor='8:1' }
)) {
    $selection=Copy-ZfsFixture $pairs
    & $variant
    Assert-ZfsBlocked {Assert-PmxZfsSelection $before $selection $media} 'Duplicate|identity|changed|unavailable'
}
Assert-ZfsBlocked {Assert-PmxZfsSelection $before @() $media} 'complete pair'
$media[0].Physical=8192
Assert-ZfsBlocked {Assert-PmxZfsSelection $before $pairs $media} 'incompatible'
$media[0].Physical=4096
Assert-ZfsBlocked {Assert-PmxZfsSelection $before $pairs $media} 'incompatible'
Write-PmxTestPass 'ZFS status, candidates, health, identities, two-disk partners, alignment and geometry'

$planning=New-ZfsSavedFixture
$intent=$record.Plan
Assert-PmxTest ($planning -match '8 mirrors, 16 disks' -and $planning -match 'disposable' -and $planning -match 'backup' -and $planning -match 'not become bootable') 'Missing expansion or boot warning'
Assert-PmxTest ($intent.Before.Guid -is [string] -and $intent.Before.Guid -ceq '18014398509481931234' -and $intent.Pairs.Count -eq 5) 'Plan identity lost'
Assert-PmxTest ((Get-PmxZfsPlanState $intent $before) -eq 'Starting') 'Missing original topology'
$after.Free-=12345; $after.Allocated+=12345
[array]::Reverse($after.Groups)
foreach ($group in $after.Groups) { [array]::Reverse($group.Leaves) }
Assert-PmxTest ((Get-PmxZfsPlanState $intent $after) -eq 'AlreadyApplied') 'Reordered rows or allocation change rejected'
$rendered=Get-ZfsText {Write-PmxZfsStatus $after}
Assert-PmxTest ($rendered -match '7[.,]06 TiB' -and $rendered -match '7[.,]03 TiB' -and $rendered -match '26[.,]7 GiB') 'Rounded expansion capacity'
Assert-PmxTest ($rendered -match '(?m)^  mirror-0' -and $rendered -match '(?m)^    /dev/') 'Lost tree indentation'
Assert-ZfsBlocked { Assert-PmxZfsPreview $intent "$preview$([char]27)" } 'preview'
foreach ($variant in @(
    { $trial.Groups[0].Leaves[0],$trial.Groups[1].Leaves[0]=$trial.Groups[1].Leaves[0],$trial.Groups[0].Leaves[0] },
    { $trial.Groups[7].Leaves[0].PartUuid='aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa' },
    { $trial.Groups[6].Leaves[1].Partition='1' },
    { $trial.Groups[0].Leaves[0].Parent=$null },
    { $trial.Groups[2].Leaves[0].Partition=2 },
    { $trial.Groups=$trial.Groups[1..7] },
    { $trial.Size=$before.Size; $trial.Free=$trial.Size-$trial.Allocated },
    { $trial.Node='other' },{ $trial.Machine='b'*32 },{ $trial.Boot='other' },{ $trial.Guid='888' }
)) {
    $trial=Copy-ZfsFixture $after
    & $variant
    Assert-ZfsBlocked {Get-PmxZfsPlanState $intent $trial} 'split|partition|parent|addition|capacity|identity'
}
foreach ($bad in @($preview.Replace($media[0].Id,$media[1].Id),$preview.Replace('mirror-1','mirror-8'),$preview.Replace('labpool','different'),$preview.Trim().Substring(0,450),"$preview extra")) {
    Assert-ZfsBlocked {Assert-PmxZfsPreview $intent $bad} 'preview'
}
Assert-PmxTest (!$adds.Count) 'A read or preview wrote to ZFS'
Write-PmxTestPass 'ZFS five exact pairs, shuffled replay, original partitions, missing parents, exchanged partners and partial additions'
