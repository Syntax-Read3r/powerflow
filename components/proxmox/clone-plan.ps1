# ==============================================================================
# PowerFlow — Proxmox Clone Planning
# ==============================================================================
# Domain   : Proxmox
# File     : components/proxmox/clone-plan.ps1
# Purpose  : Build, compare, and render full-clone storage placement plans
# Functions: New-PmxClonePlan, Test-PmxClonePlanIdentity, Show-PmxClonePlacement,
#            ConvertTo-PmxCloneContract
# Depends  : shared.ps1, disk-model.ps1, vm-read.ps1, management adapter
# ==============================================================================

function New-PmxClonePlan {
    param(
        [Parameter(Mandatory)]$Session,
        [Parameter(Mandatory)]$SourceDetails,
        [Parameter(Mandatory)][int]$TargetVmId,
        [Parameter(Mandatory)][string]$TargetName,
        $Pool = $null
    )
    $cluster=$null
    if ($null -ne $Pool) {
        if (!(Test-PmxPoolId $Pool)) { return @{ Success=$false; Error='Invalid resource pool ID.' } }
        $index=Invoke-ProxmoxManagementQuery -Operation resource-pool-list -Connection $Session.Connection
        if (!$index.Success) { return @{ Success=$false; Error='Cannot read resource pools. Check pool visibility and permissions.' } }
        $hits=@($index.Data | Where-Object { $_.poolid -is [string] -and [string]::Equals($_.poolid,$Pool,[StringComparison]::Ordinal) })
        if ($hits.Count -ne 1) { return @{ Success=$false; Error='Destination pool missing, hidden or ambiguous. Check the exact path and case.' } }
        $identity=Invoke-ProxmoxManagementQuery -Operation cluster-status -Connection $Session.Connection
        $local=@($identity.Data | Where-Object { $_.type -eq 'node' -and "$($_.local)" -in '1','true' })
        $group=@($identity.Data | Where-Object type -EQ 'cluster')
        if (!$identity.Success -or $local.Count -ne 1 -or $local[0].name -cne $Session.Node -or $group.Count -gt 1 -or
            ($group.Count -and !$group[0].name) -or $SourceDetails.Vm.Node -cne $Session.Node) {
            return @{ Success=$false; Error='Cannot verify cluster identity or template owner. Connect to the owning node and check permissions.' }
        }
        $cluster=@($Session.Node,$group.name,$local[0].nodeid,$Session.Connection.Transport,$Session.Connection.Target,$Session.Connection.Port) | ConvertTo-Json -Compress
    }

    if (-not $SourceDetails.Disks.Count) {
        return [pscustomobject]@{ Success = $false; Plan = $null; Error = 'the source has no sized VM disk to clone' }
    }
    $node = if ($SourceDetails.Vm.Node) { "$($SourceDetails.Vm.Node)" } else { "$($Session.Node)" }
    $storageResult = Invoke-ProxmoxManagementQuery -Operation 'storage-list' -Connection $Session.Connection `
        -Parameters @{ Node = $node }
    if (-not $storageResult.Success) {
        return [pscustomobject]@{ Success = $false; Plan = $null; Error = "could not verify target storage: $($storageResult.Error)" }
    }

    $storageAvailable = @{}
    foreach ($group in @($SourceDetails.Disks | Group-Object Storage)) {
        if (-not $group.Name -or @($group.Group | Where-Object SizeBytes -le 0).Count) {
            return [pscustomobject]@{ Success = $false; Plan = $null; Error = 'could not determine every source disk size and storage' }
        }
        $row = @($storageResult.Data | Where-Object { "$(Get-PmxObjectProperty $_ 'storage' '')" -ceq "$($group.Name)" }) | Select-Object -First 1
        if (-not $row) {
            return [pscustomobject]@{ Success = $false; Plan = $null; Error = "source storage '$($group.Name)' is not active for VM images" }
        }
        if ((Get-PmxObjectProperty $row 'enabled' 1) -ne 1 -or (Get-PmxObjectProperty $row 'active' 1) -ne 1) {
            return [pscustomobject]@{ Success = $false; Plan = $null; Error = "source storage '$($group.Name)' is not active" }
        }
        $available = [long](Get-PmxObjectProperty $row 'avail' 0)
        $needed = [long](($group.Group | Measure-Object SizeBytes -Sum).Sum)
        if ($available -lt $needed) {
            return [pscustomobject]@{ Success = $false; Plan = $null; Error = "storage '$($group.Name)' has $(Format-PmxBytes $available) available; a full clone needs at least $(Format-PmxBytes $needed) provisioned capacity" }
        }
        $storageAvailable[$group.Name] = $available
    }

    $diskPlans = @($SourceDetails.Disks | ForEach-Object {
        [pscustomobject]@{
            Slot             = $_.Disk
            Roles            = [string[]]$_.Roles
            SourceStorage    = $_.Storage
            TargetStorage    = $_.Storage
            Backing          = $_.Backing
            SizeBytes        = [long]$_.SizeBytes
            SizeDisplay      = $_.SizeDisplay
            AvailableBytes   = [long]$storageAvailable[$_.Storage]
            AvailableDisplay = Format-PmxBytes ([long]$storageAvailable[$_.Storage])
        }
    })
    $provisioned = [long](($diskPlans | Measure-Object SizeBytes -Sum).Sum)
    return [pscustomobject]@{
        Success = $true
        Error   = ''
        Plan    = [pscustomobject]@{
            Source             = [pscustomobject]@{ VmId = [int]$SourceDetails.Vm.VmId; Name = $SourceDetails.Vm.Name; Node = $node }
            Target             = [pscustomobject]@{ VmId = $TargetVmId; Name = $TargetName; Node = $node; Pool = $Pool }
            ClusterIdentity    = $cluster
            CloneType          = 'full'
            PlacementPolicy    = 'same-as-source'
            ProvisionedBytes   = $provisioned
            ProvisionedDisplay = Format-PmxBytes $provisioned
            Disks              = $diskPlans
        }
    }
}

function Get-PmxCloneObservation {
    param($Session,$Plan)
    $to=$Plan.Target
    $obs=[pscustomobject]@{ Success=$false; Data=$null; Pool=$null; Membership='unknown'; State='outcome unknown'
        Error="VMID $($to.VmId) was not returned with the expected name, owner and power state." }
    # A fresh cluster inventory contains only QEMU rows after resolution.
    $target=Resolve-PmxManagedVm -Selector "$($to.VmId)" -Session $Session
    $vm=$target.Vm
    if (!$target.Success -or $vm.VmId -ne $to.VmId -or $vm.Name -cne $to.Name -or $vm.Node -cne $to.Node -or $vm.Template) { return $obs }
    if ($to.Pool) {
        if ($vm.Status -cne 'stopped') { return $obs }
        if (Test-PmxPoolId $vm.Pool) { $obs.Pool=$vm.Pool }
        elseif (!$vm.PoolReported) {
            $result=Invoke-ProxmoxManagementQuery -Operation resource-pool-get -Parameters @{PoolId=$to.Pool} -Connection $Session.Connection
            $rows=@($result.Data)
            if ($result.Success -and $rows.Count -eq 1 -and $rows[0].poolid -is [string] -and $rows[0].poolid -ceq $to.Pool -and $rows[0].members -is [array]) {
                $found=@($rows[0].members | Where-Object { "$($_.vmid)" -ceq "$($to.VmId)" })
                $m=$found[0]
                if ($found.Count -eq 1 -and $m.type -ceq 'qemu' -and (!$m.id -or $m.id -ceq "qemu/$($to.VmId)") -and
                    (!$m.node -or $m.node -ceq $to.Node) -and (!$m.name -or $m.name -ceq $to.Name) -and
                    (!$m.pool -or $m.pool -ceq $to.Pool) -and (!$m.status -or $m.status -ceq 'stopped') -and !$m.template) {
                    $obs.Pool=$rows[0].poolid
                }
            }
        }
        if ($obs.Pool -cne $to.Pool) {
            $obs.State=if ($obs.Pool) { 'wrong pool observed' } else { 'created but pool unverified' }
            $obs.Membership=if ($obs.Pool) { 'mismatch' } else { 'unverified' }
            $obs.Error="$($obs.State). Requested $($to.Pool). Observed $(if ($obs.Pool) { $obs.Pool } else { 'unknown' }). Check pool permissions and direct membership."
            return $obs
        }
        $obs.Membership='verified'
        $vm.Pool=$obs.Pool
    }
    $obs.State='observed'
    $obs.Data=$vm
    $obs.Success=$true
    $obs.Error=''
    $message="Cloned template $($Plan.Source.VmId) to VM $($to.VmId) ($($to.Name))."
    if ($to.Pool) { $message+=" Verified direct membership in $($obs.Pool)." }
    Add-Member -InputObject $obs -NotePropertyName Message -NotePropertyValue $message
    return $obs
}

function Test-PmxClonePlanIdentity {
    param([Parameter(Mandatory)]$Expected, [Parameter(Mandatory)]$Actual)
    if (-not $Expected -or -not $Actual) { return $false }
    if ($Expected.Target.Pool -cne $Actual.Target.Pool -or $Expected.ClusterIdentity -cne $Actual.ClusterIdentity -or
        $Expected.Source.Name -cne $Actual.Source.Name -or $Expected.Target.Node -cne $Actual.Target.Node -or $Expected.CloneType -cne $Actual.CloneType -or
        $Expected.Source.VmId -ne $Actual.Source.VmId -or $Expected.Source.Node -cne $Actual.Source.Node -or
        $Expected.Target.VmId -ne $Actual.Target.VmId -or $Expected.Target.Name -cne $Actual.Target.Name -or
        $Expected.PlacementPolicy -cne $Actual.PlacementPolicy -or $Expected.Disks.Count -ne $Actual.Disks.Count) { return $false }
    # New-PmxClonePlan checks fresh capacity per storage. Free space is a measurement,
    # while the provisioned disk sizes and placement are part of the confirmed plan.
    for ($i = 0; $i -lt $Expected.Disks.Count; $i++) {
        $left = $Expected.Disks[$i]; $right = $Actual.Disks[$i]
        if ($left.Slot -cne $right.Slot -or $left.Backing -cne $right.Backing -or
            $left.SourceStorage -cne $right.SourceStorage -or $left.TargetStorage -cne $right.TargetStorage -or
            $left.SizeBytes -ne $right.SizeBytes) { return $false }
    }
    return $true
}

function Show-PmxClonePlacement {
    param([Parameter(Mandatory)]$Plan)
    Write-Host ''
    Write-Host '  SOURCE DISK  ROLE   SOURCE STORAGE  TARGET STORAGE  PROVISIONED  AVAILABLE' -ForegroundColor DarkGray
    foreach ($disk in @($Plan.Disks)) {
        Write-Host ('  {0,-12} {1,-6} {2,-15} {3,-15} {4,11}  {5,11}' -f $disk.Slot,
            (Format-PmxVirtualDiskRole $disk.Roles), $disk.SourceStorage, $disk.TargetStorage,
            $disk.SizeDisplay, $disk.AvailableDisplay) -ForegroundColor White
    }
    Write-Host ''
}

function ConvertTo-PmxCloneContract {
    param(
        [Parameter(Mandatory)]$Plan,
        [Parameter(Mandatory)]$Mutation,
        $VerifiedTarget = $null
    )
    $verified = $Mutation.Success -and $Mutation.Executed -and $VerifiedTarget -and
        (!$Plan.Target.Pool -or $VerifiedTarget.Pool -ceq $Plan.Target.Pool)
    $publicDisks = @($Plan.Disks | ForEach-Object {
        [ordered]@{
            slot = $_.Slot; roles = @($_.Roles); source_storage = $_.SourceStorage
            target_storage = $_.TargetStorage; backing = $_.Backing; size_bytes = [long]$_.SizeBytes
            size_display = $_.SizeDisplay; available_bytes = [long]$_.AvailableBytes
        }
    })
    return [ordered]@{
        operation = 'clone'
        dry_run   = [bool]$Mutation.DryRun
        executed  = [bool]$Mutation.Executed
        verified  = [bool]$verified
        plan      = [ordered]@{
            source = [ordered]@{ vmid = $Plan.Source.VmId; name = $Plan.Source.Name; node = $Plan.Source.Node }
            target = [ordered]@{ vmid = $Plan.Target.VmId; name = $Plan.Target.Name; node = $Plan.Target.Node; pool=$Plan.Target.Pool }
            follow_up = @($Plan.Steps | Where-Object { $_ } | ForEach-Object { $_.Display })
            clone_type = $Plan.CloneType; placement_policy = $Plan.PlacementPolicy
            provisioned_bytes = [long]$Plan.ProvisionedBytes; provisioned_display = $Plan.ProvisionedDisplay
            disks = $publicDisks
        }
        result    = if ($verified) {
            [ordered]@{ vmid = [int]$VerifiedTarget.VmId; name = $VerifiedTarget.Name; node = $VerifiedTarget.Node; verified = $true
                pool=$VerifiedTarget.Pool; membership=$(if ($Plan.Target.Pool) { 'verified' } else { 'not-requested' }) }
        } else { $null }
        diagnostic = $Mutation.Diagnostic
    }
}
