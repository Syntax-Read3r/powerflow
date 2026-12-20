# Domain: Proxmox | ZFS mirror planning. No native commands or persistent state.
# Inputs are fresh adapter evidence or a previously validated, content-bound plan.

function Test-PmxZfsPoolName {
    param($Name)
    return $Name -is [string] -and $Name -cmatch '\A[A-Za-z][A-Za-z0-9_.:-]{0,254}\z'
}

function Test-PmxZfsGuid {
    param($Value)
    $number = [uint64]0
    return $Value -is [string] -and $Value -cmatch '\A[1-9][0-9]{0,19}\z' -and [uint64]::TryParse($Value,[ref]$number)
}

function Assert-PmxZfsHealth {
    param($Item)
    if ($Item.State -cne 'ONLINE') { throw "ZFS member $($Item.Name) is not ONLINE." }
    foreach ($counter in 'Read','Write','Checksum') {
        if ("$($Item.$counter)" -cne '0') { throw "$counter errors or missing counter on $($Item.Name)." }
    }
}

function Assert-PmxZfsTopology {
    param($Pool)
    if (!$Pool -or !(Test-PmxZfsPoolName $Pool.Name) -or !(Test-PmxZfsGuid $Pool.Guid) -or
        $Pool.Node -cnotmatch '\A[A-Za-z0-9][A-Za-z0-9.-]*\z' -or $Pool.Machine -cnotmatch '\A[a-f0-9]{32}\z' -or
        $Pool.Boot -cnotmatch '\A[a-f0-9]{8}-(?:[a-f0-9]{4}-){3}[a-f0-9]{12}\z' -or $Pool.BootPool -isnot [bool]) {
        throw 'Missing node, boot or pool identity.'
    }
    if ($Pool.Issues.Count) { throw ($Pool.Issues -join '. ') }
    Assert-PmxZfsHealth $Pool
    if ("$($Pool.DataErrors)" -cne '0') { throw 'Known data errors or unavailable data error count.' }
    if ($Pool.Size -le 0 -or $null -eq $Pool.Free -or $null -eq $Pool.Allocated -or $Pool.Free -lt 0 -or
        $Pool.Allocated -lt 0 -or $Pool.Allocated + $Pool.Free -ne $Pool.Size) { throw 'Pool capacity is missing or inconsistent.' }
    if (!$Pool.Groups.Count) { throw 'No verified data mirrors.' }
    $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $shift = $Pool.Groups[0].Ashift
    foreach ($group in $Pool.Groups) {
        if ($group.Type -cne 'mirror' -or $group.Leaves.Count -ne 2 -or $group.Name -cnotmatch '\Amirror-[0-9]+\z') {
            throw 'Only a pool consisting entirely of two-disk data mirrors can be expanded.'
        }
        if ($shift -notin (9..16) -or $group.Ashift -ne $shift) { throw 'Unknown or conflicting mirror ashift.' }
        if (!(Test-PmxZfsGuid $group.Guid) -or !$seen.Add($group.Guid) -or !$seen.Add($group.Name)) { throw 'Missing or duplicate mirror identity.' }
        Assert-PmxZfsHealth $group
        foreach ($leaf in $group.Leaves) {
            Assert-PmxZfsHealth $leaf
            if ($leaf.Type -cne 'disk' -or !(Test-PmxZfsGuid $leaf.Guid) -or !$seen.Add($leaf.Guid) -or
                $leaf.Name -cnotmatch '\A/dev/[A-Za-z0-9._+:/-]+\z' -or !$seen.Add($leaf.Name) -or
                $leaf.Wwn -cnotmatch '\A0x[0-9a-f]{16,32}\z' -or !$seen.Add($leaf.Wwn) -or
                $leaf.Parent -cnotmatch '\A/dev/[a-zA-Z0-9_-]+\z' -or !$seen.Add($leaf.Parent)) {
                throw "Missing or duplicate member identity or parent for $($leaf.Name)."
            }
            if ($leaf.Path -cnotmatch '\A/dev/[A-Za-z0-9._+:/-]+\z' -or $leaf.FileSystem -cne 'zfs_member' -or
                $leaf.Partition -notmatch '^[1-9][0-9]*$' -or $leaf.PartUuid -notmatch '\A[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}\z' -or
                !$seen.Add($leaf.PartUuid)) { throw "Missing ZFS partition identity for $($leaf.Name)." }
        }
    }
}

function Get-PmxZfsDiskKey {
    param($Disk)
    # Every value that can affect the operator's choice must survive a reload unchanged.
    @($Disk.Id,$Disk.Wwn,$Disk.Path,$Disk.Model,$Disk.Serial,$Disk.Size,$Disk.Logical,$Disk.Physical,
        $Disk.ReadOnly,$Disk.MajorMinor,$Disk.DiskSeq,$Disk.Bay) | ConvertTo-Json -Compress
}

function Assert-PmxZfsSelection {
    param($Pool,$Pairs,$Candidates)
    Assert-PmxZfsTopology $Pool
    if (!$Pairs.Count) { throw 'Select at least one complete pair.' }
    $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($group in $Pool.Groups) {
        foreach ($leaf in $group.Leaves) { [void]$seen.Add($leaf.Wwn); [void]$seen.Add($leaf.Parent) }
    }
    foreach ($pair in $Pairs) {
        foreach ($disk in $pair.Left,$pair.Right) {
            if (!$disk -or $disk.Wwn -cnotmatch '\A0x[0-9a-f]{16,32}\z' -or $disk.Id -cne "/dev/disk/by-id/wwn-$($disk.Wwn)" -or
                $disk.Path -cnotmatch '\A/dev/[a-zA-Z0-9_-]+\z' -or $disk.MajorMinor -cnotmatch '\A[0-9]+:[0-9]+\z' -or
                $disk.DiskSeq -cnotmatch '\A[1-9][0-9]*\z' -or $disk.ReadOnly -isnot [bool] -or $disk.ReadOnly -or
                !$disk.Serial -or !$disk.Model -or $disk.Size -le 0) { throw 'Incomplete disk identity or read-only disk.' }
            foreach ($key in $disk.Wwn,$disk.Path,$disk.MajorMinor,"serial=$($disk.Serial)","seq=$($disk.DiskSeq)") {
                if (!$seen.Add($key)) { throw "Duplicate or occupied physical disk $($disk.Id)." }
            }
            $live = @($Candidates | Where-Object Id -CEQ $disk.Id)
            if ($live.Count -ne 1 -or $live[0].Eligible -isnot [bool] -or !$live[0].Eligible -or $live[0].Reasons.Count) {
                throw "Disk unavailable or blocked $($disk.Id). $($live.Reasons -join ', ')"
            }
            if ((Get-PmxZfsDiskKey $disk) -cne (Get-PmxZfsDiskKey $live[0])) { throw "Disk evidence changed for $($disk.Id)." }
            if ($disk.Logical -notin 512,1024,2048,4096,8192,16384 -or $disk.Physical -notin 512,1024,2048,4096,8192,16384 -or
                $disk.Logical -gt $disk.Physical -or $disk.Physical -gt (1 -shl $Pool.Groups[0].Ashift)) {
                throw "Sector sizes are incompatible with ashift on $($disk.Id)."
            }
        }
        foreach ($property in 'Size','Logical','Physical') {
            if ($pair.Left.$property -ne $pair.Right.$property) { throw "Pair has incompatible $property values." }
        }
    }
}

function Get-PmxZfsPairKey {
    param($Left,$Right)
    return (@($Left,$Right) | Sort-Object -CaseSensitive) -join '|'
}

function Get-PmxZfsPlanState {
    param($Plan,$Pool)
    $old = $Plan.Before
    foreach ($property in 'Node','Boot','Machine','Name','Guid','BootPool') {
        if ($Pool.$property -cne $old.$property) { throw "Host or pool identity changed ($property)." }
    }
    Assert-PmxZfsTopology $Pool
    $new = @($Pool.Groups | Where-Object Guid -CNotIn $old.Groups.Guid)
    foreach ($original in $old.Groups) {
        $current = @($Pool.Groups | Where-Object Guid -CEQ $original.Guid)
        if ($current.Count -ne 1 -or $current[0].Ashift -ne $original.Ashift) { throw "Original $($original.Name) is missing or ashift changed." }
        foreach ($prior in $original.Leaves) {
            $same = @($current[0].Leaves | Where-Object Guid -CEQ $prior.Guid)
            if ($same.Count -ne 1 -or $same[0].Wwn -cne $prior.Wwn -or $same[0].PartUuid -cne $prior.PartUuid -or
                $same[0].Partition -ne $prior.Partition -or $same[0].Path -cne $prior.Path) {
                throw "Original partition or pairing changed on $($original.Name) at $($prior.Name)."
            }
        }
    }
    if (!$new.Count) { return 'Starting' }
    if ($new.Count -ne $Plan.Pairs.Count) { throw "Partial or unexpected addition. Expected $($Plan.Pairs.Count) new mirrors, found $($new.Count)." }
    foreach ($pair in $Plan.Pairs) {
        $key = Get-PmxZfsPairKey $pair.Left.Wwn $pair.Right.Wwn
        $match = @($new | Where-Object { (Get-PmxZfsPairKey $_.Leaves[0].Wwn $_.Leaves[1].Wwn) -ceq $key })
        if ($match.Count -ne 1) { throw "Expected mirror partners missing or split for $key." }
        foreach ($member in $match[0].Leaves) {
            if ($member.Partition -ne 1) { throw "Unexpected new partition for $($member.Wwn)." }
        }
    }
    if ($Pool.Size -le $old.Size) { throw 'New members found but pool capacity has not increased.' }
    return 'AlreadyApplied'
}

function Get-PmxZfsAddArguments {
    param($Plan,[switch]$Preview)
    'add'
    if ($Preview) { '-nP' }
    '-o'
    "ashift=$($Plan.Before.Groups[0].Ashift)"
    $Plan.Before.Name
    foreach ($pair in $Plan.Pairs) { 'mirror'; $pair.Left.Id; $pair.Right.Id }
}

function Assert-PmxZfsPreview {
    param($Plan,[string]$Text)
    if ($Text -cmatch '[^\x20-\x7e\r\n\t]|\r(?!\n)') { throw 'Malformed native preview.' }
    $rows = @($Text -split '\r?\n' | Where-Object { $_.Length })
    $pool = $Plan.Before
    if ($rows.Count -ne 2 + 3 * ($pool.Groups.Count + $Plan.Pairs.Count) -or
        $rows[0] -cne "would update '$($pool.Name)' to the following configuration:" -or $rows[1] -cne ("`t" + $pool.Name)) {
        throw 'Native preview is incomplete, ambiguous or has a different layout.'
    }
    $expected = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($group in $pool.Groups) { [void]$expected.Add("$($group.Name):$(Get-PmxZfsPairKey $group.Leaves[0].Name $group.Leaves[1].Name)") }
    foreach ($pair in $Plan.Pairs) { [void]$expected.Add("mirror:$(Get-PmxZfsPairKey $pair.Left.Id $pair.Right.Id)") }
    for ($i=2; $i -lt $rows.Count; $i+=3) {
        if ($rows[$i] -cnotmatch '^\t  (mirror(?:-[0-9]+)?)$' -or
            $rows[$i+1] -cnotmatch '^\t    /dev/\S+$' -or $rows[$i+2] -cnotmatch '^\t    /dev/\S+$') { throw 'Malformed native preview.' }
        $key = Get-PmxZfsPairKey $rows[$i+1].Substring(5) $rows[$i+2].Substring(5)
        if (!$expected.Remove("$($rows[$i].Substring(3)):$key")) { throw 'Native preview changed a disk or mirror pairing.' }
    }
    if ($expected.Count) { throw 'Missing mirror in native preview.' }
}
