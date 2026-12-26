param([string]$EvidencePath,[switch]$ReadsOnly)
. (Join-Path $PSScriptRoot 'resource-pool-fixture.ps1')
$sample.poolList=@('Business','Business/Blue-Team','Business/Green-Team','Labs','Labs/Empty-A','Labs/Empty-B','Library','Tools','Work' | ForEach-Object { [pscustomobject]@{poolid=$_} })
$number=300
$sample.vmList=@(foreach ($path in 'Business/Blue-Team','Business/Green-Team','Labs','Tools','Work','Library','Library') {
    $number++
    [pscustomobject]@{vmid=$number;type='qemu';name="demo-$number";pool=$path;node='lab-a';status='stopped';template=[int]($number -gt 305)}
})
$tree=pmx tree -j | ConvertFrom-Json
$human=Get-PoolText {pmx tree}
$parent=Get-PoolText {pmx pool status Business}
$list=pmx pool list -j | ConvertFrom-Json
Assert-PmxTest ($tree.pools.Count -eq 9 -and $tree.totals.templates -eq 2 -and $tree.totals.stopped -eq 5 -and ($tree.guests.vmid -join ',') -eq '301,302,303,304,305,306,307') 'E1 first run'
Assert-PmxTest ($parent -match '0 direct / 2 subtree' -and $parent -match 'Blue-Team' -and $parent -match 'Green-Team') 'E2 parent'
foreach ($empty in 'Empty-A','Empty-B') {
    $status=pmx pool status "Labs/$empty" -j | ConvertFrom-Json
    Assert-PmxTest ($human.Contains($empty) -and "Labs/$empty" -cin $list.pools.poolId -and !$status.guests.Count -and $status.pools.Count -eq 1 -and $status.totals.guests -eq 0) 'E3 empty group'
}
$templates = pmx pool status Library -j | ConvertFrom-Json
Assert-PmxTest ($templates.totals.templates -eq 2 -and ($templates.guests.vmid -join ',') -eq '306,307' -and (pmx pool status Business/Blue-Team -j | ConvertFrom-Json).guests[0].vmid -eq 301) 'E4 exact identity'
Assert-PmxTest ((pmx pool status Business/Green-Team -j | ConvertFrom-Json).guests[0].vmid -eq 302 -and (pmx pool status Business/green-Team -j | ConvertFrom-Json).guests[0].vmid -eq 302) 'E4 case-insensitive lookup with stored spelling'
if (!$ReadsOnly) {
    . (Join-Path $root 'components/proxmox/resource-pool-change.ps1')
    function Write-PmxAuditRecord {}
    $exists=Get-PoolText {pmx pool create Business/Green-Team}
    $same=Get-PoolText {pmx pool move 301 Business/Blue-Team}
    $preview=Get-PoolText {pmx pool move 301 Business/Green-Team --dry-run}
    Assert-PmxTest ($exists -match 'already exists' -and $same -match 'already a member' -and $preview -match 'permissions' -and $preview -match 'backup' -and $preview -match 'transfer') 'E5 repeat and preview'
    if ($EvidencePath) { Add-Content -LiteralPath $EvidencePath -Value @('','SIMULATED EXISTING INSTALLATION','pmx tree',$human,'','pmx pool status Business',$parent,'','pmx pool move 301 Business/Green-Team --dry-run',$preview) }
}
$sample.vmList[0].pool='Tools'
$fresh=pmx tree -j | ConvertFrom-Json
Assert-PmxTest (($fresh.pools | Where-Object poolId -CEQ 'Business/Blue-Team').directGuestCount -eq 0 -and $fresh.guests[0].poolId -ceq 'Tools' -and !$script:writes.Count) 'E6 external change'
if ($ReadsOnly) {Write-PmxTestPass 'E1..E4 and E6 existing inventory before changes'} else {Write-PmxTestPass 'E1..E6 existing installation, safe repeats and external changes'}
