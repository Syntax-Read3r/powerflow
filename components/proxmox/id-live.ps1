# Domain: Proxmox | File: id-live.ps1
# Purpose: Verify both endpoint and cluster around each fresh read. Never persist observations.
# Functions: Get-PmxIdTargetHash, Assert-PmxIdCluster, Get-PmxIdLive, Find-PmxIdCandidate
# Depends: config.ps1, guest-connection.ps1, resource-pool-read.ps1, id-model.ps1

function Get-PmxIdTargetHash {
    param($Connection)
    Get-PmxGuestHash (@($Connection.Transport,$Connection.Label,$Connection.Target,$Connection.Port) -join '|')
}

function Assert-PmxIdCluster {
    param($Connection,$Binding)
    $reply=Invoke-ProxmoxManagementQuery -Operation cluster-status -Connection $Connection
    if (!$reply.Success -or $reply.Data -isnot [array]) { throw 'Register: Cluster identity unavailable.' }
    $cluster=@($reply.Data | Where-Object type -CEQ cluster)
    $nodes=@($reply.Data | Where-Object type -CEQ node)
    $source=if ($cluster.Count -eq 1) { $cluster[0] } elseif ($reply.Data.Count -eq 1) { $nodes[0] }
    if (!$source -or $source.'cluster-id' -isnot [string] -or
        (Get-PmxGuestHash $source.'cluster-id') -cne $Binding.clusterHash) {
        throw 'Register: Missing or different cluster-id. Live comparison refused.'
    }
    if (!$nodes.Count -or $nodes.Count+$cluster.Count -ne $reply.Data.Count -or
        @($nodes.name | Sort-Object -Unique).Count -ne $nodes.Count -or
        @($nodes | Where-Object local -eq 1).Count -ne 1 -or
        ($cluster.Count -and ($source.quorate -ne 1 -or $source.nodes -ne $nodes.Count)) -or
        @($nodes | Where-Object { !$_.name -or $_.online -ne 1 }).Count) {
        throw 'Register: Cluster status incomplete or stale. Verify quorum and online nodes.'
    }
    $nodes.name | Sort-Object -Unique
}

function Get-PmxIdLive {
    param($Data,$View)
    $binding=$Data.targetBinding
    if (!$binding) { throw 'Register: Confirm this environment during pmx id add or pmx id edit before live checks.' }
    $resolved=Resolve-PmxManagementConnection
    if (!$resolved.Success -or (Get-PmxIdTargetHash $resolved.Connection) -cne $binding.targetHash) {
        throw 'Register: Configured target unavailable or changed. Check pmx config and confirm the environment with pmx id edit.'
    }
    $View.target=ConvertTo-PmxDisplayText $resolved.Connection.Label
    $session=Get-PmxManagementSession -Resolved $resolved
    if (!$session.Success) { throw 'Register: Trusted Proxmox session unavailable.' }
    $watch=[Diagnostics.Stopwatch]::StartNew()
    $members=@(Assert-PmxIdCluster $session.Connection $binding)
    $snapshot=Get-PmxPoolSnapshot $session
    $now=@(Assert-PmxIdCluster $session.Connection $binding)
    if ($watch.Elapsed.TotalSeconds -gt 30 -or ($now -join '/') -cne ($members -join '/')) {
        throw 'Register: Inventory stale or membership changed. Retry the live check.'
    }
    $model=$snapshot.Model
    if (!$model.HasGuests) { throw 'Register: Guest inventory unavailable.' }
    foreach ($guest in $model.Guests) {
        if ($guest.node -cnotin $members) { [void]$model.Warnings.Add('unknown-owner') }
    }
    $View.checkedAt=[datetime]::UtcNow.ToString('o')
    $View.warnings=@($model.Warnings)
    $View.coverage=if ($model.Warnings.Count) { 'partial' } else { 'complete' }
    [pscustomobject]@{Session=$session;Model=$model;Watch=$watch;Members=$members}
}

function Find-PmxIdCandidate {
    param($Register,$Range,$Live,$View)
    if (!$Live -or $View.coverage -ne 'complete') { throw 'Register: Complete fresh inventory required. No suggestion.' }
    $blocked=[Collections.Generic.SortedSet[int]]::new()
    foreach ($entry in $Register.Data.entries) {
        [void]$blocked.Add($entry.vmid)
        if ($entry.sourceId) { [void]$blocked.Add($entry.sourceId) }
    }
    foreach ($vm in $Live.Model.Guests) { [void]$blocked.Add($vm.vmid) }
    $candidate=[int]$Range.first
    $attempts=0
    # Walk only occupied numbers. The upper sentinel also covers an empty block.
    foreach ($limit in @($blocked)+@([int]$Range.last+1)) {
        if ($limit -lt $candidate) { continue }
        while ($candidate -lt $limit -and $candidate -le $Range.last) {
            if (++$attempts -gt 16 -or $Live.Watch.Elapsed.TotalSeconds -gt 30) {
                throw 'Register: Inventory stale or collision limit reached. Check again.'
            }
            $check=Invoke-ProxmoxManagementQuery -Operation next-id -Connection $Live.Session.Connection `
                -Parameters @{Vmid=$candidate} -IdentifyIdCollision
            if (!$check.Success -and $check.FailureKind -eq 'vmid-in-use') { $candidate++; continue }
            if (!$check.Success -or $check.Data -is [array] -or "$($check.Data)" -cne "$candidate") {
                throw 'Register: Targeted availability check inconclusive. No suggestion.'
            }
            $nodes=@(Assert-PmxIdCluster $Live.Session.Connection $Register.Data.targetBinding)
            $latest=Get-PmxIdRegisters | Where-Object { $_.Data.registerId -ceq $Register.Data.registerId }
            if (($nodes -join '/') -cne ($Live.Members -join '/') -or $latest.Raw -cne $Register.Raw -or $Live.Watch.Elapsed.TotalSeconds -gt 30) {
                throw 'Register: The register or inventory changed or expired during the check.'
            }
            $View.checkedAt=[datetime]::UtcNow.ToString('o')
            $View.candidate=$candidate
            $View.message='Unused in Proxmox at last check. Check retained backups before reuse. No reservation made.'
            return
        }
        $candidate=$limit+1
        if ($candidate -gt $Range.last) { break }
    }
    $View.result='exhausted'
    $View.message='No unoccupied ID found in the selected block.'
}
