# Domain: Proxmox | File: resource-pool-metrics.ps1
# Purpose: Add nullable readings to an explicitly requested tree without changing the inventory.
# Functions: Add-PmxTreeMetrics, Get-PmxFilesystemUsage, Get-PmxDiskLimit, Get-PmxSample
# Depends: resource-pool-model.ps1, disk-model.ps1, shared.ps1, proxmox-metrics.ps1

function Get-PmxDiskLimit {
    param($Config)
    $seen=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $total=0L
    foreach ($disk in Get-PmxVirtualDisksFromConfig $Config) {
        if ($disk.SizeBytes -le 0 -or $disk.Backing -cnotmatch '^[A-Za-z][\w.-]*:[^,\s]+$' -or
            !$seen.Add($disk.Backing) -or [regex]::Matches($disk.Raw,'(?:^|,)size=').Count -ne 1 -or
            $disk.SizeBytes -gt [long]::MaxValue-$total) { return }
        $total+=$disk.SizeBytes
    }
    if ($total) { $total }
}

function Get-PmxFilesystemUsage {
    param($Filesystems)
    if ($Filesystems -isnot [array]) { return }
    $seen=[Collections.Generic.Dictionary[string,long]]::new([StringComparer]::Ordinal)
    $total=0L
    foreach ($fs in $Filesystems) {
        if ($fs.type -isnot [string] -or !$fs.type) { return }
        if ($fs.type -match '^(proc|sysfs|cgroup2?|devtmpfs|tmpfs|overlay|squashfs|iso9660|udf|nfs4?|cifs|smb3|9p|virtiofs|fuse\.sshfs)$') { continue }
        if ($fs.name -isnot [string] -or !$fs.name -or $fs.disk -isnot [array] -or !$fs.disk.Count) { return }
        if ($fs.name -match '^(/dev/)?(sr|loop|fd)[0-9]+$') { continue }
        foreach ($device in $fs.disk) {
            if ($device.'bus-type' -notin 'ide','sata','scsi','virtio','nvme','sas','ata' -or $device.removable) { return }
        }
        $bytes=ConvertTo-PmxReading $fs.'used-bytes'
        if ($null -eq $bytes -or $bytes -gt [long]::MaxValue-$total) { return }
        # The filesystem name identifies a partition/volume, a disk address alone cannot.
        $key=$fs.name
        if ($seen.ContainsKey($key)) {
            if ($seen[$key] -ne $bytes) { return }
            continue
        }
        $seen[$key]=$bytes
        $total+=$bytes
    }
    if ($seen.Count) { $total }
}

function Get-PmxSample {
    param($Row,[string]$Kind,[bool]$Live,[string]$Source,[switch]$Server)
    $sample=[ordered]@{source=$Source;reason=$null}
    if ($Kind -eq 'cpu') {
        $sample.vcpus=ConvertTo-PmxReading $Row.maxcpu
        if (!$sample.vcpus) { $sample.vcpus=$null }
        $sample.fraction=$null
        $number=0.0
        if ($Live -and $null -ne $Row.cpu -and $Row.cpu -isnot [array] -and
            [double]::TryParse([string]$Row.cpu,[Globalization.NumberStyles]::Float,[cultureinfo]::InvariantCulture,[ref]$number) -and
            [double]::IsFinite($number*100) -and $number -ge 0 -and (!$Server -or $number -le 1)) {
            $sample.fraction=$number
        }
        if ($null -eq $sample.fraction -or !$sample.vcpus) { $sample.reason='incomplete-sample' }
    } else {
        $sample.usedBytes=if ($Live) { ConvertTo-PmxReading $Row.mem }
        $sample.limitBytes=ConvertTo-PmxReading $Row.maxmem
        if (!$sample.limitBytes) { $sample.limitBytes=$null }
        if ($null -eq $sample.usedBytes -or !$sample.limitBytes) { $sample.reason='incomplete-sample' }
    }
    if (!$Live) { $sample.reason='no-live-sample' }
    $sample
}

function Add-PmxTreeMetrics {
    param($Data,$Session,$Inventory,$Options)
    $clock=[Diagnostics.Stopwatch]::StartNew()
    $Data.schemaVersion=2
    $requests=[Collections.Generic.List[object]]::new()
    $agents=[Collections.Generic.List[object]]::new()
    $node=$Session.Node
    $hosts=@($Session.Nodes | Where-Object { $_.node -ceq $node })
    $online=$Session.Success -and $hosts.Count -eq 1 -and $hosts[0].status -ceq 'online'
    $summary=[ordered]@{node=$node;scope='selected-server';coverage='complete';errors=@()}
    $coverage=[ordered]@{runningVMs=0}
    $fallback=$false
    foreach ($kind in 'memory','cpu') {
        if (!$Options[$kind]) { continue }
        $coverage[$kind]=0
        $summary[$kind]=Get-PmxSample $hosts[0] $kind $online 'node-list' -Server
        if ($online -and $summary[$kind].reason) { $fallback=$true }
    }
    if ($fallback) { $requests.Add(@{Key='host';Operation='node-status';Parameters=@{Node=$node}}) }
    if ($Options.Storage) {
        $coverage.disk=0
        $summary.storage=[ordered]@{source='zfs';pools=@();unit='bytes';reason='unavailable'}
        if ($online) { $requests.Add(@{Key='zfs';Operation='node-zfs';Parameters=@{Node=$node}}) }
    }
    $indexed=@{}
    foreach ($row in $Inventory) { $indexed["$($row.node)/$($row.type)/$($row.vmid)"]=$row }
    $eligible=@{}
    foreach ($vm in $Data.guests) {
        $key="$($vm.node)/$($vm.type)/$($vm.vmid)"
        $row=$indexed[$key]
        $running=$vm.status -eq 'running' -and $vm.template -eq $false
        $live=$running -and $row -and !$row.stale -and !$row.lock -and
            (!$row.qmpstatus -or $row.qmpstatus -eq 'running') -and $vm.node -and $vm.type -in 'qemu','lxc'
        $metrics=[ordered]@{}
        foreach ($kind in 'memory','cpu') {
            if (!$Options[$kind]) { continue }
            $metrics[$kind]=Get-PmxSample $row $kind $live 'cluster-resources'
            if (!$metrics[$kind].reason) { $coverage[$kind]++ }
        }
        if ($vm.type -eq 'qemu' -and $running) { $coverage.runningVMs++ }
        if ($Options.Storage) {
            $metrics.disk=[ordered]@{usedBytes=$null;capacityBytes=$null;source='guest-fsinfo';capacitySource='current-config';reason='unsupported';capacityReason='unsupported'}
            if ($vm.type -eq 'qemu' -and $vm.node -and $row -and !$row.lock -and $vm.status -ne 'migrating') {
                $metrics.disk.reason=$metrics.disk.capacityReason='config-unavailable'
                $requests.Add(@{Key=$key;Operation='vm-config';Parameters=@{Node=$vm.node;Vmid=$vm.vmid;Current=$true}})
                $eligible[$key]=@{Vm=$vm;Live=$live}
            }
        }
        $vm | Add-Member NoteProperty metrics $metrics
    }
    $batch=Invoke-ProxmoxMetricBatch $Session.Connection $requests.ToArray() $clock
    foreach ($kind in 'memory','cpu') {
        if (!$Options[$kind]) { continue }
        if ($summary[$kind].reason -and $batch.host.Success) {
            $status=$batch.host.Data
            $row=@{mem=$status.memory.used;maxmem=$status.memory.total;cpu=$status.cpu;maxcpu=$status.cpuinfo.cpus}
            $pair=Get-PmxSample $row $kind $online 'node-status' -Server
            if (!$pair.reason -or ($null -eq $summary[$kind].usedBytes -and $null -eq $summary[$kind].fraction -and
                !$summary[$kind].limitBytes -and !$summary[$kind].vcpus)) { $summary[$kind]=$pair }
        }
        if ($summary[$kind].reason) { $summary.errors+="$kind-unavailable" }
        if ($kind -eq 'cpu') {
            $pair=$summary.cpu
            $pair.logicalCPUs=$pair.vcpus
            $pair.Remove('vcpus')
            $pair.busyEquivalent=if (!$pair.reason) { $pair.logicalCPUs*$pair.fraction }
        }
    }
    if ($Options.Storage) {
        $pools=[Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
        $incomplete=$false
        if ($batch.zfs.Success) {
            foreach ($pool in $batch.zfs.Data) {
                if ($pool.name -isnot [string] -or $pool.name -cnotmatch '^[a-zA-Z][a-zA-Z0-9_.:-]*$') { $incomplete=$true; continue }
                $used=ConvertTo-PmxReading $pool.alloc
                $size=ConvertTo-PmxReading $pool.size
                if (!$size -or $null -eq $used -or $used -gt $size) { $incomplete=$true; continue }
                if ($pools.ContainsKey($pool.name) -and ($pools[$pool.name].usedBytes -ne $used -or $pools[$pool.name].totalBytes -ne $size)) {
                    $pools[$pool.name]=$null
                    $incomplete=$true
                    continue
                }
                $pools[$pool.name]=[ordered]@{name=$pool.name;usedBytes=$used;totalBytes=$size}
            }
        }
        $summary.storage.pools=@($pools.Values | Where-Object { $_ })
        if ($summary.storage.pools.Count) { $summary.storage.reason=if ($incomplete) {'partial'} }
        if ($summary.storage.reason) { $summary.errors+='zfs-incomplete' }
        foreach ($key in $eligible.Keys) {
            $vm=$eligible[$key].Vm
            $disk=$vm.metrics.disk
            $config=$batch[$key].Data
            if (!$batch[$key].Success -or !$config -or $config.lock -or !$vm.name -or $config.name -cne $vm.name -or
                ($config.template -and "$($config.template)" -notin '0','1','True','False') -or
                ($null -ne $vm.template -and ($vm.template -ne ("$($config.template)" -in '1','True')))) { continue }
            try { $disk.capacityBytes=Get-PmxDiskLimit $config } catch { $disk.capacityBytes=$null }
            $disk.capacityReason=if (!$disk.capacityBytes) {'unverified-capacity'}
            if (!$eligible[$key].Live) { $disk.reason='no-live-sample'; continue }
            if ((Get-PmxAgentSetting $config.agent -AllowBoolean) -ne 'Enabled') { $disk.reason='agent-disabled-or-unknown'; continue }
            $disk.reason='timeout'
            $agents.Add(@{Key=$key;Operation='vm-fsinfo';Parameters=@{Node=$vm.node;Vmid=$vm.vmid}})
        }
        if ($agents.Count) {
            $readings=Invoke-ProxmoxMetricBatch $Session.Connection $agents.ToArray() $clock
            foreach ($request in $agents) {
                $reply=$readings[$request.Key]
                $disk=$eligible[$request.Key].Vm.metrics.disk
                if (!$reply.Success) {
                    if ($reply -and $reply.FailureKind -ne 'timeout') { $disk.reason='agent-unavailable' }
                    continue
                }
                $disk.usedBytes=Get-PmxFilesystemUsage $reply.Data.result
                if ($null -eq $disk.usedBytes) { $disk.reason='incomplete-filesystems' }
                else { $disk.reason=$null; $coverage.disk++ }
            }
        }
    }
    if ($summary.errors.Count) { $summary.coverage=if ($online) {'partial'} else {'unavailable'} }
    $Data.hostSummary=$summary
    $Data.metricCoverage=$coverage
    if ($Options.ShowNative) {
        foreach ($operation in @($requests.ToArray()+$agents.ToArray() | ForEach-Object Operation | Sort-Object -Unique)) {
            $sample=($requests.ToArray()+$agents.ToArray() | Where-Object Operation -eq $operation | Select-Object -First 1)
            $tokens=New-PmxManagementQueryTokens $operation $sample.Parameters
            if ($tokens.Success) { $Data.nativeCommands+=@(($tokens.Tokens -join ' ') -replace '/nodes/[^/]+/','/nodes/<node>/' -replace '/qemu/\d+/','/qemu/<vmid>/') }
        }
    }
    if ($Options.Explain) {
        $Data.explanation+=' RAM is reported by Proxmox and may include cache. Guest CPU can exceed 100% with overhead. Host CPU equivalents use a separate sample. Guest filesystems and assigned disks do not indicate writable space. Server storage covers ZFS only.'
    }
}
