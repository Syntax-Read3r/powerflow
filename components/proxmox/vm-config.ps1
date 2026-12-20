# Project only the settings we can describe safely. Never mutate the internal
# objects used for digest checks or return an unfiltered nested device string.
function Get-PmxVisibleSetting {
    param([string]$Key,$Value)
    if ($Value -isnot [string] -and $Value -isnot [ValueType]) { return }
    $text = "$Value"
    if ($text -match '[\p{C}\r\n]' -or $text.Length -gt 4096) { return }
    switch -Regex -CaseSensitive ($Key) {
        '^(name|bootdisk|status|qmpstatus|lock|machine|bios|ostype|scsihw)$' {
            if ($text -cmatch '^[a-zA-Z0-9_.+-]{1,128}$') { return $Value }
            return
        }
        '^(cores|sockets|vcpus|memory|balloon|onboot|protection|template|uptime|maxmem|maxdisk|mem|disk|pid|cpus|vmid|netin|netout|diskread|diskwrite)$' {
            if ($text -match '^\d{1,15}$' -or $Value -is [bool]) { return $Value }
            return
        }
        '^startup$' { if (ConvertFrom-PmxVmStartup $text) { return $Value }; return }
        '^boot$' {
            if ($text -cmatch '^(?:order=(?:[a-z]+\d+)(?:;[a-z]+\d+)*|[acdn]+)$') { return $Value }
            return
        }
        '^cpu$' {
            if ($text -match '^[0-9]+(?:\.[0-9]+)?$') { return $Value }
            $first='^(?:cputype=)?[a-zA-Z0-9_.+-]+$'
            $option='^(?:flags=[-+a-zA-Z0-9_.;]+|(?:hidden|phys-bits|reported-model|hv-vendor-id)=[a-zA-Z0-9_.-]+)$'
        }
        '^agent$' {
            if ($text -cmatch '^[01]$') { return $Value }
            $first='^(?:enabled=)?[01]$'
            $option='^(?:(?:enabled|freeze-fs-on-backup|fstrim_cloned_disks)=[01]|type=(?:isa|virtio))$'
        }
        '^net\d+$' {
            $first='^(?:[a-zA-Z][a-zA-Z0-9_-]*=(?:[0-9a-fA-F]{2}[:-]){5}[0-9a-fA-F]{2}|model=[a-zA-Z0-9_-]+)$'
            $option='^(?:bridge=[a-zA-Z0-9_.-]+|(?:firewall|link_down)=[01]|(?:tag|queues|mtu)=[0-9]+|rate=[0-9.]+|trunks=[0-9;]+|macaddr=[0-9a-fA-F:-]{17})$'
        }
        '^ipconfig\d+$' {
            $first=$option='^(?:ip6?|gw6?)=(?:dhcp|auto|manual|[a-fA-F0-9:.]+(?:/\d{1,3})?)$'
        }
        '^(?:scsi|ide|virtio|sata)\d+$' {
            $first='^(?:file=)?(?:none|[a-zA-Z0-9_.-]+:[a-zA-Z0-9_./+:-]+|/dev/[a-zA-Z0-9_./+:-]+)$'
            $option='^(?:media=(?:disk|cdrom)|discard=(?:on|off|ignore)|(?:iothread|ssd|backup|replicate|ro|aio_native)=[01]|size=[0-9.]+[KMGTPE]?|cache=(?:none|writeback|writethrough|unsafe|directsync)|aio=(?:threads|native|io_uring))$'
        }
        default { return }
    }
    $parts=$text.Split(',')
    if ($parts[0] -cnotmatch $first -and ($Key -notin 'agent' -or $parts[0] -cnotmatch $option)) { return }
    $items=@($parts[0]) + @($parts | Select-Object -Skip 1 | Where-Object { $_ -cmatch $option })
    $items -join ','
}

function Get-PmxPublicVmData {
    param($Vm,$Config,$Status)
    $clean=@{}
    $warnings=[Collections.Generic.List[string]]::new()
    foreach ($source in 'Config','Status') {
        $raw=if ($source -eq 'Config') { $Config } else { $Status }
        $values=[ordered]@{}
        foreach ($prop in $raw.PSObject.Properties) {
            $visible=Get-PmxVisibleSetting $prop.Name $prop.Value
            if ($null -ne $visible) { $values[$prop.Name]=$visible }
            elseif ($source -eq 'Config' -and $prop.Name -cmatch '^(?:cores|sockets|cpu|memory|balloon|agent|startup|onboot|boot|protection|vcpus|(?:scsi|sata|ide|virtio|ipconfig|net)\d+)$') {
                $warnings.Add("Invalid or unavailable $($prop.Name)")
                $values[$prop.Name]=$null
            }
        }
        $clean[$source]=if ($null -ne $raw) { [pscustomobject]$values }
    }
    [pscustomobject]@{
        Success=$true; Vm=$Vm; Config=$clean.Config; Status=$clean.Status
        Disks=@(Get-PmxVirtualDisksFromConfig $clean.Config); Error=''; Diagnostics=$null
        Warnings=$warnings.ToArray()
    }
}

function Get-PmxConfigMembership {
    param($Session,$Vm)
    $state='unknown'
    $pool=$null
    if (Test-PmxPoolId $Vm.Pool) {
        $state='assigned'
        $pool=$Vm.Pool
    } elseif (!$Vm.PoolReported) {
        $snapshot=Get-PmxPoolSnapshot $Session
        $row=$snapshot.Model.ById[[int]$Vm.VmId]
        if ($row.type -ceq 'qemu' -and $row.node -ceq $Vm.Node -and $row.name -ceq $Vm.Name -and
            $row.membership -eq 'unassigned' -and !$snapshot.Model.Warnings.Count) { $state='unassigned' }
    }
    [pscustomobject]@{ State=$state; Id=$pool }
}

function Get-PmxConfigView {
    param($Details,$Membership,[bool]$Current)
    $c=$Details.Config
    $devices=@(foreach ($key in $c.PSObject.Properties.Name | Where-Object { $_ -match '^(scsi|virtio|sata|ide)\d+$' } |
        Sort-Object { $_ -replace '\d+$','' },{ [int]($_ -replace '^\D+','') }) {
        $parts="$($c.$key)".Split(',')
        $backing=$parts[0] -replace '^file=',''
        $options=@{}
        foreach ($part in $parts | Select-Object -Skip 1) { $k,$v=$part -split '=',2; $options[$k]=$v }
        $bytes=$null
        if ($options.size) {
            $size=ConvertFrom-PmxProxmoxSize $options.size
            if ($size.Success) { $bytes=[long]$size.Bytes }
        }
        $kind=if (!$backing) { 'Unknown' } elseif ($backing -match '(^|[:,/-])cloudinit(\.[a-z0-9]+)?$') { 'Cloud-init' }
            elseif ($options.media -eq 'cdrom') { 'CD/DVD' } else { 'Disk' }
        [pscustomobject]@{
            Slot=$key; Media=$kind; Backing=$backing; Storage=$(if ($backing.Contains(':')) { $backing.Split(':')[0] })
            Empty=($backing -eq 'none'); SizeBytes=$bytes; Discard=$options.discard; IoThread=$options.iothread
        }
    })
    $adapters=@(Get-PmxConfiguredNetworkAdapters $c)
    $slots=@($c.PSObject.Properties.Name | Where-Object { $_ -match '^(net|ipconfig)\d+$' } |
        ForEach-Object { [int]($_ -replace '^\D+','') } | Sort-Object -Unique)
    $interfaces=@(foreach ($slot in $slots) {
        $adapter=$adapters | Where-Object AdapterNumber -EQ $slot
        $ip=$c."ipconfig$slot"
        $addresses=@{}
        if ($ip) { foreach ($entry in $ip.Split(',')) { $k,$v=$entry -split '=',2; $addresses[$k]=$v } }
        [pscustomobject]@{
            Slot=$slot; Adapter=$adapter; IpConfig=$ip
            IPv4=$addresses.ip; Gateway=$addresses.gw; IPv6=$addresses.ip6; Gateway6=$addresses.gw6
        }
    })
    $boot=@(if ($c.boot -match '^order=(.+)$') { $Matches[1].Split(';') } elseif ($c.bootdisk) { $c.bootdisk })
    $agent='Unknown'
    if (!$c.PSObject.Properties['agent']) { $agent='Disabled by default' }
    else { $agent=Get-PmxAgentSetting $c.agent }
    $memory=$null
    if ([long]$c.memory -gt 0 -and [long]$c.memory -le 8796093022207) { $memory=[long]$c.memory * 1MB }
    $cpuCount=$null
    if ([long]$c.cores -ge 1 -and [long]$c.cores -le 4096 -and [long]$c.sockets -ge 1 -and [long]$c.sockets -le 4096) { $cpuCount=[long]$c.cores * [long]$c.sockets }
    [pscustomobject]@{
        Mode=$(if ($Current) { 'Current, excluding pending edits' } else { 'Configured, including pending edits' })
        Current=$Current; Pool=$Membership
        Cpu=[pscustomobject]@{ Model=$c.cpu; Sockets=$c.sockets; Cores=$c.cores; Total=$cpuCount; Vcpus=$c.vcpus }
        MemoryBytes=$memory; BalloonMiB=$c.balloon; BalloonSpecified=($null -ne $c.PSObject.Properties['balloon'])
        Startup=$(if ($c.startup) { ConvertFrom-PmxVmStartup $c.startup }); BootOrder=$boot
        Agent=$agent; Interfaces=$interfaces; Media=$devices; Warnings=@($Details.Warnings)
    }
}

function Format-PmxConfigFlag {
    param($Object,$Key)
    if (!$Object.PSObject.Properties[$Key]) { return 'Disabled by default' }
    switch ("$($Object.$Key)") {
        { $_ -in '1','true' } { 'Enabled' }
        { $_ -in '0','false' } { 'Disabled' }
        default { 'Unknown' }
    }
}

function Write-PmxConfigRow {
    param([int]$Width,[string]$Label,$Value)
    $text=ConvertTo-PmxDisplayText $Value
    if (!$text) { $text='Unknown' }
    $prefix='  '+$Label.PadRight(15)+' '
    foreach ($line in Format-PmxWrappedLine $text $Width $prefix (' '*$prefix.Length)) { Write-Host $line }
}

function Write-PmxVmConfig {
    param($Details,[int]$Width=(Get-PmxTextWidth))
    $v=$Details.View; $vm=$Details.Vm; $c=$Details.Config
    foreach ($line in Format-PmxWrappedLine "VM $($vm.VmId)  $($vm.Name)  ·  $($v.Mode)" $Width) { Write-Host $line -ForegroundColor Cyan }
    Write-PmxConfigRow $Width 'Node' $vm.Node
    if ($c.name -and $c.name -cne $vm.Name) { Write-PmxConfigRow $Width 'Config name' $c.name }
    Write-PmxConfigRow $Width 'State' $Details.Status.status
    Write-PmxConfigRow $Width 'Uptime' $(if ($null -ne $Details.Status.uptime) { Format-PmxUptime $Details.Status.uptime })
    Write-PmxConfigRow $Width 'Resource pool' $(switch ($v.Pool.State) { assigned {$v.Pool.Id} unassigned {'Unassigned'} default {'Unknown'} })
    Write-PmxConfigRow $Width 'Template' $(if ($vm.Template) { 'Yes' } else { 'No · virtual machine' })
    Write-PmxConfigRow $Width 'Protection' (Format-PmxConfigFlag $c protection)
    Write-Host '  PROCESSOR AND MEMORY' -ForegroundColor Yellow
    $sockets=if ($c.sockets -eq 1) { 'socket' } else { 'sockets' }
    $cores=if ($c.cores -eq 1) { 'core' } else { 'cores' }
    Write-PmxConfigRow $Width 'CPU layout' $(if ($v.Cpu.Total) { "$($c.sockets) $sockets × $($c.cores) $cores = $($v.Cpu.Total) configured vCPUs" }
        elseif ($c.cores -or $c.sockets) { "Sockets $($c.sockets ?? 'unknown') · cores $($c.cores ?? 'unknown') · total unknown" })
    Write-PmxConfigRow $Width 'CPU model' $c.cpu
    if ($null -ne $c.vcpus) { Write-PmxConfigRow $Width 'vCPU limit' $c.vcpus }
    Write-PmxConfigRow $Width 'Memory' $(if ($v.MemoryBytes) { "$(Format-PmxBytes $v.MemoryBytes) ($($c.memory) MiB)" })
    Write-PmxConfigRow $Width 'Balloon' $(if (!$v.BalloonSpecified) { 'No explicit target set' }
        elseif ($null -ne $c.balloon) { if ([long]$c.balloon -eq 0) { 'Disabled (0)' } else { "$($c.balloon) MiB" } })
    Write-Host '  STARTUP AND INTEGRATION' -ForegroundColor Yellow
    Write-PmxConfigRow $Width 'Host boot' (Format-PmxConfigFlag $c onboot)
    $startup=@()
    if ($null -ne $v.Startup.Order) { $startup+="order $($v.Startup.Order)" }
    if ($null -ne $v.Startup.DelayBeforeNextSeconds) { $startup+="next start after $($v.Startup.DelayBeforeNextSeconds)s" }
    if ($null -ne $v.Startup.ShutdownTimeoutSeconds) { $startup+="shutdown timeout $($v.Startup.ShutdownTimeoutSeconds)s" }
    Write-PmxConfigRow $Width 'Startup' $(if ($startup) { $startup -join ' · ' } elseif (!$c.PSObject.Properties['startup']) { 'No custom startup setting' })
    Write-PmxConfigRow $Width 'Boot order' ($v.BootOrder -join ' → ')
    Write-PmxConfigRow $Width 'Guest agent' "$($v.Agent) in configuration · runtime unchecked"
    Write-Host '  NETWORK' -ForegroundColor Yellow
    if (!$v.Interfaces.Count) { Write-PmxConfigRow $Width 'Network' 'No interfaces listed' }
    foreach ($nic in $v.Interfaces) {
        $a=$nic.Adapter
        $desc=if ($a) {
            $a.Model; $a.MacAddress
            if ($a.Bridge) { "bridge $($a.Bridge)" }
            if ($null -ne $a.Firewall) { if ($a.Firewall) { 'firewall flag on' } else { 'firewall flag off' } }
            if ($null -ne $a.Vlan) { "VLAN $($a.Vlan)" }
            "link $($a.Link)"
        } else { 'No matching adapter' }
        Write-PmxConfigRow $Width "net$($nic.Slot)" ($desc -join ' · ')
        Write-PmxConfigRow $Width "ipconfig$($nic.Slot)" $(if ($nic.IpConfig) { $nic.IpConfig } else { 'No cloud-init IP setting supplied · guest address unknown' })
    }
    Write-Host '  STORAGE' -ForegroundColor Yellow
    if (!$v.Media.Count) { Write-PmxConfigRow $Width 'Drives' 'No drives listed' }
    foreach ($device in $v.Media) {
        $parts=@($device.Media)
        if ($device.SizeBytes) { $parts+=Format-PmxBytes $device.SizeBytes }
        if ($device.Empty) { $parts+='empty' } else { $parts+=$device.Backing }
        if ($device.Discard) { $parts+="discard $($device.Discard)" }
        if ($null -ne $device.IoThread) { $parts+=if ($device.IoThread -eq '1') { 'I/O thread on' } else { 'I/O thread off' } }
        Write-PmxConfigRow $Width $device.Slot ($parts -join ' · ')
    }
    foreach ($warning in $v.Warnings) { Write-PmxConfigRow $Width 'Warning' $warning }
}

function Show-PmxVmConfig {
    param([object[]]$Arguments=@())
    $switches=Get-PmxGlobalSwitchMap
    $switches.current='Current'
    $switches.Remove('dry-run')
    $parsed=ConvertFrom-PmxArguments -Arguments $Arguments -SwitchOptions $switches -MaxPositionals 1
    if (!$parsed.Success) { Write-Host "❌ $($parsed.Error)" -ForegroundColor Red; return }
    if ($parsed.Options.Json -and $parsed.Options.Table) { Write-Host 'Choose either --json or --table.' -ForegroundColor Red; return }
    $session=Get-PmxManagementSession
    $mode=Get-PmxOutputMode $parsed.Options $session.Config
    if (!$mode.Success) { Write-Host $mode.Error -ForegroundColor Red; return }
    $failure=$resolved=$null
    if (!$session.Success) { $failure='Proxmox connection unavailable.' }
    else {
        $resolved=Resolve-PmxManagedVm -Session $session -Selector "$($parsed.Positionals[0])"
        if (!$resolved.Success) {
            $failure=if ($resolved.Cancelled) { '' } elseif ($resolved.Result) { 'VM inventory unavailable.' } else { $resolved.Error }
        }
    }
    if ($resolved.Success) {
        $vm=$resolved.Vm
        $target=@{Vmid=$vm.VmId; Node=$vm.Node}
        $current=[bool]$parsed.Options.Current
        $config=Invoke-ProxmoxManagementQuery -Operation vm-config -Connection $session.Connection -Parameters ($target+@{Current=$current})
        if (!$config.Success -or $config.Data -isnot [pscustomobject] -or !$config.Data.PSObject.Properties.Count) {
            $failure='Configuration unavailable. Check VM visibility and configuration read permission.'
        }
    }
    if ($failure -or !$resolved.Success) {
        if ($mode.Mode -eq 'json') { Write-PmxJson ([ordered]@{Success=$false;Cancelled=[bool]$resolved.Cancelled;Error=$failure}) }
        elseif ($resolved.Cancelled) { Write-PmxResolveFailure $resolved }
        else { Write-Host $failure -ForegroundColor Yellow }
        return
    }
    $status=Invoke-ProxmoxManagementQuery -Operation vm-status -Connection $session.Connection -Parameters $target
    $safe=Get-PmxPublicVmData $vm $config.Data $(if ($status.Success) { $status.Data })
    $membership=Get-PmxConfigMembership $session $vm
    if (!$safe.Status.status) { $safe.Warnings+='Runtime status unavailable'; $safe.Vm.Status='unknown'; $safe.Vm.Uptime=$null }
    else { $safe.Vm.Status=$safe.Status.status; $safe.Vm.Uptime=$safe.Status.uptime }
    if ($membership.State -eq 'unknown') { $safe.Warnings+='Direct resource pool membership unknown' }
    $view=Get-PmxConfigView $safe $membership $current
    Add-Member -InputObject $safe -NotePropertyName View -NotePropertyValue $view
    if ($mode.Mode -eq 'json') { Write-PmxJson $safe; return }
    Write-PmxVmConfig $safe
    if ($parsed.Options.ShowNative -or $session.Config.ShowNative) { Write-Host "  qm config $($vm.VmId)$(if ($current) { ' --current 1' })" }
    if ($parsed.Options.Explain -or $session.Config.Explain) { Write-Host '  Startup policy, guest IPs and effective firewall rules require independent checks.' }
}
