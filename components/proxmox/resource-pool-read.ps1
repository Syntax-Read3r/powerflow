# Domain: Proxmox | File: resource-pool-read.ps1
# Purpose: Read one point-in-time cluster view and render the same data as text or JSON.
# Functions: Get-PmxPoolSnapshot, Get-PmxPoolView, Write-PmxPoolTable, Show-PmxPoolInventory
# Depends: resource-pool-model.ps1, config.ps1, Proxmox management adapters

function Get-PmxPoolSnapshot {
    param($Session)
    $index = $inventory = $null
    if ($Session.Success) {
        $index = Invoke-ProxmoxManagementQuery -Operation resource-pool-list -Connection $Session.Connection
        if ($index.FailureKind -notin @('authentication-required','host-key','unreachable')) {
            $inventory = Invoke-ProxmoxManagementQuery -Operation resource-pool-vms -Connection $Session.Connection
        }
    }
    # Local management requires UID 0 at the adapter. For SSH require an explicit
    # root login and successful native reads. Never infer coverage from row count.
    $full = $Session.Success -and ($Session.Connection.Transport -eq 'local' -or
        ($Session.Connection.Transport -eq 'ssh' -and $Session.Connection.Target -cmatch '\Aroot@'))
    $model = New-PmxPoolModel $index $inventory $full
    if (!$Session.Success) { [void]$model.Warnings.Add('session-unavailable') }
    foreach ($reply in $Session,$index,$inventory) {
        if (!$reply -or $reply.Success) { continue }
        if ($reply.FailureKind -in @('authentication-required','host-key','unreachable','permission-denied','invalid-document')) {
            [void]$model.Warnings.Add($reply.FailureKind)
        } elseif ($reply.Error -match 'permission denied|permission check failed|not authorized|access denied') {
            [void]$model.Warnings.Add('permission-denied')
        }
    }
    $commands = @($index.NativeCommand,$inventory.NativeCommand | Where-Object { $_ })
    [pscustomobject]@{ Model=$model; Commands=$commands; Inventory=$inventory.Data }
}

function Get-PmxPoolView {
    param($Session,[string]$View,[string]$PoolId,$Options)
    $script:PmxVisiblePools=$null
    $snapshot = Get-PmxPoolSnapshot $Session
    $model = $snapshot.Model
    if (!$model.Warnings.Count -and $model.HasIndex) {
        $script:PmxVisiblePools=@{Expires=[datetime]::UtcNow.AddSeconds(30); Paths=$model.OrderedIds}
    }
    $ids = $model.OrderedIds
    $guests = $model.Guests
    $known = $model.HasGuests
    $others = $selected = $null
    $unavailable = !$model.HasIndex -and !$model.HasGuests
    if ($View -eq 'status') {
        $lookup=Find-PmxPoolPath $model $PoolId $Options
        if ($lookup.Error) { $PoolId='' }
        elseif ($lookup.Path) { $PoolId=$lookup.Path }
        $selected = $PoolId
        if (!$model.Pools.ContainsKey($PoolId)) {
            if ($model.HasIndex) { [void]$model.Warnings.Add('pool-not-found-or-not-visible') }
            $known = $false
            $unavailable = $true
            $ids = $guests = @()
        } else {
            $ids = @($ids | Where-Object { $_ -ceq $PoolId -or $_.StartsWith("$PoolId/",[StringComparison]::Ordinal) })
            $guests = @($guests | Where-Object { $_.poolId -and ($_.poolId -ceq $PoolId -or $_.poolId.StartsWith("$PoolId/",[StringComparison]::Ordinal)) })
            $detail = Invoke-ProxmoxManagementQuery resource-pool-get $Session.Connection @{PoolId=$PoolId}
            if ($detail.NativeCommand) { $snapshot.Commands += $detail.NativeCommand }
            $members = Get-PmxPoolMembers $model $PoolId $detail
            if (!$members) { [void]$model.Warnings.Add('detail-unavailable') }
            else {
                $others = [pscustomobject]@{storage=$members.Storage; other=$members.Other}
                if (!$members.Consistent) { [void]$model.Warnings.Add('membership-inconsistent') }
            }
        }
    }
    $coverage = if ($unavailable) { 'unavailable' } elseif ($model.Warnings.Count) { 'partial' } else { 'complete' }
    $data = [ordered]@{
        schemaVersion=1; view=$View; scope='cluster'; coverage=$coverage; selectedPoolId=$selected
        pools=@(foreach ($id in $ids) { if ($model.Pools.ContainsKey($id)) { $model.Pools[$id] } })
        guests=@(); totals=(Get-PmxPoolTotals $guests $known)
        directOtherMembers=$others; warnings=@($model.Warnings)
    }
    if ($lookup.Error -and $View -eq 'status') { $data.selectionError=$lookup.Error }
    if ($View -ne 'list') { $data.guests = @($guests) }
    if ($Options.ShowNative) { $data.nativeCommands = $snapshot.Commands }
    if ($Options.Explain) {
        $data.explanation = 'Direct counts include guests assigned to that exact path. Subtree counts include children. Templates are separate from running and stopped workloads.'
    }
    if ($View -eq 'tree' -and ($Options.Storage -or $Options.Memory -or $Options.Cpu)) {
        Add-PmxTreeMetrics $data $Session $snapshot.Inventory $Options
    }
    [pscustomobject]$data
}

function Write-PmxPoolGuest {
    param($Guest,[string]$Indent)
    $type = $Guest.type.ToUpperInvariant()
    if ($Guest.template) { $type += ' template' }
    elseif ($null -eq $Guest.template) { $type += ' (template unknown)' }
    $name = if ($Guest.name) { $Guest.name } else { '(unnamed)' }
    $node = if ($Guest.node) { $Guest.node } else { 'unknown node' }
    $identity = "$Indent- $($Guest.vmid)  $type  $($Guest.status)"
    $location = "$name  @ $node"
    $view=Get-PFView -Width (Get-PmxTextWidth)
    if ((Get-PFCells "$identity  $location") -gt $view.Width) {
        Write-PFLine $identity '' $view '' "$Indent  "
        Write-PFLine $location '' $view "$Indent  " "$Indent  "
    } else { Write-PFLine "$identity  $location" '' $view }
}

function Get-PmxPoolWarnings {
    param($Data)
    if ($Data.coverage -eq 'partial') { '  Observed counts only. Some resources may be hidden.' }
    foreach ($warning in $Data.warnings) {
        $message = switch ($warning) {
            'pool-not-found-or-not-visible' { 'Pool not found or not visible.' }
            'session-unavailable' { 'Check pmx config validate and the selected node.' }
            'authentication-required' { 'SSH authentication failed. Check the saved alias.' }
            'host-key' { 'SSH host key verification failed.' }
            'permission-denied' { 'Permission denied. Check inventory access.' }
            'invalid-document' { 'The server returned malformed or incomplete data.' }
            default { $warning.Replace('-',' ') }
        }
        "  Warning: $message"
    }
}

function Write-PmxPoolTable {
    param($Data)
    $title = if ($Data.selectedPoolId) { "Pool $($Data.selectedPoolId)" } else { 'Resource pools' }
    Write-Host "$title  |  cluster  |  $($Data.coverage)" -ForegroundColor Cyan
    foreach ($warning in Get-PmxPoolWarnings $Data) { Write-Host $warning -ForegroundColor Yellow }
    if ($Data.coverage -ne 'unavailable') {
        if (!$Data.pools.Count -and 'pool-index-unavailable' -notin $Data.warnings) { Write-Host '  No visible resource pools.' }
        $groups = [Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
        foreach ($vm in $Data.guests) {
            $key = if ($vm.poolId) { $vm.poolId } else { "/$($vm.membership)" }
            if (!$groups.ContainsKey($key)) { $groups[$key] = [Collections.Generic.List[object]]::new() }
            $groups[$key].Add($vm)
        }
        $printed = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
        $baseDepth = if ($Data.selectedPoolId) { $Data.selectedPoolId.Split('/').Length } else { 1 }
        $list = $Data.view -eq 'list'
        if ($list) { Write-Host '  Direct  Subtree  Pool ID' -ForegroundColor Cyan }
        foreach ($pool in $Data.pools) {
            $direct = $pool.directGuestCount
            $total = $pool.subtreeGuestCount
            if ($null -eq $direct) { $direct = $total = '?' }
            if ($list) {
                Write-PFLine ('  {0,6}  {1,7}  {2}' -f $direct,$total,$pool.poolId) '' (Get-PFView -Width (Get-PmxTextWidth)) '' '    '
                continue
            }
            $parts = $pool.poolId.Split('/')
            for ($level=$baseDepth; $level -lt $pool.depth; $level++) {
                $ancestor = $parts[0..($level-1)] -join '/'
                if ($printed.Add($ancestor)) { Write-Host ('  ' * ($level-$baseDepth) + "$ancestor [unavailable]") -ForegroundColor Yellow }
            }
            [void]$printed.Add($pool.poolId)
            $indent = '  ' * ($pool.depth - $baseDepth)
            $label = if ($pool.depth -eq $baseDepth) { $pool.poolId } else { $parts[-1] }
            Write-Host "$indent$label  [$direct direct / $total subtree]" -ForegroundColor Cyan
            if ($pool.poolId -ceq $Data.selectedPoolId) {
                if ($Data.directOtherMembers) { Write-Host "  Direct storage $($Data.directOtherMembers.storage)  |  other $($Data.directOtherMembers.other)" }
                else { Write-Host '  Direct storage and other members unknown' }
            }
            if ($groups.ContainsKey($pool.poolId)) {
                foreach ($vm in $groups[$pool.poolId]) { Write-PmxPoolGuest $vm "$indent  " }
            }
        }
        foreach ($key in '/unassigned','/unknown') {
            if (!$groups.ContainsKey($key)) { continue }
            Write-Host $(if ($key -eq '/unknown') { 'Membership unknown' } else { 'Unassigned' }) -ForegroundColor Yellow
            foreach ($vm in $groups[$key]) { Write-PmxPoolGuest $vm '  ' }
        }
        $n = $Data.totals
        if ($null -eq $n.guests) { Write-Host 'Guest counts unknown.' }
        else {
            $scope = if ($Data.selectedPoolId) { 'Branch' } else { 'Cluster' }
            $guestWord = if ($n.guests -eq 1) { 'guest' } else { 'guests' }
            $templateWord = if ($n.templates -eq 1) { 'template' } else { 'templates' }
            Write-Host "$scope  $($n.guests) $guestWord  |  $($n.templates) $templateWord"
            Write-Host "  $($n.running) running  $($n.stopped) stopped  $($n.other) other  $($n.unknown) unknown"
        }
    }
    if ($Data.explanation) { Write-Host $Data.explanation }
    foreach ($line in $Data.nativeCommands) { Write-Host "  $line" -ForegroundColor DarkGray }
}

function Show-PmxPoolInventory {
    param([string]$View,[string]$PoolId,$Options)
    $session = Get-PmxManagementSession
    $mode = Get-PmxOutputMode -Options $Options -Config $session.Config
    if ($mode.Mode -eq 'json') { $Options.Json=$true }
    $data = Get-PmxPoolView $session $View $PoolId $Options
    if ($mode.Mode -eq 'json') { Write-PmxJson $data }
    elseif ($data.selectionError) { Write-Host $data.selectionError -ForegroundColor Yellow }
    elseif ($View -eq 'tree') { Write-PmxPoolTree $data }
    else { Write-PmxPoolTable $data }
}
