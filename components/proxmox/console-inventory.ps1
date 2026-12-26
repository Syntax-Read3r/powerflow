# Domain: Proxmox | File: console-inventory.ps1
# Purpose: Resolve local QEMU ownership and distinguish current serial sockets from future changes.
# Functions: Get-PmxConsoleInventory, ConvertFrom-PmxConsolePorts, Show-PmxConsoleCheck
# Depends: shared.ps1, resource-pool-tree.ps1, proxmox-console adapter

function Get-PmxConsoleInventory {
    $status=Invoke-PmxConsoleQuery Node
    $local=@($status.Data | Where-Object { $_.type -ceq 'node' -and "$($_.local)" -in '1','true' })
    if (!$status.Success -or $local.Count -ne 1 -or $local[0].name -isnot [string] -or
        $local[0].name -cnotmatch '\A[A-Za-z0-9](?:[A-Za-z0-9._-]{0,61}[A-Za-z0-9])?\z') {
        return @{Error='Cannot identify the local Proxmox node. Check cluster status and try again.'}
    }
    $node=$local[0].name
    $list=Invoke-PmxConsoleQuery Guests -Node $node
    if (!$list.Success -or $list.Data -isnot [array]) {
        return @{Error='Cannot list local VMs. Check the Proxmox host and permissions, then try again.'}
    }
    $seen=@{}
    $rows=foreach ($vm in $list.Data) {
        $id="$($vm.vmid)"
        if (!(Test-PmxVmId $id) -or $vm.vmid -is [array] -or $seen.ContainsKey($id) -or
            ($null -ne $vm.node -and $vm.node -cne $node) -or ($null -ne $vm.type -and $vm.type -cne 'qemu')) {
            return @{Error='The local VM list has conflicting or invalid identities. Refresh the inventory before continuing.'}
        }
        $seen[$id]=$true
        $template="$($vm.template)" -in '1','true'
        $name=if ($vm.name -is [string] -and $vm.name -cmatch '\A[A-Za-z0-9][A-Za-z0-9._-]{0,252}\z') { $vm.name }
            elseif (!$vm.name -or $vm.name -ceq "VM $id") { "VM $id" }
        $state=switch -CaseSensitive ("$($vm.status)") {
            'stopped' { 'stopped' }
            'running' {
                if ("$($vm.qmpstatus)" -cin 'running','paused','suspended','prelaunch') { "$($vm.qmpstatus)" }
                else { 'unknown' }
            }
            default { 'unknown' }
        }
        $reason=if (!$name -or $vm.name -is [array] -or $vm.template -is [array] -or "$($vm.template)" -notin '','0','1','true','false') { 'unverified identity' }
            elseif ($template) { 'template' }
            elseif ($vm.lock) { 'locked' }
            elseif ($state -cne 'running') { $state }
            elseif ($vm.pid -is [array] -or $vm.qmpstatus -isnot [string] -or $vm.status -isnot [string] -or
                "$($vm.pid)" -cnotmatch '\A[1-9][0-9]*\z') { 'unverified process' }
        [pscustomobject]@{VmId=[int]$id;Node=$node;Name=$name;Template=$template;Pool=''
            Status=$state;Pid="$($vm.pid)";Blocked=$reason}
    }
    @{Node=$node;Vms=@($rows | Sort-Object VmId)}
}

function ConvertFrom-PmxConsolePorts {
    param($Read,$Vm)
    # The pending endpoint pairs current value, future value and deletion flag by key.
    # Discard unrelated configuration immediately. Only the active array can feed qm.
    $unknown=@{State='Unknown';Active=@();Pending=@();Changes=@()}
    if (!$Read.Success -or "$($Read.VmId)" -cne "$($Vm.VmId)" -or !$Read.Data.Count -or
        $Read.Data -isnot [array] -or $Vm.Blocked -eq 'unverified identity') { return $unknown }
    $seen=@{}
    $current=@{}
    $active=@()
    $pending=@()
    $changes=@()
    foreach ($item in $Read.Data) {
        $key=$item.key
        if ($key -isnot [string] -or !$key -or $seen.ContainsKey($key) -or
            ($null -eq $item.value -and $null -eq $item.pending -and "$($item.delete)" -notin '1','2')) { return $unknown }
        $seen[$key]=$true
        if ($key -cin 'digest','name','smbios1','lock','template') {
            if ($null -ne $item.value) { $current[$key]=$item.value }
        }
        if ($key -notmatch '^serial') { continue }
        if ($key -cnotmatch '\Aserial[0-3]\z' -or $item.delete -is [array] -or "$($item.delete)" -notin '','0','1','2') { return $unknown }
        $delete="$($item.delete)" -in '1','2'
        if ($delete -and $null -ne $item.pending) { return $unknown }
        foreach ($value in $item.value,$item.pending) {
            if ($null -ne $value -and ($value -isnot [string] -or
                ($value -cne 'socket' -and $value -cnotmatch '\A/dev/[^ \p{C}]+\z'))) { return $unknown }
        }
        $current[$key]=$item.value
    }
    if (($current.name -and $current.name -cne $Vm.Name) -or
        (("$($current.template)" -in '1','true') -ne $Vm.Template) -or
        "$($current.template)" -notin '','0','1','true','false') { return $unknown }

    foreach ($item in $Read.Data | Where-Object key -CLike 'serial*' | Sort-Object key) {
        $port=$item.key
        if ($item.value -ceq 'socket') {
            $active+=$port
            if ("$($item.delete)" -in '1','2') { $changes+="$port removal" }
            elseif ($null -ne $item.pending -and $item.pending -cne 'socket') { $changes+="$port replacement by a device" }
        } elseif ($item.pending -ceq 'socket') {
            $pending+=$port
            if ($item.value) { $changes+="$port replaces a device" } else { $changes+="$port addition" }
        }
    }
    $state=if ($active.Count) { 'Configured' } elseif ($pending.Count) { 'Pending' } else { 'Missing' }
    @{State=$state;Active=$active;Pending=$pending;Changes=$changes;Config=[pscustomobject]$current}
}

function Write-PmxConsoleRow {
    param($Style,$Item,$Ports,$Index,$Count,$Column)
    $vm=$Item.Vm
    $branch=if ($index -eq $Count) { $style.Last } else { $style.More }
    $guide=if ($index -eq $Count) { '    ' } else { $style.Guide }
    $runtime=if ($vm.Template) { 'template' } elseif ($vm.Blocked -eq 'locked') { 'locked' } else { $vm.Status }
    $label=$item.Text+(' '*[math]::Max(2,$column-$item.Width+2))+$runtime.PadRight(9)+'  '
    $symbol,$color=switch ($ports.State) {
        Configured { '●','Green' }
        Pending    { '◷','Yellow' }
        Missing    { '○','DarkGray' }
        Unknown    { '?','Red' }
    }
    $state=if ($style.Box -or $symbol -eq '?') { "$symbol $($ports.State)" } else { $ports.State }
    if ($ports.Active.Count) { $state+='  '+($ports.Active -join ', ') }
    if ($ports.State -eq 'Pending') { $state+='  '+($ports.Changes -join ', ') }
    Write-PmxTreeLine $style "$label$state" $branch $guide -Id $item.Id -State $state -StateColor $color
    if ($ports.Active.Count -and $ports.Changes.Count) {
        $mark=if ($style.Box) { '◷ ' } else { '' }
        Write-PmxTreeLine $style ("$($mark)Pending  "+($ports.Changes -join ', ')) "$guide    " "$guide    " Yellow
    }
}

function Show-PmxConsoleCheck {
    param($Inventory,[scriptblock]$ReadPorts)
    $style=Get-PmxTreeStyle
    $style.Width=Get-PmxTextWidth
    $node=$Inventory.Node
    $rows=$Inventory.Vms
    $sep=if ($style.Box) { '  ·  ' } else { '  |  ' }
    Write-PmxTreeLine $style "$($style.Tree)$node$($sep)VM consoles" -Color Cyan
    if (!$rows.Count) {
        Write-PmxTreeLine $style 'No local QEMU VMs or templates found.' '  '
        return
    }
    $digits=([string]$rows[-1].VmId).Length
    $column=0
    $items=@(foreach ($vm in $rows) {
        $kind=if ($style.Icons) { if ($vm.Template) { [char]0xf5fd } else { [char]0xf108 } } else { 'VM' }
        $id=([string]$vm.VmId).PadLeft($digits)
        $name=if ($vm.Name) { $vm.Name } else { '(unverified)' }
        $text="$kind  $id  $name"
        $width=Get-PmxCells $text
        if ($width -le $style.Width-36) { $column=[math]::Max($column,$width) }
        @{Vm=$vm;Id=$id;Text=$text;Width=$width}
    })
    $counts=@{Configured=0;Pending=0;Missing=0;Unknown=0}
    $sockets=$waiting=$changes=0
    $index=0
    $extra=$false
    & $ReadPorts $node $rows.VmId | ForEach-Object {
        if ($index -ge $rows.Count) { $extra=$true; return }
        $item=$items[$index++]
        $vm=$item.Vm
        $ports=ConvertFrom-PmxConsolePorts $_ $vm
        $counts[$ports.State]++
        $sockets+=$ports.Active.Count
        $waiting+=$ports.Pending.Count
        $changes+=$ports.Changes.Count
        Write-PmxConsoleRow $style $item $ports $index $rows.Count $column
    }
    # A failed reader can end before emitting the final guests. Do not drop them
    # from the counts or retry against a potentially different VM.
    while ($index -lt $rows.Count) {
        $item=$items[$index++]
        $counts.Unknown++
        Write-PmxConsoleRow $style $item (ConvertFrom-PmxConsolePorts $null $item.Vm) $index $rows.Count $column
    }
    $guests=if ($rows.Count -eq 1) { '1 guest' } else { "$($rows.Count) guests" }
    foreach ($summary in @(
        @{Color='Cyan';Fields=@($guests,"$($counts.Configured) configured","$($counts.Pending) pending only","$($counts.Missing) missing","$($counts.Unknown) unknown")},
        @{Color='Gray';Fields=@('Serial sockets',"$sockets configured","$waiting awaiting activation")}
    )) {
        $line=''
        foreach ($field in $summary.Fields) {
            if ($line -and (Get-PmxCells ($line+$sep+$field)) -gt $style.Width) {
                Write-PmxTreeLine $style $line -Color $summary.Color
                $line=''
            }
            if ($line) { $line+=$sep }
            $line+=$field
        }
        Write-PmxTreeLine $style $line -Color $summary.Color
    }
    if ($changes) { Write-PmxTreeLine $style 'Plan a restart (full VM shutdown and start) with the owner. Then rerun pmx console --check.' -Color Yellow }
    if ($extra) { Write-PmxTreeLine $style 'Unexpected extra results ignored. Check the inventory and retry pmx console --check.' -Color Yellow }
    if ($counts.Unknown) { Write-PmxTreeLine $style 'Incomplete inventory. Check VM configuration and permissions, then retry pmx console --check.' -Color Yellow }
    if ($counts.Missing) { Write-PmxTreeLine $style 'For missing sockets, try the private Proxmox web Console tab if a display is available.' }
    Write-PmxTreeLine $style 'Guest logins were not tested.' -Color DarkGray
}
