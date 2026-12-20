# Domain: Proxmox | File: resource-pool-model.ps1
# Purpose: Join visible resources without losing empty pools or inventing membership.
# Functions: New-PmxPoolModel, Get-PmxPoolTotals, Get-PmxPoolMembers and hierarchy helpers
# Depends: shared.ps1, resource-pool-catalog.ps1

function Get-PmxPoolParent {
    param([string]$Id)
    $slash = $Id.LastIndexOf('/')
    if ($slash -gt 0) { return $Id.Substring(0,$slash) }
    return $null
}

function Get-PmxPoolOrderedIds {
    param($Children,[string]$Parent='')
    if (!$Children.ContainsKey($Parent)) { return }
    foreach ($id in $Children[$Parent]) {
        $id
        Get-PmxPoolOrderedIds $Children $id
    }
}

function Get-PmxPoolTotals {
    param([array]$Guests,[bool]$Known)
    $counts = [ordered]@{ guests=0; templates=0; running=0; stopped=0; other=0; unknown=0 }
    if (!$Known) {
        foreach ($key in @($counts.Keys)) { $counts[$key] = $null }
    } else {
        foreach ($vm in $Guests) {
            $counts.guests++
            if ($vm.template) { $counts.templates++ }
            elseif ($null -eq $vm.template -or $vm.status -eq 'unknown') { $counts.unknown++ }
            elseif ($vm.status -in 'running','stopped') { $counts[$vm.status]++ }
            else { $counts.other++ }
        }
    }
    return [pscustomobject]$counts
}

function New-PmxPoolModel {
    param($Index,$Inventory,[bool]$FullVisibility)
    $warnings = [Collections.Generic.SortedSet[string]]::new([StringComparer]::Ordinal)
    $pools = [Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
    $children = [Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
    $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $byId = @{}
    $hasIndex = $Index.Success -and $Index.Data -is [array]
    $hasGuests = $Inventory.Success -and $Inventory.Data -is [array]
    if (!$FullVisibility -and ($hasIndex -or $hasGuests)) { [void]$warnings.Add('visibility-limited') }
    if (!$hasIndex) { [void]$warnings.Add('pool-index-unavailable') }
    if (!$hasGuests) { [void]$warnings.Add('guest-inventory-unavailable') }
    if ($hasIndex) {
        foreach ($row in $Index.Data) {
            $id = $row.poolid
            if (!(Test-PmxPoolId $id) -or $pools.ContainsKey($id)) {
                [void]$warnings.Add('invalid-pool-index')
                continue
            }
            $pools[$id] = [pscustomobject][ordered]@{
                poolId=$id; parentId=(Get-PmxPoolParent $id); depth=$id.Split('/').Length
                directGuestCount=$(if ($hasGuests) { 0 }); subtreeGuestCount=$(if ($hasGuests) { 0 })
            }
            # Missing ancestors participate only in ordering and presentation.
            for ($path=$id; $path -and $seen.Add($path); $path=$parent) {
                $parent = [string](Get-PmxPoolParent $path)
                if (!$children.ContainsKey($parent)) {
                    $children[$parent] = [Collections.Generic.SortedSet[string]]::new([StringComparer]::Ordinal)
                }
                [void]$children[$parent].Add($path)
            }
        }
        if ($seen.Count -ne $pools.psbase.Count) { [void]$warnings.Add('ancestor-unavailable') }
    }
    $orderedIds = @(Get-PmxPoolOrderedIds $children)
    $canInferUnassigned = $hasIndex -and $FullVisibility -and !$warnings.Count
    if ($hasGuests) {
        foreach ($row in $Inventory.Data) {
            if ($row.vmid -is [array] -or "$($row.vmid)" -cnotmatch '\A[1-9][0-9]{2,8}\z') { [void]$warnings.Add('invalid-guest'); continue }
            $vmid = [int]$row.vmid
            $kind = $row.type
            if ($byId.ContainsKey($vmid) -or $kind -isnot [string] -or $kind -cnotin @('qemu','lxc') -or
                ($row.PSObject.Properties['id'] -and ($row.id -isnot [string] -or $row.id -cne "$kind/$vmid"))) {
                [void]$warnings.Add('conflicting-guest-identity')
                $byId[$vmid] = [pscustomobject][ordered]@{vmid=$vmid;type='unknown';name=$null;node=$null;template=$null;status='unknown';membership='unknown';poolId=$null}
                continue
            }
            $template = $null
            if ($row.template -isnot [array] -and "$($row.template)" -in @('1','0','true','false')) {
                $template = "$($row.template)" -in @('1','true')
            }
            $name = if ($row.name -is [string] -and $row.name -cmatch '\A[A-Za-z0-9][A-Za-z0-9._-]*\z') { $row.name }
            $node = if ($row.node -is [string] -and $row.node -cmatch '\A[A-Za-z0-9][A-Za-z0-9._-]*\z') { $row.node }
            $status = if ($row.status -is [string] -and $row.status -cin @('running','stopped','paused','suspended','prelaunch','migrating','other')) { $row.status } else { 'unknown' }
            $pool = $null
            $state = 'unknown'
            if ($row.pool -is [string] -and $pools.ContainsKey($row.pool)) {
                $pool = $row.pool
                $state = 'assigned'
            } elseif ($null -eq $row.PSObject.Properties['pool'] -and $canInferUnassigned) {
                $state = 'unassigned'
            } else { [void]$warnings.Add('membership-unknown') }
            $byId[$vmid] = [pscustomobject][ordered]@{
                vmid=$vmid; type=$kind; name=$name; node=$node; template=$template
                status=$status; membership=$state; poolId=$pool
            }
        }
    }
    $guests = @($byId.Values | Sort-Object vmid)
    foreach ($vm in $guests) {
        if (!$vm.poolId) { continue }
        $pools[$vm.poolId].directGuestCount++
        for ($path=$vm.poolId; $path; $path=Get-PmxPoolParent $path) {
            if ($pools.ContainsKey($path)) { $pools[$path].subtreeGuestCount++ }
        }
    }
    [pscustomobject]@{
        Pools=$pools; OrderedIds=$orderedIds; Guests=$guests; ById=$byId
        HasGuests=$hasGuests; HasIndex=$hasIndex; Warnings=$warnings
    }
}

function Get-PmxPoolMembers {
    param($Model,[string]$PoolId,$Result)
    if (!$Result.Success -or $Result.Data -isnot [array] -or $Result.Data.Count -ne 1) { return }
    $detail = $Result.Data[0]
    if ($detail.poolid -isnot [string] -or $detail.poolid -cne $PoolId -or $detail.members -isnot [array]) { return }
    $ids = [Collections.Generic.HashSet[int]]::new()
    $storage = 0
    $other = 0
    $consistent = $true
    foreach ($member in $detail.members) {
        if ($member.type -isnot [string] -or !$member.type) { return }
        if ($member.type -cnotin @('qemu','lxc')) {
            if ($null -ne $member.vmid -or $member.id -match '^(qemu|lxc)/') { return }
            if ($member.type -ceq 'storage') { $storage++ } else { $other++ }
            continue
        }
        if ($member.vmid -is [array] -or "$($member.vmid)" -cnotmatch '\A[1-9][0-9]{2,8}\z') { return }
        $id = [int]$member.vmid
        $guest = $Model.ById[$id]
        if (!$guest -or $guest.poolId -cne $PoolId -or $guest.type -cne $member.type -or
            ($member.PSObject.Properties['id'] -and ($member.id -isnot [string] -or $member.id -cne "$($guest.type)/$id")) -or
            ($member.PSObject.Properties['node'] -and ($member.node -isnot [string] -or $member.node -cne $guest.node)) -or
            ($member.PSObject.Properties['name'] -and ($member.name -isnot [string] -or $member.name -cne $guest.name)) -or
            ($member.PSObject.Properties['template'] -and ($member.template -is [array] -or $null -eq $guest.template -or
                "$($member.template)" -notin @("$([int]$guest.template)","$($guest.template)"))) -or
            !$ids.Add($id)) { $consistent = $false }
    }
    if ($ids.Count -ne $Model.Pools[$PoolId].directGuestCount) { $consistent = $false }
    [pscustomobject]@{ Consistent=$consistent; GuestIds=$ids; Storage=$storage; Other=$other }
}
