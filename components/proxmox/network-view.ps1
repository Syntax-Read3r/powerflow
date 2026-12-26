# ==============================================================================
# PowerFlow — Proxmox VM Network Views
# ==============================================================================
# Domain   : Proxmox
# File     : components/proxmox/network-view.ps1
# Purpose  : Build stable JSON contracts and render VM network tables
# Functions: ConvertTo-PmxVmNetworkContract, ConvertTo-PmxVmNetworkListContract,
#            Show-PmxVmNetworkResult, Show-PmxVmNetworkListResult
# Depends  : shared.ps1
# ==============================================================================

function ConvertTo-PmxNetworkAdapterContract {
    param($Adapter)
    return [pscustomobject][ordered]@{
        adapter            = $Adapter.Adapter
        model              = $Adapter.Model
        bridge             = $Adapter.Bridge
        mac_address        = $Adapter.MacAddress
        firewall           = $Adapter.Firewall
        vlan               = $Adapter.Vlan
        link               = $Adapter.Link
        rate_limit_mbps    = $Adapter.RateLimitMbps
        mtu                = $Adapter.Mtu
        matched_interfaces = @($Adapter.MatchedInterfaces)
    }
}

function ConvertTo-PmxNetworkStatsContract {
    param($Stats)
    if ($null -eq $Stats) { return $null }
    return [pscustomobject][ordered]@{
        rx_bytes   = $Stats.RxBytes
        rx_packets = $Stats.RxPackets
        rx_errors  = $Stats.RxErrors
        rx_dropped = $Stats.RxDropped
        tx_bytes   = $Stats.TxBytes
        tx_packets = $Stats.TxPackets
        tx_errors  = $Stats.TxErrors
        tx_dropped = $Stats.TxDropped
    }
}

function ConvertTo-PmxNetworkInterfaceContract {
    param($Interface, [ValidateSet('combined', 'addresses', 'stats')][string]$View)

    $addresses = if ($View -eq 'stats') { @() } else { @($Interface.Addresses | ForEach-Object {
        [pscustomobject][ordered]@{
            address = $_.Address; prefix = $_.Prefix; cidr = $_.Cidr; type = $_.Type
            scope = $_.Scope; valid = $_.Valid
        }
    }) }
    return [pscustomobject][ordered]@{
        name            = $Interface.Name
        mac_address     = $Interface.MacAddress
        matched_adapter = $Interface.MatchedAdapter
        addresses       = $addresses
        stats           = if ($View -eq 'stats') { ConvertTo-PmxNetworkStatsContract $Interface.Stats } else { $null }
    }
}

function ConvertTo-PmxVmNetworkContract {
    param(
        [Parameter(Mandatory)]$Model,
        [ValidateSet('combined', 'adapters', 'addresses', 'stats')][string]$View,
        [switch]$ShowNative,
        [switch]$Explain
    )

    $includeAdapters = $View -in @('combined', 'adapters')
    $includeInterfaces = $View -in @('combined', 'addresses', 'stats')
    return [pscustomobject][ordered]@{
        schema_version    = '1.0'
        command           = "pmx vm network$(if ($View -ne 'combined') { " $View" })"
        generated_at      = $Model.GeneratedAt
        node              = $Model.Vm.Node
        vm                = [pscustomobject][ordered]@{
            vmid = $Model.Vm.VmId; name = $Model.Vm.Name; status = $Model.Vm.Status
            template = [bool]$Model.Vm.Template
        }
        agent             = [pscustomobject][ordered]@{
            configured = [bool]$Model.Agent.Configured
            available  = [bool]$Model.Agent.Available
            status     = $Model.Agent.Status
            reason     = $Model.Agent.Reason
        }
        adapters          = if ($includeAdapters) { @($Model.Adapters | ForEach-Object { ConvertTo-PmxNetworkAdapterContract $_ }) } else { @() }
        interfaces        = if ($includeInterfaces) { @($Model.Interfaces | ForEach-Object { ConvertTo-PmxNetworkInterfaceContract $_ $View }) } else { @() }
        address_selection = if ($View -in @('combined', 'addresses')) {
            [pscustomobject][ordered]@{
                primary_candidate = $Model.AddressSelection.PrimaryCandidate
                candidates        = @($Model.AddressSelection.Candidates)
                inferred          = [bool]$Model.AddressSelection.Inferred
                reason            = $Model.AddressSelection.Reason
            }
        } else { $null }
        sources           = [pscustomobject][ordered]@{
            configured = [pscustomobject][ordered]@{
                available = [bool]$Model.Sources.Configured.Available
                native_command = if ($ShowNative) { $Model.Sources.Configured.NativeCommand } else { $null }
            }
            vm_reported = [pscustomobject][ordered]@{
                available = [bool]$Model.Sources.VmReported.Available
                native_command = if ($ShowNative) { $Model.Sources.VmReported.NativeCommand } else { $null }
            }
        }
        warnings          = @($Model.Warnings)
        explanations      = if ($Explain) { @($Model.Explanations) } else { @() }
    }
}

function ConvertTo-PmxVmNetworkListContract {
    param([Parameter(Mandatory)]$Model, [switch]$ShowNative, [switch]$Explain)
    return [pscustomobject][ordered]@{
        schema_version = '1.0'
        command        = 'pmx vm network list'
        generated_at   = $Model.GeneratedAt
        node           = $Model.Node
        vms            = @($Model.Vms | ForEach-Object {
            ConvertTo-PmxVmNetworkContract -Model $_ -View combined -ShowNative:$ShowNative -Explain:$Explain
        })
        warnings       = @($Model.Warnings)
    }
}

function Write-PmxVmNetworkIdentity {
    param($Model, [string]$Title)
    Write-Host ''
    Write-PFLine "$Title  $($Model.Vm.VmId) $($Model.Vm.Name)" Cyan (Get-PFView -Width (Get-PmxTextWidth))

    Write-PmxField 'Status' (ConvertTo-PmxDisplayText $Model.Vm.Status) $(if ($Model.Vm.Status -eq 'running') { 'Green' } else { 'Yellow' })
    # The Reason is printed beside the state, because a state alone is what made this a dead
    # end: "Agent unavailable" told the user it had not worked and nothing about what to do.
    # PF-UX-003 asked for the cause to stay visible, so it is on the same line.
    $agentText = ConvertTo-PmxDisplayText $Model.Agent.Status
    if ($Model.Agent.Reason -and -not $Model.Agent.Available) {
        $agentText += "  -  $(ConvertTo-PmxDisplayText $Model.Agent.Reason)"
    }
    Write-PmxField 'Agent' $agentText $(if ($Model.Agent.Available) { 'Green' } else { 'Yellow' })
}

function Show-PmxNetworkAdapterTable {
    param([object[]]$Adapters = @())
    Write-Host ''
    $view=Get-PFView -Width (Get-PmxTextWidth)
    Write-PFLine '  VIRTUAL ADAPTERS' Cyan $view
    if (!$Adapters.Count) { Write-PFLine '  No configured virtual adapters.' DarkGray $view; return }
    $rows=@(foreach ($adapter in $Adapters) {
        $firewall=if ($null -eq $adapter.Firewall) { 'Unknown' } elseif ($adapter.Firewall) { 'on' } else { 'off' }
        ,@($adapter.Adapter,$adapter.Model,$adapter.Bridge,$adapter.MacAddress,$firewall,$adapter.Vlan,$adapter.Link)
    })
    Write-PFTable @('Adapter','Model','Bridge','MAC address','Firewall','VLAN','Link') $rows @(5) $view -LabelHeading
}

function Show-PmxNetworkAddressTable {
    param([object[]]$Interfaces = @())
    Write-Host ''
    $view=Get-PFView -Width (Get-PmxTextWidth)
    Write-PFLine '  VM ADDRESSES' Cyan $view
    $rows=@(foreach ($interface in $Interfaces) {
        foreach ($address in $interface.Addresses) {
            ,@($interface.Name,$address.Cidr,$address.Type,$address.Scope,$interface.MatchedAdapter)
        }
    })
    if (!$rows.Count) { Write-PFLine '  No addresses match the selected filters.' DarkGray $view; return }
    Write-PFTable @('Interface','Address','Type','Scope','Adapter') $rows @() $view -LabelHeading
}

function Format-PmxNetworkCounter {
    param($Value, [switch]$Bytes)
    if ($null -eq $Value) { return 'Unknown' }
    if ($Bytes) { return Format-PFCapacity $Value }
    return ([long]$Value).ToString('N0')
}

function Get-PmxNetworkCounterSum {
    param($First, $Second)
    if ($null -eq $First -or $null -eq $Second -or $First -gt ([long]::MaxValue-$Second)) { return $null }
    return [long]$First+[long]$Second
}

function Show-PmxNetworkStatsTable {
    param([object[]]$Interfaces = @())
    Write-Host ''
    $view=Get-PFView -Width (Get-PmxTextWidth)
    Write-PFLine '  NETWORK STATS' Cyan $view
    $rows=@(foreach ($interface in $Interfaces) {
        $stats=$interface.Stats
        if ($null -eq $stats) { continue }
        $errors=Get-PmxNetworkCounterSum $stats.RxErrors $stats.TxErrors
        $dropped=Get-PmxNetworkCounterSum $stats.RxDropped $stats.TxDropped
        ,@($interface.Name,(Format-PmxNetworkCounter $stats.RxBytes -Bytes),
            (Format-PmxNetworkCounter $stats.RxPackets),(Format-PmxNetworkCounter $stats.TxBytes -Bytes),
            (Format-PmxNetworkCounter $stats.TxPackets),(Format-PmxNetworkCounter $errors),(Format-PmxNetworkCounter $dropped))
    })
    if (!$rows.Count) { Write-PFLine '  Traffic counters are unavailable.' DarkGray $view; return }
    Write-PFTable @('Interface','RX bytes','RX packets','TX bytes','TX packets','Errors','Dropped') $rows @(1,2,3,4,5,6) $view -LabelHeading
}

function Show-PmxVmNetworkResult {
    param(
        [Parameter(Mandatory)]$Model,
        [ValidateSet('combined', 'adapters', 'addresses', 'stats')][string]$View,
        [switch]$ShowNative,
        [switch]$Explain
    )

    $title = switch ($View) { 'adapters' { 'VM ADAPTERS' }; 'addresses' { 'VM ADDRESSES' }; 'stats' { 'VM NETWORK STATS' }; default { 'VM NETWORK' } }
    Write-PmxVmNetworkIdentity -Model $Model -Title $title
    if ($View -in @('combined', 'adapters')) { Show-PmxNetworkAdapterTable $Model.Adapters }
    if ($View -in @('combined', 'addresses')) {
        Show-PmxNetworkAddressTable $Model.Interfaces
        Write-Host ''
        Write-PmxField 'Primary candidate' $(if ($Model.AddressSelection.PrimaryCandidate) { $Model.AddressSelection.PrimaryCandidate } else { '—' })
    }
    if ($View -eq 'stats') { Show-PmxNetworkStatsTable $Model.Interfaces }
    foreach ($warning in @($Model.Warnings)) { Write-PFLine "Warning  $warning" Yellow (Get-PFView -Width (Get-PmxTextWidth)) }
    if ($Explain) { foreach ($line in @($Model.Explanations)) { Write-PFLine $line DarkGray (Get-PFView -Width (Get-PmxTextWidth)) } }
    if ($ShowNative) {
        if ($View -in @('combined', 'adapters') -and $Model.Sources.Configured.NativeCommand) { Write-PmxField 'Native read' $Model.Sources.Configured.NativeCommand DarkGray }
        if ($View -in @('combined', 'addresses', 'stats') -and $Model.Sources.VmReported.NativeCommand) { Write-PmxField 'Native read' $Model.Sources.VmReported.NativeCommand DarkGray }
    }
    Write-Host ''
}

function Show-PmxVmNetworkListResult {
    param([Parameter(Mandatory)]$Model, [switch]$ShowNative, [switch]$Explain, [switch]$IPv6Only)
    Write-Host ''
    $view=Get-PFView -Width (Get-PmxTextWidth)
    Write-PFLine "VM NETWORKS  $($Model.Vms.Count) VMs" Cyan $view
    $rows=@(

    foreach ($vmModel in @($Model.Vms)) {
        $adapterRows = @($vmModel.Adapters)
        if (-not $adapterRows.Count) { $adapterRows = @($null) }
        foreach ($adapter in $adapterRows) {
            $address = @($vmModel.Interfaces | Where-Object { -not $adapter -or $_.MatchedAdapter -ceq $adapter.Adapter } |
                ForEach-Object Addresses | Where-Object { $_.Type -eq $(if ($IPv6Only) { 'IPv6' } else { 'IPv4' }) -and $_.Scope -notin @('loopback', 'unspecified') } |
                Select-Object -First 1)
            ,@($vmModel.Vm.VmId,
                $vmModel.Vm.Name, $(if ($vmModel.Vm.Template) { 'template' } else { $vmModel.Vm.Status }),
                $(if ($adapter) { $adapter.Adapter } else { '—' }),
                $(if ($adapter -and $adapter.Bridge) { $adapter.Bridge } else { '—' }),
                $(if ($address.Count) { $address[0].Address } else { '—' }), $vmModel.Agent.Status)
        }
    })
    $family=if ($IPv6Only) { 'IPv6' } else { 'IPv4' }
    Write-PFTable @('VMID','Name','Status','Adapter','Bridge',$family,'Agent') $rows @(0) $view -HeadingFields 2 -LabelHeading
    foreach ($warning in @($Model.Warnings)) { Write-PFLine "Warning  $warning" Yellow (Get-PFView -Width (Get-PmxTextWidth)) }
    if ($Explain) { Write-PFLine 'VM addresses come from the guest agent. Missing addresses remain unknown.' DarkGray $view '  ' '  ' }
    if ($ShowNative) { Write-PFLine 'Native reads are included only in JSON for the multi-VM view. Use a focused VM command for details.' DarkGray $view '  ' '  ' }
    Write-Host ''
}
