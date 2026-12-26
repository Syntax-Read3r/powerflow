. (Join-Path $PSScriptRoot 'resource-pool-fixture.ps1')
$json = pmx tree -j 6>&1
$tree = $json | ConvertFrom-Json
Assert-PmxEqual $sample.expected.totals $tree.totals 'Workload totals'
Assert-PmxTest ($tree.coverage -eq 'complete' -and $tree.pools.Count -eq 7 -and $tree.guests.Count -eq 8 -and $tree.warnings.Count -eq 0) 'Wrong base tree'
Assert-PmxTest ($tree.guests[5].membership -ceq 'unassigned' -and $tree.guests[5].vmid -eq 205) 'Unassigned'
foreach ($pool in $tree.pools) {
    Assert-PmxTest ($pool.directGuestCount -eq $sample.expected.direct.($pool.poolId) -and $pool.subtreeGuestCount -eq $sample.expected.subtree.($pool.poolId)) "Wrong count $($pool.poolId)"
}
[Array]::Reverse($sample.poolList)
[Array]::Reverse($sample.vmList)
Assert-PmxEqual $json (pmx tree --json) 'Input order changed the tree'
$branch = pmx pool status Web -j | ConvertFrom-Json
Assert-PmxTest ($branch.totals.guests -eq 3 -and $branch.pools[0].directGuestCount -eq 1 -and $branch.pools.Count -eq 4) 'Parent totals'
$detailCmd='pvesh get /pools --poolid Web/Demo --output-format json'
$script:replyOverrides[$detailCmd] = ConvertTo-Json -InputObject $sample.poolDetailReplies[4] -Depth 6 -Compress
$detail = pmx pool status Web/Demo --json | ConvertFrom-Json
Assert-PmxTest ($detail.coverage -eq 'complete' -and $detail.directOtherMembers.storage -eq 1 -and $detail.guests[0].vmid -eq 204 -and $detail.guests[1].type -eq 'lxc') 'Direct storage or child LXC'
$script:config.Output='json'
$list = pmx pool list | ConvertFrom-Json
Assert-PmxTest ($list.guests -is [array] -and !$list.guests.Count -and $list.totals.guests -eq 8 -and $list.pools[6].poolId -ceq 'Web/Empty') 'List output'
$rendered = Get-PoolText { pmx tree -t }
Assert-PmxTest ($rendered -match 'lab-a' -and $rendered -match 'lab-b' -and ($rendered -split '\b204\b').Count -eq 2 -and $rendered -match '├── Web' -and $rendered -notmatch 'subtree') 'Owner or membership display'
Assert-PmxTest ((Get-PoolText { pmx tree -t --explain }) -match 'Web  \[1 direct / 3 subtree\]') 'Expanded counts'
Write-PmxTestPass 'PF54-015..018,025 base counts and order on a multi-node cluster'

Reset-PoolFixture empty
$single=pmx tree --json | ConvertFrom-Json
Assert-PmxTest ($single.pools -is [array] -and $single.pools.Count -eq 0 -and $single.guests -is [array] -and $single.guests[0].membership -eq 'unassigned') 'Empty pool list'
Reset-PoolFixture hidden-membership
$partial=pmx tree -j | ConvertFrom-Json
Assert-PmxTest ($partial.coverage -eq 'partial' -and $partial.guests[0].membership -eq 'unknown' -and $null -eq $partial.guests[0].poolId) 'Hidden pool mistaken for none'
Reset-PoolFixture missing-parent
Assert-PmxTest ((Get-PoolText {pmx tree}) -match 'Web \[unavailable\]' -and $script:calls.Count -eq 3) 'Missing ancestor'
Reset-PoolFixture case-boundary
$branch=pmx pool status Web -j | ConvertFrom-Json
Assert-PmxTest ($branch.selectionError -match 'Case conflict' -and !$branch.guests.Count) 'Case collision must stop'
$branch=pmx pool status Website -j | ConvertFrom-Json
Assert-PmxTest (($branch.pools.poolId -join ',') -ceq 'Website,Website/Demo') 'Distinct segment'
Assert-PmxTest (((pmx pool list -j | ConvertFrom-Json).pools.poolId -join ',') -ceq 'Web,Web/Demo,Website,Website/Demo,web') 'Ordinal order'
Reset-PoolFixture duplicate-id
$dupe=pmx tree -j | ConvertFrom-Json
Assert-PmxTest ($dupe.guests.Count -eq 1 -and $dupe.guests[0].membership -eq 'unknown' -and 'conflicting-guest-identity' -in $dupe.warnings) 'Duplicate double counted'
Reset-PoolFixture missing-status
$missing=(pmx tree -j | ConvertFrom-Json).guests[0]
Assert-PmxTest ($null -eq $missing.name -and $null -eq $missing.template -and $missing.status -eq 'unknown') 'Missing guest details fabricated'
Write-PmxTestPass 'PF54-019..024 empty and restricted inventories, synthetic ancestors, ordinal paths, duplicate and missing fields'

Reset-PoolFixture
$sample.vmList[0].name="private-$([char]27)[31m$([char]10)marker"
$sample.poolList[0] | Add-Member NoteProperty comment 'private-comment'
$script:connection.Transport='ssh'; $script:connection.Target='root@private.invalid'
foreach ($display in @((Get-PoolText {pmx tree}), (Get-PoolText {pmx pool status Web/Demo --show-native --explain}), (pmx tree -j --show-native --explain))) {
    Assert-PmxTest ($display -notmatch 'private-|private\.invalid|\x1b' -and $display -match '204' -and $display -match 'stopped') 'Hostile terminal text or hidden data leaked'
}
$script:calls.Clear()
Assert-PmxTest ((Get-PoolText {pmx pool status Unknown}) -match 'not found or not visible' -and $script:calls.Count -eq 3) 'Hidden path probed'
$script:replyOverrides[$detailCmd]='[{"poolid":"Web/Demo","members":[{"vmid":999,"type":"qemu","name":"private-hidden"},{"type":"network","name":"private-net"}]}]'
$output=pmx pool status Web/Demo -j
$partial=$output | ConvertFrom-Json
Assert-PmxTest ($partial.coverage -eq 'partial' -and $partial.directOtherMembers.other -eq 1 -and $output -notmatch '999|private-') 'Invisible members disclosed'
$script:replyOverrides['pvesh get /cluster/resources --type vm --output-format json']='null'
$list=pmx pool list -j | ConvertFrom-Json
Assert-PmxTest ($list.pools.Count -eq 7 -and $null -eq $list.totals.guests -and $null -eq $list.pools[0].directGuestCount) 'Unavailable counts shown as zero'
Reset-PoolFixture
$script:replyOverrides['pvesh get /pools --output-format json']='[{}'
$broken=pmx tree -j | ConvertFrom-Json
Assert-PmxTest ($broken.coverage -eq 'partial' -and $broken.guests.membership -notcontains 'unassigned') 'Malformed index'
Reset-PoolFixture
$script:replyOverrides['pvesh get /pools --output-format json']=@{code=1;error='permission denied private-error'}
$denied=Get-PoolText {pmx tree}
Assert-PmxTest ($denied -match 'Permission denied' -and $denied -match 'Membership unknown' -and $denied -notmatch 'private-error|No visible resource pools') 'Failed query reported as empty or leaked diagnostics'
Reset-PoolFixture
$sample.vmList[0].name='long-name-for-the-narrow-terminal-check'
$narrow=& { function Get-PmxTextWidth { 48 }; Get-PoolText {pmx tree} }
Assert-PmxTest ($narrow -match 'long-name-for-the-narrow-terminal-check' -and $narrow -match '@ lab-' -and
    !@($narrow -split '\r?\n' | Where-Object Length -gt 48).Count) 'Long guest should wrap with its owner'
Reset-PoolFixture
$sample.vmList=@(1000..1999 | ForEach-Object {[pscustomobject]@{vmid=$_;type='qemu';node='lab-a';pool='Web';template=0;status='running'}})
$big=pmx tree -j | ConvertFrom-Json
Assert-PmxTest ($script:calls.Count -eq 3 -and $big.guests.Count -eq 1000 -and $big.pools[3].directGuestCount -eq 1000) 'Large tree required extra probes or lost data'
Write-PmxTestPass 'PF54-026..030,034,069 plain text, redaction, partial visibility and two inventory reads for 1000 guests'
