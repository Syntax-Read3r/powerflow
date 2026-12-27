# ==============================================================================
# PowerFlow — Proxmox Host Views
# ==============================================================================
# Domain   : Proxmox
# File     : components/proxmox/host.ps1
# Purpose  : Proxmox node, storage, guest, and update views
# Functions: Show-PmxPools, Show-PmxGuests, Show-PmxUpdates, Show-PmxDashboard,
#            Show-PmxManagedNodeStatus, Show-PmxManagedStorage, Show-PmxDiscovery
# Depends  : shared.ps1, config.ps1, vm-read.ps1, Proxmox adapter contracts
# ==============================================================================

if (!(Test-Path Function:Get-PmxCapacityReading)) { . "$PSScriptRoot/resource-readings.ps1" }

function Write-PmxCapacityNotes {
    param($Notes,$View)
    foreach ($note in @($Notes | Sort-Object -Unique)) {
        if ($note) { Write-PFLine $note Yellow $View '  ' '  ' }
    }
}

function Write-PmxStorageView {
    param($Inventory,$View,[string]$Node)
    $title=if ($Node) { (Get-PmxReadingName $Node)+$View.Separator+'VM storage' } else { 'Proxmox storage' }
    if ($View.Unicode -and (Get-PFCells $title)+4 -le $View.Width) { $title='🗄  '+$title }
    Write-PFHeading $title $View
    if ($Node) { Write-PFLine 'Enabled storage for VM images' DarkGray $View; Write-Host '' }
    if ($Inventory.Error) { Write-PFLine $Inventory.Error Yellow $View }
    if (!$Inventory.Rows.Count) {
        if (!$Inventory.Error) { Write-PFLine 'No matching storage returned.' '' $View }
        return
    }
    $notes=[Collections.Generic.List[string]]::new()
    $rows=@(foreach ($item in $Inventory.Rows) {
        $capacity=Get-PmxCapacityReading $item 2
        $state=Get-PmxStorageState $item
        if ($capacity.Note) { $notes.Add("$($item.storage)  $($capacity.Note)") }
        ,@($item.storage,(Get-PmxReadingName $item.type),$state,$capacity.Used,$capacity.Available,$capacity.Total,$capacity.Percent)
    })
    Write-PFTable @('Storage ID','Type','State','Used','Available','Total','% used') $rows @(3,4,5,6) $View -HeadingFields 3 -Pairs
    Write-PmxCapacityNotes $notes $View
}

function Show-PmxPools {
    $view=Get-PFView -Width (Get-PmxTextWidth)
    $storage=Get-PmxInventoryView (Get-ProxmoxViewData Storage) storage
    $pools=Get-PmxInventoryView (Get-ProxmoxViewData Zfs) name
    Write-PmxStorageView $storage $view
    Write-Host ''
    Write-PFHeading 'Physical ZFS pools' $view
    Write-PFLine 'Storage entries can share disks. Do not add these totals together.' Secondary $view
    if ($pools.Error) { Write-PFLine $pools.Error Yellow $view }
    if (!$pools.Rows.Count) {
        if (!$pools.Error) { Write-PFLine 'No ZFS pools present.' '' $view }
        return
    }
    $notes=[Collections.Generic.List[string]]::new()
    $rows=@(foreach ($pool in $pools.Rows) {
        $c=Get-PmxCapacityReading $pool 1 alloc size free
        if ($c.Note) { $notes.Add("$($pool.name)  $($c.Note)") }
        $capacity=if ($null -ne $pool.cap -and !$c.Note) { Format-PmxReportedPercent $pool.cap } else { $c.Percent }
        ,@($pool.name,(Get-PmxReadingName $pool.health),$c.Used,$c.Available,$c.Total,$capacity,(Format-PmxReportedPercent $pool.frag))
    })
    Write-PFTable @('Pool','Health','Allocated','Free','Size','Capacity','Fragmentation') $rows @(2,3,4,5,6) $view -HeadingFields 2
    Write-PmxCapacityNotes $notes $view
}

function Show-PmxGuests {
    param([string]$Selector)
    $view=Get-PFView -Width (Get-PmxTextWidth)
    $inventory=Get-PmxInventoryView (Get-ProxmoxViewData Guests) vmid
    if ($inventory.Error) {
        Write-PFLine "Guests  $($inventory.Error)" Yellow $view
        if ($Selector -or !$inventory.Rows.Count) { return }
    }
    $guests=@($inventory.Rows | Sort-Object { [long]$_.vmid })
    if ($Selector) {
        $hits=@($guests | Where-Object { "$($_.vmid)" -eq $Selector -or $_.name -ieq $Selector })
        if ($hits.Count -ne 1) { Write-PFLine "Guest '$Selector' was not found uniquely." Red $view; return }
        $g=$hits[0]
        $kind=if ($g.type -eq 'qemu') { 'VM' } else { 'CT' }
        Write-PFLine "$kind $($g.vmid)  $(Get-PmxReadingName $g.name)" Cyan $view
        Write-PFField 'Node' (Get-PmxReadingName $g.node) '' $view
        Write-PFField 'Status' (Get-PmxReadingName $g.status) '' $view
        Write-PFField 'CPU usage' (Format-PmxReportedPercent $g.cpu -Fraction) '' $view
        Write-PFField 'vCPUs' (Format-PmxCpuReading $g.maxcpu) '' $view
        Write-PFField 'Uptime' (Format-PmxReadingTime $g.uptime) '' $view
        foreach ($entry in @(@('Memory','mem','maxmem'),@('Disk','disk','maxdisk'))) {
            $reading=Get-PmxCapacityReading $g 1 $entry[1] $entry[2] 'unreported'
            Write-PFField "$($entry[0]) used" $reading.Used '' $view
            Write-PFField "$($entry[0]) limit" $reading.Total '' $view
            if ($reading.Note) { Write-PFLine $reading.Note Yellow $view }
        }
        return
    }
    if (!$inventory.Error) { Write-PFLine "Guests  $(Get-PmxRunningSummary $inventory)" Cyan $view }
    $rows=@(foreach ($guest in $guests) {
        $kind=if ($guest.type -eq 'qemu') { 'VM' } else { 'CT' }
        $status=if ($guest.template -eq 1) { 'template' } else { Get-PmxReadingName $guest.status }
        ,@($guest.vmid,$kind,$guest.name,$status,(Format-PmxReportedPercent $guest.cpu -Fraction),(Format-PFCapacity (ConvertTo-PmxReading $guest.mem)))
    })
    Write-PFTable @('ID','Kind','Name','Status','CPU usage','Memory used') $rows @(0,4,5) $view -HeadingFields 3
}

function Show-PmxUpdates {
    $updates = @(Get-ProxmoxUpdates)
    Write-Host ''
    $view=Get-PFView -Width (Get-PmxTextWidth)
    Write-PFHeading "Pending updates  $($updates.Count)" $view
    if (!$updates.Count) {
        Write-PFLine 'No cached updates returned. This view does not run apt update.' Secondary $view '  ' '  '
    } else {
        $arrow=if ($view.Unicode) { '→' } else { '->' }
        foreach ($u in $updates) {
            Write-PFPair $u.Package "$($u.Current) $arrow $($u.Available)" 24 $view Body Secondary
        }
    }
    Write-Host ''
    Write-PFLine 'Read-only. PMX never installs upgrades.' Secondary $view '  ' '  '
}

function Write-PmxNodeView {
    param($Data,[string]$Name,$View)
    $title=(Get-PmxReadingName $Name)+$View.Separator+'Proxmox VE'
    if ($View.Unicode -and (Get-PFCells $title)+4 -le $View.Width) { $title='⚡  '+$title }
    Write-PFHeading $title $View
    Write-PFField 'Version' (Get-PmxReadingName $Data.pveversion) '' $View
    Write-PFField 'Kernel' (Get-PmxReadingName $Data.kversion) '' $View
    Write-PFField 'Uptime' (Format-PmxReadingTime $Data.uptime) '' $View
    Write-PFField 'CPU usage' (Format-PmxReportedPercent $Data.cpu -Fraction) '' $View
    $logical=if ($null -ne $Data.cpuinfo.cpus) { $Data.cpuinfo.cpus } else { $Data.maxcpu }
    Write-PFField 'Logical CPUs' (Format-PmxCpuReading $logical) '' $View
    if ($null -ne $Data.loadavg) {
        $load=foreach ($sample in $Data.loadavg) {
            if ("$sample" -match '^\d+(?:\.\d+)?$') { "$sample" } else { 'Unknown' }
        }
        Write-PFField 'Load average' ($load -join '  ') '' $View
    }
    Write-Host ''
    $notes=[Collections.Generic.List[string]]::new()
    $rows=@(foreach ($entry in @(@('Memory',$Data.memory),@('Root disk',$Data.rootfs))) {
        $nameText,$source=$entry
        $c=Get-PmxCapacityReading $source
        if ($c.Note) { $notes.Add("$nameText  $($c.Note)") }
        if ($null -ne $source.free) { $notes.Add("$nameText  Free  $(Format-PFCapacity (ConvertTo-PmxReading $source.free))") }
        ,@($nameText,$c.Used,$c.Available,$c.Total,$c.Percent)
    })
    Write-PFTable @('Resource','Used','Available','Total','% used') $rows @(1,2,3,4) $View -Pairs
    Write-PmxCapacityNotes $notes $View
    Write-Host ''
    Write-PFField 'VM storage' 'pmx storage list' Cyan $View
}

function Show-PmxDashboard {
    $node=Get-ProxmoxViewData Node
    $view=Get-PFView -Width (Get-PmxTextWidth)
    if (!$node.Success) { Write-PFLine 'Node status unknown. Check access to Proxmox.' Yellow $view; return }
    $guests=Get-PmxInventoryView (Get-ProxmoxViewData Guests) vmid
    $storage=Get-PmxInventoryView (Get-ProxmoxViewData Storage) storage
    $pools=Get-PmxInventoryView (Get-ProxmoxViewData Zfs) name
    Write-PmxNodeView $node.Data $node.Node $view
    Write-PFField 'Guests' (Get-PmxRunningSummary $guests) '' $view
    $states=@(foreach ($row in $storage.Rows) { Get-PmxStorageState $row })
    $summary=if ($storage.Error) { $storage.Error } elseif ($states -like 'Unknown*') { 'Unknown (incomplete state)' }
        else { "$(@($states -eq 'active').Count) active of $($states.Count)" }
    Write-PFField 'Storage' $summary '' $view
    $health=@(foreach ($pool in $pools.Rows) { Get-PmxReadingName $pool.health })
    $summary=if ($pools.Error) { $pools.Error } elseif (!$health.Count) { 'No pools' }
        elseif ($health -contains 'Unknown') { 'Unknown (incomplete health)' }
        elseif ($health -ne 'ONLINE') { "$(@($health -ne 'ONLINE').Count) pool(s) need attention" }
        else { "$($health.Count) pool(s) online" }
    Write-PFField 'ZFS' $summary '' $view
    if ($node.Cluster) {
        $q=switch ([string]$node.Cluster.quorate) {
            { $_ -in '1','True' } { 'quorate' }
            { $_ -in '0','False' } { 'NO QUORUM' }
            default { 'quorum unknown' }
        }
        Write-PFField 'Cluster' "$(Get-PmxReadingName $node.Cluster.name)  $q" $(if ($q -eq 'NO QUORUM') { 'Red' }) $view
    } elseif (!$node.ClusterKnown) { Write-PFField 'Cluster' 'Unknown (query failed)' Yellow $view }
    Write-PFLine 'pmx disks  |  pmx pools  |  pmx guests  |  pmx updates' DarkGray $view '  ' '  '
}

function Get-PmxManagementReadOptions {
    param([object[]]$Arguments = @())
    return (ConvertFrom-PmxArguments -Arguments $Arguments -SwitchOptions (Get-PmxGlobalSwitchMap) -MaxPositionals 0)
}

function Show-PmxManagedNodeStatus {
    param([object[]]$Arguments = @())

    $parsed = Get-PmxManagementReadOptions -Arguments $Arguments
    if (-not $parsed.Success) { Write-Host "❌ $($parsed.Error)" -ForegroundColor Red; return }
    if ($parsed.Options.Help) { Show-PmxHelp; return }
    $session = Get-PmxManagementSession
    if (-not $session.Success) { Write-PmxDisconnectedState -Session $session; return }
    $result = Invoke-ProxmoxManagementQuery -Operation 'node-status' -Connection $session.Connection -Parameters @{ Node = $session.Node }
    if (-not $result.Success) { Write-PmxQueryFailure -Message $result.Error -Diagnostics $result.Diagnostics -Options $parsed.Options; return }
    $mode = Get-PmxOutputMode -Options $parsed.Options -Config $session.Config
    if (-not $mode.Success) { Write-Host "❌ $($mode.Error)" -ForegroundColor Red; return }
    if ($mode.Mode -eq 'json') { Write-PmxJson $result.Data; return }

    Write-PmxNodeView $result.Data $session.Node (Get-PFView -Width (Get-PmxTextWidth))
}

function Show-PmxManagedStorage {
    param([object[]]$Arguments = @())

    $parsed = Get-PmxManagementReadOptions -Arguments $Arguments
    if (-not $parsed.Success) { Write-Host "❌ $($parsed.Error)" -ForegroundColor Red; return }
    if ($parsed.Options.Help) { Show-PmxHelp; return }
    $session = Get-PmxManagementSession
    if (-not $session.Success) { Write-PmxDisconnectedState -Session $session; return }
    $result = Invoke-ProxmoxManagementQuery -Operation 'storage-list' -Connection $session.Connection -Parameters @{ Node = $session.Node }
    if (-not $result.Success) { Write-PmxQueryFailure -Message $result.Error -Diagnostics $result.Diagnostics -Options $parsed.Options; return }
    $storage = @($result.Data)
    $mode = Get-PmxOutputMode -Options $parsed.Options -Config $session.Config
    if (-not $mode.Success) { Write-Host "❌ $($mode.Error)" -ForegroundColor Red; return }
    if ($mode.Mode -eq 'json') { Write-PmxJson $storage; return }

    $inventory=Get-PmxInventoryView $result storage
    Write-PmxStorageView $inventory (Get-PFView -Width (Get-PmxTextWidth)) $session.Node
}

function Show-PmxDiscovery {
    param([object[]]$Arguments = @())

    $parsed = Get-PmxManagementReadOptions -Arguments $Arguments
    if (-not $parsed.Success) { Write-Host "❌ $($parsed.Error)" -ForegroundColor Red; return }
    if ($parsed.Options.Help) { Show-PmxHelp; return }
    $session = Get-PmxManagementSession
    if (-not $session.Success) { Write-PmxDisconnectedState -Session $session; return }

    $version = Invoke-ProxmoxManagementQuery -Operation 'version' -Connection $session.Connection
    $storage = Invoke-ProxmoxManagementQuery -Operation 'storage-list' -Connection $session.Connection -Parameters @{ Node = $session.Node }
    $bridges = Invoke-ProxmoxManagementQuery -Operation 'bridge-list' -Connection $session.Connection -Parameters @{ Node = $session.Node }
    $vms = Get-PmxManagedVmRows -Session $session
    $next = Invoke-ProxmoxManagementQuery -Operation 'next-id' -Connection $session.Connection
    foreach ($check in @($version, $storage, $bridges, $next)) {
        if (-not $check.Success) { Write-Host "❌ Discovery failed: $($check.Error)" -ForegroundColor Red; return }
    }
    if (-not $vms.Success) { Write-Host "❌ Discovery failed: $($vms.Error)" -ForegroundColor Red; return }

    $templates = @($vms.Vms | Where-Object Template | ForEach-Object { [pscustomobject]@{ vmid = $_.VmId; name = $_.Name } })
    $bridgeNames = @($bridges.Data | ForEach-Object { ConvertTo-PmxDisplayText (Get-PmxObjectProperty $_ 'iface' (Get-PmxObjectProperty $_ 'name' '')) } | Where-Object { $_ })
    $storageNames = @($storage.Data | ForEach-Object { ConvertTo-PmxDisplayText (Get-PmxObjectProperty $_ 'storage' '') } | Where-Object { $_ })
    $discovery = [pscustomobject]@{
        Transport   = $session.Connection.Transport
        Target      = $session.Connection.Label
        Version     = Get-PmxObjectProperty $version.Data 'version' "$($version.Data)"
        Nodes       = @($session.Nodes | ForEach-Object { ConvertTo-PmxDisplayText (Get-PmxObjectProperty $_ 'node' '') })
        SelectedNode = $session.Node
        Storage     = $storageNames
        Bridges     = $bridgeNames
        VmIds       = @($vms.Vms.VmId)
        NextVmId    = [int]$next.Data
        Templates   = $templates
    }
    $mode = Get-PmxOutputMode -Options $parsed.Options -Config $session.Config
    if (-not $mode.Success) { Write-Host "❌ $($mode.Error)" -ForegroundColor Red; return }
    if ($mode.Mode -eq 'json') { Write-PmxJson $discovery; return }

    Write-Host ''
    Write-Host '🔎 PROXMOX DISCOVERY' -ForegroundColor Cyan
    Write-Host '──────────────────────────────────────────────────────────────' -ForegroundColor DarkGray
    Write-PmxField 'Transport' "$($discovery.Transport) → $($discovery.Target)"
    Write-PmxField 'Version' (ConvertTo-PmxDisplayText $discovery.Version)
    Write-PmxField 'Nodes' (@($discovery.Nodes) -join ', ')
    Write-PmxField 'Selected node' (ConvertTo-PmxDisplayText $discovery.SelectedNode)
    Write-PmxField 'Storage' $(if ($storageNames.Count) { $storageNames -join ', ' } else { 'none' })
    Write-PmxField 'Bridges' $(if ($bridgeNames.Count) { $bridgeNames -join ', ' } else { 'none' })
    Write-PmxField 'VMs' "$($vms.Vms.Count) existing · next ID $($discovery.NextVmId)"
    Write-PmxField 'Templates' $(if ($templates.Count) { @($templates | ForEach-Object { "$($_.vmid) $($_.name)" }) -join ', ' } else { 'none' })
    Write-Host ''
}
