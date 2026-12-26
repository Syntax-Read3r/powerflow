param([string]$Captures)
. "$PSScriptRoot/test-helpers.ps1"
$repo=(Resolve-Path "$PSScriptRoot/../..").Path
foreach ($part in 'shared','host') { . "$repo/components/proxmox/$part.ps1" }
$fixture=Get-Content "$PSScriptRoot/fixtures/resource-readings.json" -Raw | ConvertFrom-Json
$calls=[Collections.Generic.List[string]]::new()
function Get-PmxManagementSession { [pscustomobject]@{Success=$true;Node='demo-node';Config=@{Output='table'}} }
function Read-Host { throw 'Unexpected prompt' }
function Invoke-ProxmoxManagementQuery {
    param($Operation,$Parameters,$Connection)
    $calls.Add($Operation)
    switch ($Operation) {
        'node-status' { [pscustomobject]@{Success=$true;Data=$fixture.node} }
        'storage-list' { [pscustomobject]@{Success=$true;Data=$fixture.storage} }
        'vm-list' {
            @{Success=$true;Data=@(
                @{type='qemu';vmid=123;name=('demo-'+'a'*44+'-tail');node='demo-node';status='running';maxcpu=2;maxmem=2GB}
                @{type='qemu';vmid=900;name='demo-template';node='demo-node';template=1;status='stopped'}
                @{type='lxc';vmid=456;name='other-kind';status='running'}
            )}
        }
        default { throw "Unexpected request $Operation" }
    }
}
function Get-ReadingText([scriptblock]$Show) {
    # Keep information records separate from success output.
    $results=@(& $Show 6>&1)
    foreach ($item in $results) { if ($item -isnot [Management.Automation.InformationRecord]) { throw "Unexpected output $item" } }
    ($results | ForEach-Object { "$_" }) -join "`n"
}
function Get-PmxTextWidth { $script:columns }
foreach ($script:columns in 40,60,80,120) {
    $calls.Clear()
    $view=Get-ReadingText { Show-PmxManagedNodeStatus }
    $inventory=Get-ReadingText { Show-PmxManagedStorage }
    Assert-PmxEqual @('node-status','storage-list') $calls.ToArray() 'One request each'
    foreach ($sample in 'demo-node','demo-build','7.0.12-1-pve','5d 19h','0.0%','16','34.5 GiB','124.4 GiB','27.7%','3.9 GiB','6.9 TiB','0.06%','pmx storage list','Available','Total','Used') {
        Assert-PmxTest ($view.Contains($sample)) "Missing $sample at $columns`n$view"
    }
    foreach ($sample in 'image-a','image-b','4.50 GiB','38.04 GiB','0.06%','0.54%','6.89 TiB','6.93 TiB','active') {
        Assert-PmxTest ($inventory.Contains($sample)) "Missing $sample at $columns`n$inventory"
    }
    foreach ($line in ($view+"`n"+$inventory) -split "`n") {
        Assert-PmxTest ((Get-PFCells $line) -le $columns) "Overflow at $columns [$line]"
    }
    if ($Captures) { Set-Content -LiteralPath "$Captures/$columns.txt" -Value "$view`n$inventory" }
}
$fixture.node=[pscustomobject]@{memory=[pscustomobject]@{total=8GB;free=2GB};rootfs=$fixture.reserved}
$fixture.storage=$fixture.partial
$text=Get-ReadingText { Show-PmxManagedNodeStatus }
Assert-PmxTest ($text -match '48 GiB' -and $text -match '18.8%' -and $text -notmatch '52 GiB|0m|0\.0%|0 B' -and $text -match 'Free.+2 GiB' -and $text -match 'Unknown') "Missing fields or reserved space`n$text"
$text=Get-ReadingText { Show-PmxManagedStorage }
Assert-PmxTest ($text -match 'inactive' -and $text -match '0 B' -and $text -notmatch '60(\.00)? GiB|\bactive\b' -and $text -match '40.0%') "Unknown availability and inactive`n$text"
Write-PmxTestPass 'Resource readings, query counts and measured zero'

$fixture=Get-Content "$PSScriptRoot/fixtures/resource-readings.json" -Raw | ConvertFrom-Json
foreach ($i in 0,1) {
    foreach ($key in 'total','used','avail') {
        Assert-PmxEqual $fixture.storage[$i].$key (ConvertTo-PmxReading $fixture.kib[$i].$key KiB) "KiB conversion for $key"
    }
}
foreach ($bad in -1,'','NaN','1e30','2.4','9223372036854775808',$true,@(123)) {
    Assert-PmxTest ($null -eq (ConvertTo-PmxReading $bad)) 'Invalid reading became a number'
}
Assert-PmxTest ($null -eq (ConvertTo-PmxReading '9007199254740992' KiB)) 'KiB overflow'
foreach ($sample in @(
    @(@{active=1;enabled=0},'disabled'), @(@{active=0;status='available'},'Unknown (conflict)'),
    @(@{status='offline'},'offline'), @(@{enabled=1},'Unknown'), @(@{active=0},'inactive'),
    @(@{active=1;status='inactive'},'Unknown (conflict)'), @(@{active='bad'},'Unknown (invalid state)')
)) { Assert-PmxEqual $sample[1] (Get-PmxStorageState $sample[0]) 'Storage evidence' }
foreach ($case in @(@{used=9;total=8},@{used=2;total=3;avail=2},@{used=0;total=0},@{used=-1;total=12},@{used=2;total='oops'})) {
    Assert-PmxEqual 'Unknown' (Get-PmxCapacityReading $case).Percent 'Invalid ratio'
}

function Register-PFCommand { }
. "$repo/components/proxmox/vm-read.ps1"
. "$repo/components/proxmox/command.ps1"
function Test-ProxmoxSupport { $false }
foreach ($script:columns in 40,120) {
    $calls.Clear()
    foreach ($route in { pmx },{ pmx status },{ pmx node },{ pmx node status }) {
        Assert-PmxTest ((Get-ReadingText $route) -match '27.7%') "Managed route $route"
    }
    foreach ($route in { pmx storage },{ pmx storage list }) {
        Assert-PmxTest ((Get-ReadingText $route) -match '38.04 GiB') "Storage route $route"
    }
    foreach ($route in { pmx list },{ pmx vm list }) {
        $text=Get-ReadingText $route
        Assert-PmxTest ($text -match '1 running of 1' -and $text -match 'demo-template' -and $text -match '-tail' -and
            $text -match '123' -and $text -match '900' -and $text -notmatch 'other-kind') "Guest route $route`n$text"
        foreach ($line in $text -split "`n") { Assert-PmxTest ((Get-PFCells $line) -le $columns) "Guest width [$line]" }
    }
    Assert-PmxEqual (@('node-status')*4+@('storage-list')*2+@('vm-list')*2) $calls.ToArray() 'Managed routing read budget'
}

# Run the actual local adapter against a synthetic pvesh executable boundary.
. "$repo/platform/linux/adapters/proxmox.ps1"
function Test-ProxmoxSupport { $true }
$replies=@{
    '/cluster/status'='[{"type":"node","local":1,"name":"demo-node"},{"type":"cluster","name":"lab","quorate":"0"}]'
    '/nodes/localhost/status'=($fixture.node|ConvertTo-Json -Compress)
    '/nodes/localhost/storage'=($fixture.storage|ConvertTo-Json -Compress)
    '/nodes/localhost/disks/zfs'='[{"name":"lab-pool","health":"ONLINE","size":10737418240,"alloc":1073741824,"frag":0}]'
    '/cluster/resources'='[{"vmid":123,"type":"qemu","name":"sample","status":"running","mem":0,"maxmem":1073741824}]'
}
function pvesh {
    $path=$args[1]
    if (!$replies.ContainsKey($path)) { throw "Unexpected local query $path" }
    $calls.Add($path)
    $global:LASTEXITCODE=0
    if ($replies[$path] -eq 'denied') { $global:LASTEXITCODE=13; return }
    $replies[$path]
}
function hostname { throw 'Unexpected fallback' }
function zpool { throw 'Unexpected native query' }
$calls.Clear()
$text=Get-ReadingText { pmx }
Assert-PmxTest ($text -match 'NO QUORUM' -and $text -match '1 running of 1' -and $text -match '2 active of 2' -and
    $text -match '1 pool.s. online' -and $text -match '34.5 GiB' -and $text -match 'Load average') "Local sources`n$text"
Assert-PmxEqual 5 $calls.Count 'One local read per resource and one cluster read'
$text=Get-ReadingText { pmx pools }
Assert-PmxEqual $text (Get-ReadingText { pmx storage }) 'Bare local storage includes physical pools'
Assert-PmxTest ($text -match 'Physical ZFS pools' -and $text -match 'lab-pool.*Unknown' -and $text -notmatch '\b9 GiB') 'ZFS free invented'
$text=Get-ReadingText { pmx guest sample }
Assert-PmxTest ($text -match 'Memory used +0 B' -and $text -match 'Memory limit +1 GiB' -and $text -match 'Disk used +Unknown') 'Guest limit and usage'
$replies['/cluster/resources']='denied'
$replies['/nodes/localhost/storage']=' '
$replies['/nodes/localhost/disks/zfs']='[]'
$text=Get-ReadingText { Show-PmxDashboard }
Assert-PmxTest ($text -match 'Guests +Unknown' -and $text -match 'Storage +Unknown' -and $text -match 'No pools' -and $text -notmatch 'running of|active of') 'Failed inventory was counted'
$replies['/cluster/resources']='[]'
Assert-PmxTest ((Get-ReadingText { Show-PmxGuests }) -match '0 running of 0') 'Empty guest array'
$replies['/cluster/resources']='[null,{"vmid":123,"name":"valid","type":"lxc","status":"running"}]'
$text=Get-ReadingText { Show-PmxGuests }
Assert-PmxTest ($text -match 'Incomplete' -and $text -match 'valid' -and $text -notmatch 'running of|0 CT') 'Partial inventory'
$global:LASTEXITCODE=0
Write-PmxTestPass 'Storage state, KiB parity, local adapter, failed, empty and incomplete inventories'
