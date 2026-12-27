# Domain: Proxmox | File: console.ps1
# Purpose: Select and revalidate one current serial socket before handing over the terminal.
# Functions: Resolve-PmxConsoleVm, Test-PmxConsoleSnapshot, Open-PmxConsole, Invoke-PmxConsoleCommand
# Depends: console-inventory.ps1, vm-read.ps1, vm-change.ps1, guest-connection.ps1, proxmox-console adapter

function Resolve-PmxConsoleVm {
    param($Inventory,[string]$Selector)
    $rows=$Inventory.Vms
    if (!$Selector) {
        $rows=@($rows | Where-Object { !$_.Blocked })
        if ($rows.Count -and (Test-PmxCanPick)) {
            $metadata=Invoke-PmxConsoleQuery Resources
            if ($metadata.Success) {
                $byId=@{}
                foreach ($row in $rows) { $byId["$($row.VmId)"]=$row }
                foreach ($record in $metadata.Data) {
                    $row=$byId["$($record.vmid)"]
                    if ($row -and $record.type -ceq 'qemu' -and $record.node -ceq $row.Node -and $record.name -ceq $row.Name -and
                        $record.pool -is [string] -and $record.pool -cmatch '\A[A-Za-z0-9._/-]+\z') {
                        $row.Pool=$record.pool
                    }
                }
            }
        }
    }
    $resolved=Resolve-PmxManagedVm -Selector $Selector -ConsoleRows $rows
    if (!$resolved.NotFound) { return $resolved }

    # Cluster metadata can explain a miss. It can never grant access.
    $metadata=Invoke-PmxConsoleQuery Resources
    if ($metadata.Success) {
        $hits=@($metadata.Data | Where-Object {
            if (Test-PmxVmId $Selector) { "$($_.vmid)" -ceq $Selector } else { $_.name -eq $Selector }
        })
        if ($hits.Count -eq 1 -and $hits[0].type -ceq 'lxc') {
            return @{Error='This is a container. Choose a QEMU VM from pmx console --check.'}
        }
        if ($hits.Count -eq 1 -and $hits[0].node -and $hits[0].node -cne $Inventory.Node) {
            return @{Error='This VM belongs to another node. Sign in on the owning host and run pmx console --check there.'}
        }
    }
    @{Error="No local VM matched '$Selector'. Run pmx console --check and use the exact VMID."}
}

function Test-PmxConsoleSnapshot {
    param($Vm,$Config,[string]$Port)
    if (!$Config -or $Config.lock -or "$($Config.template)" -notin '','0','false' -or
        $Config.digest -isnot [string] -or $Config.digest.Length -ne 40 -or !(Get-PmxConfigDigest $Config)) { return $false }
    $name=if ($Config.name) { $Config.name } else { "VM $($Vm.VmId)" }
    if ($name -isnot [string] -or $name -cne $Vm.Name -or
        ($Config.smbios1 -match 'uuid=' -and !(Get-PmxVmUuid $Config))) { return $false }
    return (!$Port -or ($Config.$Port -is [string] -and $Config.$Port -ceq 'socket'))
}

function Open-PmxConsole {
    param($Vm,[string]$Selector)
    $view=Get-PFView -Width (Get-PmxTextWidth)
    $id=$Vm.VmId
    $target="$($Vm.Node)$($view.Separator)VM $id  $($Vm.Name)"
    if ($Vm.Blocked) {
        Write-PFLine "VM $id is unavailable ($($Vm.Blocked)). Choose a running, unlocked VM from pmx console --check." Danger $view
        return
    }
    $read=Invoke-PmxConsoleQuery Ports -Node $Vm.Node -Vmid $id
    $ports=ConvertFrom-PmxConsolePorts $read $Vm
    if ($ports.State -eq 'Unknown') {
        Write-PFLine "Cannot verify the current configuration of VM $id. Check permissions and retry pmx console --check." Warning $view
        return
    }
    if ($ports.Changes.Count) {
        $mark=if ($view.Box) { '◷ ' } else { '' }
        Write-PFLine "$($mark)Pending on VM $id$($view.Separator)$($ports.Changes -join ', ')" Warning $view
        Write-PFLine 'Only current sockets can open. Plan a restart with the owner (full shutdown and start), then rerun pmx console --check.' Body $view
    }
    if (!$ports.Active.Count) {
        Write-PFLine 'This VM has no active serial console. Try its Console tab in the private Proxmox web interface if a display is available.' Warning $view
        return
    }
    if (!(Test-PmxConsoleSnapshot $Vm $ports.Config)) {
        Write-PFLine "Cannot verify VM $id identity or lock state. Refresh with pmx console --check." Warning $view
        return
    }
    $port=$ports.Active[0]
    if ($ports.Active.Count -gt 1) {
        Write-PFLine "$target$($view.Separator)Current ports" Heading $view
        for ($i=0; $i -lt $ports.Active.Count; $i++) { Write-PFLine "  $($i+1)  $($ports.Active[$i])" Body $view }
        $answer=Read-Host 'Enter a number or port name (Enter or Q cancels)'
        if (!$answer -or $answer -eq 'q' -or $answer -eq [char]27) {
            Write-PmxResolveFailure (New-PmxCancelledResult)
            return
        }
        if ($answer -cmatch '\A[1-4]\z' -and [int]$answer -le $ports.Active.Count) { $port=$ports.Active[[int]$answer-1] }
        elseif ($answer -cin $ports.Active) { $port=$answer }
        else { Write-PFLine 'That port is unavailable. Run pmx console again and choose a listed port.' Warning $view; return }
    }

    # Re-resolve after every prompt. A name must still be unique. A picked row stays bound to its ID.
    $fresh=Get-PmxConsoleInventory
    if ($fresh.Error) { Write-PFLine $fresh.Error Warning $view; return }
    $key=if ($Selector) { $Selector } else { "$id" }
    $match=Resolve-PmxManagedVm -Selector $key -ConsoleRows $fresh.Vms
    if (!$match.Success -or !(Test-PmxVmSnapshotIdentity $Vm $match.Vm) -or $Vm.Pid -cne $match.Vm.Pid) {
        Write-PFLine "VM $id moved, restarted or changed identity, or the selection is no longer unique. Refresh with pmx console --check." Warning $view
        return
    }
    if ($match.Vm.Blocked) {
        Write-PFLine "VM $id is now unavailable ($($match.Vm.Blocked)). Refresh with pmx console --check." Danger $view
        return
    }
    $current=Invoke-PmxConsoleQuery Current -Node $Vm.Node -Vmid $id
    if (!$current.Success -or "$($current.VmId)" -cne "$id" -or !(Test-PmxConsoleSnapshot $Vm $current.Data $port) -or
        (Get-PmxConfigDigest $ports.Config) -cne (Get-PmxConfigDigest $current.Data) -or
        (Get-PmxVmUuid $ports.Config) -cne (Get-PmxVmUuid $current.Data)) {
        Write-PFLine "VM $id configuration or $port changed or could not be verified. Refresh with pmx console --check." Warning $view
        return
    }

    Write-PFLine "Opening  $target$($view.Separator)$port" Heading $view
    Write-PFLine 'The guest handles login. A configured socket may have no serial login service.' Body $view
    Write-PFLine 'Blank screen or someone already signed in? Press Ctrl+O without typing into the guest.' Warning $view
    Write-PFLine 'In your own shell, type exit until the login prompt returns, then press Ctrl+O. Detaching alone can leave you signed in.' Body $view
    try { Invoke-PmxConsoleTerminal -Vmid $id -Port $port }
    finally { Write-PFLine "Back on host  $target$($view.Separator)$port" Heading $view }
    $result=Get-PmxConsoleTerminalResult
    if ($result.Kind -eq 'RestoreFailed') { Write-PFLine 'Terminal settings could not be restored. Open a fresh host terminal.' Danger $view }
    if ($result.Kind -ne 'Returned' -or $result.ExitCode -ne 0) {
        $code=if ($null -ne $result.ExitCode) { " (qm exit $($result.ExitCode))" }
        Write-PFLine "Console unavailable or interrupted$code. Run pmx console --check before retrying." Warning $view
    }
    Write-PFLine 'If busy, wait for the other user to detach. Never take over a session.' Warning $view
    Write-PFLine "Login and logout are unverified. After an interruption, reconnect with pmx console $id and check $port for your own session." Body $view
}

function Invoke-PmxConsoleCommand {
    param([object[]]$Arguments=@(),[switch]$Piped)
    $selector=[string]$Arguments[0]
    $check=$selector -ceq '--check'
    if ($Arguments.Count -gt 1 -or ($Arguments.Count -and !$check -and !(Test-PmxVmId $selector) -and
        ($selector -cmatch '\A[0-9]+\z' -or $selector -cnotmatch '\A[A-Za-z0-9][A-Za-z0-9._-]{0,252}\z'))) {
        Write-PFLine 'Usage  pmx console [<vmid>|<name>]  or  pmx console --check' Warning
        return
    }
    $blocker=Get-PmxConsoleBlocker -Check:$check -Piped:$Piped
    if ($blocker) { Write-PFLine $blocker Warning; return }
    $inventory=Get-PmxConsoleInventory
    if ($inventory.Error) { Write-PFLine $inventory.Error Warning; return }
    if ($check) {
        Show-PmxConsoleCheck $inventory {
            param($Node,$Ids)
            Invoke-PmxConsoleQuery Ports -Node $Node -Vmid $Ids
        }
        return
    }
    $resolved=Resolve-PmxConsoleVm $inventory $selector
    if (!$resolved.Success) { Write-PmxResolveFailure $resolved; return }
    Open-PmxConsole $resolved.Vm $selector
}
