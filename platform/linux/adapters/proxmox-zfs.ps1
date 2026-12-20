# Domain: Proxmox | Local Linux ZFS evidence. No SSH, elevation or live mutation.
# Only the preview shape is admitted for add. All tools receive separate arguments.

function Get-ProxmoxZfsContext {
    if (!$IsLinux -or !(Test-ProxmoxSupport) -or !(Test-Path -LiteralPath '/usr/sbin/zpool' -PathType Leaf)) {
        throw 'Run locally inside PowerShell on a Proxmox node with ZFS. Connect with srv first.'
    }
    $uid = Get-Content -LiteralPath '/proc/self/status' -ErrorAction Stop | Where-Object { $_ -match '^Uid:' }
    [pscustomobject]@{ Root=($uid -match '^Uid:\s+0\s+0\s+0\s+0\s*$') }
}

function Test-ProxmoxZfsApplyEnabled { return $false }

function Invoke-ProxmoxZfsAdd {
    param([string[]]$Tokens)
    throw 'Live ZFS additions are disabled pending disposable Proxmox lab validation.'
}

function Invoke-PmxZfsProbe {
    param([string]$Tool,[string[]]$Tokens)
    $allowed = switch -CaseSensitive ($Tool) {
        '/usr/sbin/zpool' {
            if ($Tokens[0] -ceq 'add') {
                Assert-PmxZfsPreviewTokens $Tokens
                $true
            } else {
                $Tokens.Count -ge 3 -and $Tokens[-1] -cmatch '\A[A-Za-z][A-Za-z0-9_.:-]{0,254}\z' -and
                    !($Tokens -match '\s') -and ($Tokens[0..($Tokens.Count-2)] -join ' ') -cin
                    'list -Hp -o name,guid,health,size,alloc,free,bootfs','status -P -i -t','status -j -P -p'
            }
        }
        '/usr/sbin/zdb' { $Tokens.Count -eq 2 -and $Tokens[0] -ceq '-C' -and $Tokens[1] -cmatch '\A[A-Za-z][A-Za-z0-9_.:-]{0,254}\z' }
        '/usr/bin/lsblk' { $Tokens.Count -eq 6 -and ($Tokens[0..4] -join ' ') -ceq '--json --bytes --paths --list --output' -and $Tokens[5] -cmatch '\A[A-Z][A-Z,:-]+\z' }
        '/usr/bin/findmnt' { $Tokens.Count -eq 5 -and ($Tokens -join ' ') -ceq '-n -o SOURCE -T /' }
        '/usr/bin/udevadm' { $Tokens.Count -eq 2 -and ($Tokens -join ' ') -ceq 'settle --timeout=15' }
        '/usr/bin/stat' { $Tokens.Count -eq 4 -and $Tokens[0] -ceq '-c' -and $Tokens[1] -cin '%u:%a:%F','%u:%a:%h:%F' -and $Tokens[2] -ceq '--' -and $Tokens[3].StartsWith('/') }
        '/usr/bin/sync' { $Tokens.Count -eq 2 -and $Tokens[0] -ceq '-f' -and $Tokens[1].StartsWith('/') }
        default { $false }
    }
    if (!$allowed) { throw 'Unsupported ZFS probe.' }
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $Tool
    $start.UseShellExecute = $false
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    $start.Environment.Clear()
    $start.Environment['LC_ALL']='C'
    $start.Environment['PATH']='/usr/sbin:/usr/bin:/sbin:/bin'
    foreach ($token in $Tokens) { $start.ArgumentList.Add($token) }
    $process = [Diagnostics.Process]::new()
    $process.StartInfo=$start
    try {
        if (!$process.Start()) { throw 'Probe failed to start.' }
        $stdout=$process.StandardOutput.ReadToEndAsync()
        $stderr=$process.StandardError.ReadToEndAsync()
        if (!$process.WaitForExit(30000)) { $process.Kill($true); throw 'Probe timeout.' }
        if ($process.ExitCode -or $stderr.Result.Trim()) { throw 'Probe refused.' }
        return $stdout.Result
    } catch { throw "Could not obtain clean evidence from $([IO.Path]::GetFileName($Tool)) $($Tokens[0])." }
    finally { $process.Dispose() }
}

function Sync-ProxmoxZfsDevices {
    $null = Invoke-PmxZfsProbe /usr/bin/udevadm @('settle','--timeout=15')
}

function Assert-PmxZfsPreviewTokens {
    param([string[]]$Tokens)
    if (!(Get-ProxmoxZfsContext).Root -or $Tokens.Count -lt 8 -or ($Tokens.Count - 5) % 3 -or
        $Tokens[0] -cne 'add' -or $Tokens[1] -cne '-nP' -or $Tokens[2] -cne '-o' -or
        $Tokens[3] -cnotmatch '\Aashift=(9|1[0-6])\z' -or $Tokens[4] -cnotmatch '\A[A-Za-z][A-Za-z0-9_.:-]{0,254}\z') { throw 'Invalid local ZFS preview.' }
    $seen = [Collections.Generic.HashSet[string]]::new()
    for ($i=5; $i -lt $Tokens.Count; $i+=3) {
        if ($Tokens[$i] -cne 'mirror') { throw 'Expected a two-disk mirror.' }
        foreach ($path in $Tokens[$i+1],$Tokens[$i+2]) {
            if ($path -cnotmatch '\A/dev/disk/by-id/wwn-0x[0-9a-f]{16,32}\z' -or !$seen.Add($path)) { throw 'Invalid or duplicate WWN path.' }
        }
    }
}

function Invoke-ProxmoxZfsPreview {
    param([string[]]$Tokens)
    Assert-PmxZfsPreviewTokens $Tokens
    Invoke-PmxZfsProbe /usr/sbin/zpool $Tokens
}

function Get-PmxZfsAshiftMap {
    param([string]$Text,[string]$PoolGuid)
    # zdb -C has no stable schema. Accept only one matching pool and direct
    # mirror children of a single root. Never use inherited or leaf ashift.
    $lines = $Text -split '\r?\n'
    $guidLines = @($lines -cmatch '^\s*pool_guid:')
    $trees = @($lines -cmatch '^ *vdev_tree:\s*$')
    if ($guidLines.Count -ne 1 -or $guidLines[0].Trim() -cne "pool_guid: $PoolGuid" -or $trees.Count -ne 1) { throw 'Ambiguous zdb pool identity.' }
    $start=[array]::IndexOf($lines,$trees[0])
    $indent=$trees[0].Length-$trees[0].TrimStart().Length
    $map=@{}
    $child=$null
    $root=$false
    $count=0
    for ($i=$start+1; $i -le $lines.Count; $i++) {
        $line = if ($i -eq $lines.Count) { '' } else { $lines[$i] }
        $level=$line.Length-$line.TrimStart().Length
        $value=$line.Trim()
        if ($level -eq $indent+4 -and $value -ceq "type: 'root'") { $root=$true }
        if ($level -le $indent+4 -and $child) {
            if ($child.type -cne "'mirror'" -or $child.guid -cnotmatch '\A[1-9][0-9]{0,19}\z' -or
                $child.ashift -notmatch '\A(9|1[0-6])\z' -or $map.ContainsKey($child.guid) -or
                ($child.is_log -and $child.is_log -ne '0') -or $child.alloc_bias) { throw 'Unverified mirror class, GUID or ashift.' }
            $map[$child.guid]=[int]$child.ashift
            $child=$null
        }
        if ($level -le $indent) { break }
        if ($level -eq $indent+4 -and $value -cmatch '^children\[([0-9]+)\]:$') {
            if ([int]$Matches[1] -ne $count) { throw 'Unexpected zdb child order.' }
            $count++
            $child=@{}
        } elseif ($level -eq $indent+8 -and $null -ne $child -and $value -cmatch '^(type|guid|ashift|is_log|alloc_bias): (.+)$') {
            if ($child.ContainsKey($Matches[1])) { throw 'Duplicate mirror configuration field.' }
            $child[$Matches[1]]=$Matches[2]
        }
    }
    if (!$root -or !$map.Count -or $count -ne $map.Count) { throw 'Incomplete ZFS mirror configuration.' }
    return $map
}

function Get-PmxZfsBlockRows {
    $columns='NAME,PATH,TYPE,PKNAME,MAJ:MIN,WWN,PARTUUID,FSTYPE,RO,SIZE,LOG-SEC,PHY-SEC,SERIAL,MODEL'
    $raw=Invoke-PmxZfsProbe /usr/bin/lsblk @('--json','--bytes','--paths','--list','--output',$columns)
    $tree=ConvertFrom-Json -InputObject $raw -ErrorAction Stop
    if ($tree.blockdevices -isnot [array] -or !$tree.blockdevices.Count) { throw 'Block inventory unavailable.' }
    $tree.blockdevices
}

function Get-PmxZfsLeafIdentity {
    param([string]$Path,$Rows)
    if ($Path -cnotmatch '\A/dev/[A-Za-z0-9._:+/-]+\z' -or $Path.Contains('..')) { throw 'Unsafe member path.' }
    $resolved=Get-PmxCanonicalPath $Path
    $part=@($Rows | Where-Object path -CEQ $resolved)
    if ($part.Count -ne 1 -or $part[0].type -cne 'part' -or $resolved -cnotmatch '\A/dev/([a-zA-Z0-9_-]+)\z') { throw 'Unresolved partition.' }
    $kernelName=$Matches[1]
    $parent=@($Rows | Where-Object path -CEQ $part[0].pkname)
    $sys=Get-PmxCanonicalPath "/sys/class/block/$kernelName"
    if ($parent.Count -ne 1 -or $parent[0].type -cne 'disk' -or $parent[0].path -cne "/dev/$([IO.Path]::GetFileName([IO.Path]::GetDirectoryName($sys)))" -or
        (Get-Content -LiteralPath "$sys/dev" -Raw -ErrorAction Stop).Trim() -cne $part[0].'maj:min') { throw 'Unconfirmed member parent.' }
    $wwn="$($parent[0].wwn)".ToLowerInvariant()
    if (@($Rows | Where-Object { $_.type -eq 'disk' -and $_.wwn -eq $wwn }).Count -ne 1) { throw 'Ambiguous parent WWN.' }
    @{
        Parent=$parent[0].path; Wwn=$wwn; FileSystem=$part[0].fstype; PartUuid=$part[0].partuuid
        Partition=(Get-Content -LiteralPath "$sys/partition" -Raw -ErrorAction Stop).Trim()
    }
}

function ConvertTo-PmxZfsMember {
    param($Item)
    [pscustomobject]@{
        Type=$Item.vdev_type; Name=$Item.name; Guid=$Item.guid; State=$Item.state
        Read=$Item.read_errors; Write=$Item.write_errors; Checksum=$Item.checksum_errors
        Path=$Item.path; Leaves=@(); Ashift=$null
    }
}

function Get-PmxZfsChildren {
    param($Item)
    if ($null -ne $Item.vdevs) {
        if ($Item.vdevs -isnot [pscustomobject]) { throw 'Unknown ZFS tree representation.' }
        foreach ($property in $Item.vdevs.PSObject.Properties) { $property.Value }
    }
}

function Get-ProxmoxZfsSnapshot {
    param([string]$Pool)
    if ($Pool -cnotmatch '\A[A-Za-z][A-Za-z0-9_.:-]{0,254}\z') { throw 'Invalid pool name.' }
    $context=Get-ProxmoxZfsContext
    $issues=[Collections.Generic.List[string]]::new()
    $name=Get-PmxNodeName
    $reported=@(Get-ProxmoxZfsPools | Where-Object Name -CEQ $Pool)
    $list=(Invoke-PmxZfsProbe /usr/sbin/zpool @('list','-Hp','-o','name,guid,health,size,alloc,free,bootfs',$Pool)).TrimEnd() -split '\t'
    if ($list.Count -ne 7 -or $list[0] -cne $Pool -or @($list[3..5] | Where-Object {$_ -notmatch '^\d+$'}).Count) { throw 'Could not verify the requested pool and its capacity.' }
    if ($reported.Count -ne 1 -or $reported[0].Health -cne $list[2]) { $issues.Add('Pool inventory is missing or inconsistent') }
    $plain=Invoke-PmxZfsProbe /usr/sbin/zpool @('status','-P','-i','-t',$Pool)
    if ($plain -notmatch '(?m)^errors: No known data errors\s*$') { $issues.Add('Data error status is uncertain or unhealthy') }
    if ($plain -match '(?im)in progress|resilvering|rebuilding|trimming|initializing|(?:trimmed|initialized), started at|paused|suspended|^\s*(remove|expand|checkpoint):') { $issues.Add('Active or uncertain maintenance') }
    $bootPool=$machine=$boot=$null
    try {
        $machine=(Get-Content /etc/machine-id -Raw -ErrorAction Stop).Trim()
        $boot=(Get-Content /proc/sys/kernel/random/boot_id -Raw -ErrorAction Stop).Trim()
        $source=(Invoke-PmxZfsProbe /usr/bin/findmnt @('-n','-o','SOURCE','-T','/')).Trim()
        if (!$source) { throw 'No root device' }
        $bootPool=($source.Split('/')[0] -ceq $Pool -or $list[6] -ne '-' -or $Pool -ceq 'rpool')
    } catch { $issues.Add('Cannot establish host or boot identity') }
    $result=[pscustomobject]@{
        Name=$Pool; Guid=$list[1]; Node=$name; State=$list[2]; Size=[long]$list[3]; Allocated=[long]$list[4]; Free=[long]$list[5]
        Machine=$machine; Boot=$boot; BootPool=$bootPool; Read=$null; Write=$null; Checksum=$null; DataErrors=$null
        Scan='No scrub information available'; Groups=@(); Issues=@(); Display=@()
    }
    $result.Display=@($plain -split '\r?\n' | Where-Object {$_ -match '^\s*(scan:|NAME\s+STATE|\S+\s+(ONLINE|DEGRADED|FAULTED|OFFLINE|UNAVAIL|REMOVED|AVAIL)|logs\s*$|cache\s*$|special\s*$|spares\s*$)'})
    try {
        $raw=Invoke-PmxZfsProbe /usr/sbin/zpool @('status','-j','-P','-p',$Pool)
        $json=ConvertFrom-Json -InputObject $raw -Depth 64 -ErrorAction Stop
        $entry=$json.pools.PSObject.Properties[$Pool].Value
        $roots=@(Get-PmxZfsChildren $entry)
        if ($entry.name -cne $Pool -or $entry.pool_guid -isnot [string] -or $entry.pool_guid -cne $result.Guid -or
            $roots.Count -ne 1 -or $roots[0].vdev_type -cne 'root' -or $roots[0].name -cne $Pool) { throw 'Unknown status schema.' }
    } catch {
        $issues.Add('Structured ZFS status or pool identity unavailable. Text view only')
        $result.Issues=$issues.ToArray()
        return $result
    }
    $root=$roots[0]
    $result.Read=$root.read_errors; $result.Write=$root.write_errors; $result.Checksum=$root.checksum_errors
    $result.DataErrors=$entry.error_count
    if ($root.state -cne $result.State) { $issues.Add('Pool status changed during inspection') }
    if ($entry.PSObject.Properties.Name -match '^(logs?|spares?|cache|l2cache|dedup|special|removal_stats|checkpoint_stats|raidz_expand_stats)$') {
        $issues.Add('Auxiliary vdev class or maintenance detected')
    }
    $scan=$entry.scan_stats
    if ($scan) {
        if ($scan.state -cnotin 'NONE','FINISHED' -or $scan.err_scrub_state -or $scan.rebuild_stats -or "$($scan.errors)" -ne '0') { $issues.Add('Scan, rebuild or scan errors require review') }
        $date='date unavailable'
        if ("$($scan.end_time)" -match '^[1-9][0-9]{0,10}$') { $date=[DateTimeOffset]::FromUnixTimeSeconds([long]$scan.end_time).UtcDateTime.ToString('u') }
        $result.Scan="$($scan.function) $($scan.state)  $date  errors $($scan.errors)"
        if ($scan.function -ne 'SCRUB') { $result.Scan+='  Last scrub unknown' }
    } elseif ($plain -notmatch '(?m)^\s*scan: none requested') { $issues.Add('Scan state unavailable') }
    $map=@{}
    if ($context.Root) {
        try { $map=Get-PmxZfsAshiftMap (Invoke-PmxZfsProbe /usr/sbin/zdb @('-C',$Pool)) $result.Guid }
        catch { $issues.Add('Cannot verify each data mirror ashift from zdb') }
    } else { $issues.Add('Local root is required to verify alignment and disk use') }
    try { $rows=@(Get-PmxZfsBlockRows) } catch { $rows=@(); $issues.Add('Block inventory unavailable') }
    $result.Groups=@(foreach ($item in Get-PmxZfsChildren $root) {
        $group=ConvertTo-PmxZfsMember $item
        if ($group.Guid) { $group.Ashift=$map[$group.Guid] }
        if ($item.class -cne 'normal' -or $item.vdev_type -cne 'mirror') { $issues.Add('Unsupported top-level vdev') }
        $group.Leaves=@(foreach ($member in Get-PmxZfsChildren $item) {
            $leaf=ConvertTo-PmxZfsMember $member
            if ($member.vdevs -or $member.class -cne 'normal' -or $member.vdev_type -cne 'disk') { $issues.Add('Unexpected nested or non-data member') }
            try {
                $identity=Get-PmxZfsLeafIdentity $leaf.Path $rows
                Add-Member -InputObject $leaf -NotePropertyMembers $identity
            } catch { $issues.Add("Unverified partition or parent for $($leaf.Name)") }
            $leaf
        })
        $group
    })
    if ($map.Count -ne $result.Groups.Count) { $issues.Add('Incomplete per-mirror configuration') }
    $result.Issues=@($issues | Sort-Object -Unique)
    return $result
}

function Get-PmxZfsUseIssues {
    param($Disk,$Inventory,$Active)
    $check=Get-PmxDiskReadSafety -StablePath $Disk.Id -Inventory $Inventory -ActiveUses $Active -RequireComplete
    if (!$check.Safe) { $check.Reasons }
    if ($check.Disk.Path -cne $Disk.Path -or (Get-PmxCanonicalPath $Disk.Id) -cne $Disk.Path) { 'WWN link changed' }
    $name=[IO.Path]::GetFileName($Disk.Path)
    $sys="/sys/class/block/$name"
    foreach ($directory in 'holders','slaves') {
        if (@(Get-ChildItem -LiteralPath "$sys/$directory" -Force -ErrorAction Stop).Count) { "kernel $directory present" }
    }
    foreach ($property in 'dev','diskseq','ro','queue/logical_block_size','queue/physical_block_size') {
        $expected=switch ($property) {
            dev { $Disk.MajorMinor }
            diskseq { $Disk.DiskSeq }
            ro { '0' }
            'queue/logical_block_size' { $Disk.Logical }
            'queue/physical_block_size' { $Disk.Physical }
        }
        if ((Get-Content -LiteralPath "$sys/$property" -Raw -ErrorAction Stop).Trim() -cne "$expected") { "kernel $property disagrees" }
    }
    if ([long](Get-Content -LiteralPath "$sys/size" -Raw -ErrorAction Stop)*512 -ne $Disk.Size) { 'kernel size disagrees' }
    $raid=Get-Content -LiteralPath '/proc/mdstat' -Raw -ErrorAction Stop
    if (!$raid -or $raid -match "(?m)(?:^|\s)$([regex]::Escape($name))\[") { 'software RAID membership or incomplete RAID inventory' }
    # Account for stopped guests and direct device aliases, including pass-through
    # controllers whose isolation cannot be inferred from the disk's model.
    foreach ($dir in '/etc/pve/qemu-server','/etc/pve/lxc') {
        foreach ($file in Get-ChildItem -LiteralPath $dir -Filter '*.conf' -File -ErrorAction Stop) {
            $config=Get-Content -LiteralPath $file.FullName -Raw -ErrorAction Stop
            if ($config -match '(?m)^\s*(?:hostpci\d+|args|lxc\.cgroup2?\.devices\.allow)\s*:') { 'physical pass-through cannot be excluded' }
            foreach ($match in [regex]::Matches($config,'/dev/[a-zA-Z0-9._:+/-]+')) {
                if ((Get-PmxCanonicalPath $match.Value) -ceq $Disk.Path) { 'guest device reference' }
            }
        }
    }
    $smart=Get-ProxmoxSmartInfo -DevicePath $Disk.Id
    if (!$smart.Available -or $smart.OverallPassed -isnot [bool] -or !$smart.OverallPassed -or $smart.ProbeExit -ne 0 -or
        $smart.Serial -cne $Disk.Serial -or $smart.CapacityBytes -ne $Disk.Size -or $smart.ReallocatedSectors -gt 0 -or
        $smart.PendingSectors -gt 0 -or $smart.OfflineUncorrectable -gt 0 -or $smart.MediaErrors -gt 0) {
        'SMART health, serial or capacity unverified'
    }
}

function Get-ProxmoxZfsCandidates {
    param($Snapshot)
    $context=Get-ProxmoxZfsContext
    $inventory=@(Get-ProxmoxDisks)
    $rows=@(Get-PmxZfsBlockRows)
    $media=@($rows | Where-Object { $_.type -ceq 'disk' -and $_.path -notmatch '^/dev/(?:zd|loop|ram|sr|fd|dm-)\d+$' })
    if (!$media.Count) { throw 'Physical disk inventory is unavailable or empty.' }
    $active=$null
    if ($context.Root) { $active=Get-PmxActiveDiskUses }
    foreach ($row in $media) {
        $wwn="$($row.wwn)".ToLowerInvariant()
        $hits=@($inventory | Where-Object Path -CEQ $row.path)
        $match=$hits[0]
        $disk=[pscustomobject]@{
            Id=$(if ($wwn -cmatch '\A0x[0-9a-f]{16,32}\z') { "/dev/disk/by-id/wwn-$wwn" })
            Path=$row.path; Wwn=$wwn; Serial="$($row.serial)".Trim(); Model="$($row.model)".Trim()
            Size=[long]$row.size; MajorMinor=$row.'maj:min'; DiskSeq=$match.DiskSeq; ReadOnly=("$($row.ro)" -notin '0','false')
            Logical=$row.'log-sec'; Physical=$row.'phy-sec'; Bay=$null; Eligible=$false; Reasons=@()
        }
        $reasons=[Collections.Generic.List[string]]::new()
        if (!$context.Root) { $reasons.Add('requires local root for complete checks') }
        if (!$disk.Id -or $disk.Path -cnotmatch '\A/dev/[a-zA-Z0-9_-]+\z' -or
            $disk.MajorMinor -cnotmatch '^\d+:\d+$' -or $disk.DiskSeq -notmatch '^[1-9]\d*$' -or $disk.Size -le 0 -or
            !$disk.Model -or !$disk.Serial -or $disk.Serial -match '\p{C}' -or $disk.Model -match '\p{C}') { $reasons.Add('missing or unsafe hardware identity') }
        if (@($media | Where-Object wwn -EQ $wwn).Count -ne 1 -or @($media | Where-Object 'maj:min' -EQ $disk.MajorMinor).Count -ne 1) {
            $reasons.Add('ambiguous WWN, alias or multipath device')
        }
        if ($hits.Count -ne 1 -or !$match.ProxmoxVerified -or $match.Wwn -ne $wwn -or $match.Serial -cne $disk.Serial -or
            $match.SizeBytes -ne $disk.Size -or $match.MajorMinor -cne $disk.MajorMinor -or $disk.Id -cnotin $match.StableIds) {
            $reasons.Add('host inventory and Proxmox identity disagree')
        }
        if ($disk.Id -and (Get-PmxCanonicalPath $disk.Id) -cne $disk.Path) { $reasons.Add('WWN link missing or points elsewhere') }
        if ($disk.ReadOnly -or $row.pkname) { $reasons.Add('read-only or not a whole disk') }
        if ($row.fstype -or $match.Descendants.Count -or @($rows | Where-Object pkname -CEQ $row.path).Count) { $reasons.Add('partition, mapped child or filesystem present') }
        if ($wwn -in $Snapshot.Groups.Leaves.Wwn -or $row.path -in $Snapshot.Groups.Leaves.Parent) { $reasons.Add('existing pool member') }
        if ($disk.Logical -notin 512,1024,2048,4096,8192,16384 -or $disk.Physical -notin 512,1024,2048,4096,8192,16384 -or
            $disk.Logical -gt $disk.Physical -or $disk.Physical -gt (1 -shl [int]$Snapshot.Groups[0].Ashift)) { $reasons.Add('unknown or incompatible sectors') }
        if (!$reasons.Count) {
            try { foreach ($issue in Get-PmxZfsUseIssues $disk $inventory $active) { $reasons.Add($issue) } }
            catch { $reasons.Add('a required use, kernel or health probe failed') }
        }
        $disk.Reasons=@($reasons | Sort-Object -Unique)
        $disk.Eligible=(!$disk.Reasons.Count)
        $disk
    }
}
