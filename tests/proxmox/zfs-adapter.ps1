# Only synthetic native replies. Filesystem checks use a private temporary directory.
. (Join-Path $PSScriptRoot 'zfs-fixture.ps1')
$null=New-ZfsSavedFixture
$proposed=$record.Plan
$tokens=@(Get-PmxZfsAddArguments $proposed -Preview)
function Assert-ZfsRefused {
    param([scriptblock]$Call,[string]$Label)
    $refused=$false
    try { $null=& $Call } catch { $refused=$true }
    Assert-PmxTest $refused "Accepted $Label"
}
. (Join-Path $repo 'platform/windows/adapters/proxmox-zfs.ps1')
Assert-ZfsRefused {Get-ProxmoxZfsContext} 'Windows management session'
Assert-ZfsRefused {Invoke-ProxmoxZfsAdd $tokens} 'Windows write'
Assert-PmxTest (!(Test-ProxmoxZfsApplyEnabled)) 'Windows write enabled'
. (Join-Path $repo 'platform/linux/adapters/proxmox.ps1')
. (Join-Path $repo 'platform/linux/adapters/proxmox-zfs.ps1')
. (Join-Path $repo 'platform/linux/adapters/proxmox-zfs-store.ps1')
Assert-ZfsRefused {Invoke-ProxmoxZfsAdd $tokens} 'Linux write'
Assert-PmxTest (!(Test-ProxmoxZfsApplyEnabled)) 'Linux write enabled'
function Get-ProxmoxZfsContext { [pscustomobject]@{ Root=$true } }

if ($IsLinux -and (Get-Content /proc/self/status | Where-Object { $_ -match '^Uid:\s+0\s+0\s' })) {
    $script:privateRoot=Join-Path ([IO.Path]::GetTempPath()) ("pf-zfs-test-"+[guid]::NewGuid().ToString('N'))
    function Get-PmxZfsRecordRoot { $script:privateRoot }
    try {
        $saved=Save-ProxmoxZfsPlan $proposed
        $loaded=Read-ProxmoxZfsPlan $saved
        Assert-PmxTest ($saved.Length -eq 64 -and !$loaded.Attempted -and $loaded.Plan.Pairs.Count -eq 5) 'Plan reopen'
        Assert-PmxTest ((Get-PmxZfsPlanState $loaded.Plan $after) -ceq 'AlreadyApplied') 'Reopened plan verification'
        Assert-PmxTest ([int][IO.File]::GetUnixFileMode($privateRoot) -eq 448 -and [int][IO.File]::GetUnixFileMode("$privateRoot/$saved.json") -eq 384) 'Plan permissions'
        Write-ProxmoxZfsEvent $saved Attempted
        Assert-ZfsRefused { Write-ProxmoxZfsEvent $saved Attempted } 'second attempt marker'
        Assert-PmxTest ((Read-ProxmoxZfsPlan $saved).Attempted) 'Attempt marker disappeared'
        [IO.File]::AppendAllText("$privateRoot/$saved.json",' ')
        Assert-ZfsRefused {Read-ProxmoxZfsPlan $saved} 'changed plan'
        Assert-ZfsRefused {Read-ProxmoxZfsPlan '../etc'} 'plan path'
        Write-PmxTestPass 'Linux temporary 0700/0600 store, durable create-once attempt, reload and tamper refusal'
    } finally {
        if ($privateRoot -like '*pf-zfs-test-*' -and [IO.Directory]::Exists($privateRoot)) {
            foreach ($suffix in 'json','attempt') { [IO.File]::Delete("$privateRoot/$saved.$suffix") }
            [IO.Directory]::Delete($privateRoot)
        }
    }
}

# Keep the real adapter functions, but supply only synthetic device probe data.
& {
    $first=$media[0]
    $part=[pscustomobject]@{path='/dev/fake1p1';type='part';pkname=$first.Path;'maj:min'='8:50';fstype='zfs_member';partuuid=$after.Groups[3].Leaves[0].PartUuid}
    $row=[pscustomobject]@{path=$first.Path;type='disk';wwn=$first.Wwn;'maj:min'=$first.MajorMinor;serial=$first.Serial
        model=$first.Model;size=$first.Size;ro=$false;'log-sec'=512;'phy-sec'=512}
    function Get-PmxCanonicalPath {
        param($Path)
        switch -Exact ($Path) {
            "$($first.Id)-part1" { '/dev/fake1p1' }
            $first.Id { $first.Path }
            '/sys/class/block/fake1p1' { "/sys/devices/block/$kernelParent/fake1p1" }
            default { throw 'Unexpected alias' }
        }
    }
    function Get-Content {
        param($LiteralPath,[switch]$Raw,$ErrorAction)
        switch -Exact ($LiteralPath) {
            '/sys/devices/block/fake1/fake1p1/dev' { '8:50' }
            '/sys/devices/block/fake1/fake1p1/partition' { '1' }
            '/sys/class/block/fake1/dev' { '8:1' }
            '/sys/class/block/fake1/diskseq' { '1' }
            '/sys/class/block/fake1/ro' { '0' }
            '/sys/class/block/fake1/queue/logical_block_size' { '512' }
            '/sys/class/block/fake1/queue/physical_block_size' { '512' }
            '/sys/class/block/fake1/size' { "$($first.Size/512)" }
            '/proc/mdstat' { 'unused devices: <none>' }
            default { throw "Unexpected kernel query $LiteralPath" }
        }
    }
    $kernelParent='fake1'
    $identity=Get-PmxZfsLeafIdentity "$($first.Id)-part1" @($row,$part)
    Assert-PmxTest ($identity.Wwn -ceq $first.Wwn -and $identity.Partition -eq '1') 'Verified partition parent refused'
    Assert-ZfsRefused { Get-PmxZfsLeafIdentity "$($first.Id)-part1" @($part) } 'missing lsblk parent'
    Assert-ZfsRefused { Get-PmxZfsLeafIdentity "$($first.Id)-part1" @($row,$row,$part) } 'ambiguous lsblk parent'
    $kernelParent='wrong'
    Assert-ZfsRefused { Get-PmxZfsLeafIdentity "$($first.Id)-part1" @($row,$part) } 'kernel parent mismatch'

    $evidence=[pscustomobject]@{
        Path=$first.Path; Wwn=$first.Wwn; SizeBytes=$first.Size; Serial=$first.Serial; MajorMinor=$first.MajorMinor
        StableId=$first.Id; StableIds=@($first.Id); DiskSeq=$first.DiskSeq; ProxmoxVerified=$true
        Descendants=@(); Holders=@(); Slaves=@(); Mountpoints=@(); Partitions=@(); CephOsdIds=@()
    }
    $blockRows=@($row)
    $rootAvailable=$true
    $health=$true
    $mounted=@()
    function Get-ProxmoxZfsContext { [pscustomobject]@{Root=$rootAvailable} }
    function Get-PmxZfsBlockRows { $blockRows }
    function Get-ProxmoxDisks { $evidence }
    function Get-PmxActiveDiskUses { @{Errors=@();Uses=@{}} }
    function Get-PmxSignatureCheck { @{Success=$true;Reasons=@()} }
    function Get-PmxConfigReferenceCheck { @{Success=$true;References=@()} }
    function Get-PmxMountNamespaceCheck { param($MajorMinor,[switch]$RequireComplete) @{Success=$true;References=$mounted} }
    function Get-PmxOpenHandleCheck { @{Success=$true;InUse=$false} }
    function Get-ChildItem { @() }
    function Get-ProxmoxSmartInfo { @{Available=$true;OverallPassed=$health;ProbeExit=0;Serial=$first.Serial;CapacityBytes=$first.Size} }
    function Test-Admin { $true }
    function Test-Path { $false }
    function Get-Command { 'udevadm' }
    $candidate=Get-ProxmoxZfsCandidates $before
    Assert-PmxTest $candidate.Eligible "Valid candidate refused $($candidate.Reasons)"
    $capacity=Get-ProxmoxDiskSafety $first.Id
    Assert-PmxTest (!$capacity.Safe -and $capacity.Reasons -match 'f3probe') 'Capacity test lost f3probe guard'
    $mounted=@('mounted in another namespace')
    Assert-PmxTest ([bool]((Get-ProxmoxZfsCandidates $before).Reasons -match 'namespace')) 'Mounted disk accepted'
    $mounted=@()
    $health=$false
    Assert-PmxTest ([bool]((Get-ProxmoxZfsCandidates $before).Reasons -match 'SMART')) 'Unhealthy disk accepted'
    $health=$true
    $rootAvailable=$false
    Assert-PmxTest ([bool]((Get-ProxmoxZfsCandidates $before).Reasons -match 'local root')) 'Unprivileged candidate'
    $rootAvailable=$true
    $blockRows=@($row,$row)
    Assert-PmxTest ([bool]((Get-ProxmoxZfsCandidates $before).Reasons -match 'ambiguous')) 'Alias accepted'
    $blockRows=@($row,$part)
    Assert-PmxTest ([bool]((Get-ProxmoxZfsCandidates $before).Reasons -match 'partition')) 'Partitioned disk accepted'
    $blockRows=@($row)
    $row.'phy-sec'=8192
    Assert-PmxTest ([bool]((Get-ProxmoxZfsCandidates $before).Reasons -match 'sectors')) 'Incompatible sector size'
    $row.'phy-sec'=512
    $evidence.ProxmoxVerified=$false
    Assert-PmxTest ([bool]((Get-ProxmoxZfsCandidates $before).Reasons -match 'Proxmox')) 'Host inventory mismatch'
    Write-PmxTestPass 'Kernel parent checks, Linux candidate evidence, namespace mounts, SMART and retained f3probe guard'
}

$zdb=@("MOS Configuration:","        pool_guid: $($before.Guid)",'        vdev_tree:',"            type: 'root'")
$vdevs=[ordered]@{}
foreach ($i in 0..2) {
    $group=$before.Groups[$i]
    $zdb+=@("            children[$i]:","                type: 'mirror'","                guid: $($group.Guid)",'                ashift: 12',
             '                children[0]:',"                    type: 'disk'",'                    ashift: 9')
    $members=[ordered]@{}
    foreach ($leaf in $group.Leaves) {
        $members[$leaf.Name]=@{name=$leaf.Name;vdev_type='disk';guid=$leaf.Guid;path=$leaf.Path;class='normal';state='ONLINE';read_errors='0';write_errors='0';checksum_errors='0'}
    }
    $vdevs[$group.Name]=@{name=$group.Name;guid=$group.Guid;vdev_type='mirror';class='normal';state='ONLINE';read_errors='0';write_errors='0';checksum_errors='0';vdevs=$members}
}
$script:zdb=$zdb -join [Environment]::NewLine
$map=Get-PmxZfsAshiftMap $zdb $before.Guid
Assert-PmxTest ($map.Count -eq 3 -and $map['10000'] -eq 12) 'Leaf ashift mistaken for mirror ashift'
Assert-ZfsRefused {Get-PmxZfsAshiftMap $zdb.Replace('ashift: 12','unknown: 12') $before.Guid} 'missing ashift'
Assert-ZfsRefused {Get-PmxZfsAshiftMap $zdb.Replace('guid: 10001','guid: 10000') $before.Guid} 'duplicate GUID'
Assert-ZfsRefused {Get-PmxZfsAshiftMap $zdb '999'} 'different pool GUID'

$script:entry=@{ name='labpool';pool_guid=$before.Guid;state='ACTIVE';error_count='0'
    scan_stats=@{function='SCRUB';state='FINISHED';errors='0';end_time='1767225600'}
    vdevs=@{ labpool=@{name='labpool';state='ONLINE';vdev_type='root';read_errors='0';write_errors='0';checksum_errors='0';vdevs=$vdevs} }
}
$script:received=@()
function Invoke-PmxZfsProbe {
    param($Tool,$Tokens)
    $line=$Tokens -join ' '
    $script:received+=$line
    switch -Exact ($line) {
        'list -Hp -o name,guid,health,size,alloc,free,bootfs labpool' { @('labpool',$before.Guid,'ONLINE','1800000000000','28668906700','1771331093300','labpool/ROOT') -join [char]9 }
        'status -P -i -t labpool' { "errors: No known data errors`n$maintenance" }
        'status -j -P -p labpool' { ConvertTo-Json -InputObject @{pools=@{labpool=$script:entry}} -Depth 20 -Compress }
        '-C labpool' { $script:zdb }
        '-n -o SOURCE -T /' { 'labpool/ROOT' }
        default { if ($Tokens[0] -eq 'add') { $script:preview } else { throw "Unexpected probe $line" } }
    }
}
function Get-Content {
    param($LiteralPath,[switch]$Raw,$ErrorAction)
    switch -Exact ($LiteralPath) {
        '/etc/machine-id' { $before.Machine }
        '/proc/sys/kernel/random/boot_id' { $before.Boot }
        default { throw 'Unexpected file' }
    }
}
function Get-ProxmoxZfsPools { [pscustomobject]@{Name='labpool';Health='ONLINE'} }
function Get-PmxNodeName { 'lab-node' }
function Get-PmxZfsBlockRows { @() }
function Get-PmxZfsLeafIdentity {
    param($Path,$Rows)
    $leaf=$before.Groups.Leaves | Where-Object Path -CEQ $Path
    @{Wwn=$leaf.Wwn;Parent=$leaf.Parent;Partition=$leaf.Partition;PartUuid=$leaf.PartUuid;FileSystem=$leaf.FileSystem}
}
$snapshot=Get-ProxmoxZfsSnapshot labpool
Assert-PmxZfsTopology $snapshot
Assert-PmxTest ($snapshot.Groups.Count -eq 3 -and $snapshot.Scan -match '2026-01-01' -and $snapshot.BootPool) 'Status fields'
$entry.scan_stats.state='SCANNING'
Assert-ZfsRefused {Assert-PmxZfsTopology (Get-ProxmoxZfsSnapshot labpool)} 'active scrub'
$entry.scan_stats.state='FINISHED'
$maintenance='(65% trimmed, started at Thu Jan 01 00:00:00 2026)'
Assert-ZfsRefused {Assert-PmxZfsTopology (Get-ProxmoxZfsSnapshot labpool)} 'active TRIM'
$maintenance=''
$entry.logs=@{}
Assert-ZfsRefused {Assert-PmxZfsTopology (Get-ProxmoxZfsSnapshot labpool)} 'log device'
$entry.pool_guid='333'
$unknown=Get-ProxmoxZfsSnapshot labpool
Assert-PmxTest ($unknown.Issues.Count -and !$unknown.Groups.Count) 'Untrusted metadata treated as complete'
$received=@()
$actual=Invoke-ProxmoxZfsPreview $tokens
Assert-PmxTest ($actual -ceq $preview -and $received.Count -eq 1 -and $received[0] -ceq ($tokens -join ' ')) 'Native preview arguments'
foreach ($badTokens in @(@($tokens+'--force'),@($tokens | Where-Object {$_ -ne '-nP'}),@($tokens[0..6]+$tokens[6]),@($tokens[0..6]+'/dev/sda'))) {
    Assert-ZfsRefused {Invoke-ProxmoxZfsPreview $badTokens} 'unsafe native preview'
}
Assert-PmxTest ($received.Count -eq 1) 'Unsafe token reached the adapter'
Write-PmxTestPass 'Windows refusal, Linux live gate, zdb alignment, status parsing, unsupported shapes and fixed preview tokens'
