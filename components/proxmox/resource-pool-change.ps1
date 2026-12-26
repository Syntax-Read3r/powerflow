# Domain: Proxmox | File: resource-pool-change.ps1
# Purpose: Plan, confirm, recheck and verify a single resource-pool operation.
# Functions: Get-PmxPoolChangePlan, Test-PmxPoolResult, Invoke-PmxPoolChange and evidence helpers
# Depends: config.ps1, shared.ps1, vm-change.ps1, resource-pool-model.ps1 and resource-pool-read.ps1

function Get-PmxPoolClusterIdentity {
    param($Session)
    $result = Invoke-ProxmoxManagementQuery cluster-status $Session.Connection
    if (!$result.Success -or $result.Data -isnot [array]) { return }
    $nodes = @($result.Data | Where-Object type -CEQ node)
    $local = @($nodes | Where-Object { $_.local -isnot [array] -and "$($_.local)" -in '1','true' })
    $cluster = @($result.Data | Where-Object type -CEQ cluster)
    if ($local.Count -ne 1 -or $cluster.Count -gt 1 -or (!$cluster.Count -and $nodes.Count -ne 1) -or
        @($nodes | Where-Object name -CEQ $Session.Node).Count -ne 1) { return }
    foreach ($row in @($nodes + $cluster)) {
        if ($row.name -isnot [string] -or $row.name -cnotmatch '\A[A-Za-z0-9][A-Za-z0-9._-]*\z') { return }
    }
    # Transient comparison only. Never display or persist endpoint or cluster metadata.
    $connection = $Session.Connection
    [ordered]@{
        transport=$connection.Transport; alias=$connection.Label; endpoint=$connection.Target; port=$connection.Port
        selected=$Session.Node; connected=$local[0].name; cluster=$cluster[0].name
        nodes=@($nodes.name | Sort-Object -CaseSensitive); clusterId=$cluster[0].id
    } | ConvertTo-Json -Compress
}

function Get-PmxPoolGuestIdentity {
    param($Session,$Vm)
    if (!$Vm -or $Vm.type -cne 'qemu' -or !$Vm.node -or !$Vm.name -or $null -eq $Vm.template -or $Vm.status -eq 'unknown') { return }
    $reply = Invoke-ProxmoxManagementQuery vm-config $Session.Connection @{Node=$Vm.node;Vmid=$Vm.vmid;Current=$true} -RequireObject
    if (!$reply.Success) { return }
    $data = $reply.Data
    $digest = Get-PmxConfigDigest $data
    if (!$digest -or $data.digest -isnot [string] -or $data.lock -or $data.name -isnot [string] -or $data.name -cne $Vm.name) { return }
    $template = $false
    if ($data.PSObject.Properties['template']) {
        if ($data.template -is [array] -or "$($data.template)" -notin '0','1','true','false') { return }
        $template = "$($data.template)" -in '1','true'
    }
    if ($template -ne $Vm.template) { return }
    if ($data.PSObject.Properties['smbios1'] -and $data.smbios1 -isnot [string]) { return }
    [ordered]@{
        vmid=$Vm.vmid; name=$Vm.name; node=$Vm.node; template=$Vm.template
        digest=$digest; smbios=$data.smbios1
    } | ConvertTo-Json -Compress
}

function Get-PmxPoolDirectEvidence {
    param($Session,$Model,[string]$PoolId)
    if (!$PoolId -or !$Model.Pools.ContainsKey($PoolId)) { return }
    $detail = Invoke-ProxmoxManagementQuery resource-pool-get $Session.Connection @{PoolId=$PoolId}
    $members = Get-PmxPoolMembers $Model $PoolId $detail
    if ($members.Consistent) { return $members }
}

function Get-PmxPoolChangePlan {
    param($Session,[string]$Topic,[string]$PoolId,[string]$Selector,$Options,[string]$Chosen,[switch]$AfterCreate)
    $model = (Get-PmxPoolSnapshot $Session).Model
    $create = $Topic -eq 'pool create'
    if (!$model.HasIndex -or !$model.HasGuests) {
        $reason = if ($model.Warnings.Contains('host-key')) { 'SSH host key verification failed.' }
            elseif ($model.Warnings.Contains('authentication-required')) { 'SSH authentication failed.' }
            elseif ($model.Warnings.Contains('permission-denied')) { 'Permission denied.' }
            else { 'Check access and try pmx pool list.' }
        return @{Error="Inventory unavailable. $reason"}
    }
    if ($model.Warnings.Count) { return @{Error='Pool visibility or guest membership is uncertain. Inspect pmx tree before making changes.'} }
    $query=$PoolId
    $match=Find-PmxPoolPath $model $query $Options -Chosen $Chosen -Literal:$create
    if ($match.Error) { return @{Error=$match.Error} }
    $PoolId=$match.Path
    $missing=$match.Tier -eq 'missing'
    if ($create -and !$missing) { return @{NoChange="Pool $PoolId already exists."} }
    if ($missing -and !(Test-PmxPoolId $PoolId -New)) { return @{Error='New pool segments must start with a letter.'} }
    $combined=!$create -and $missing
    if ($AfterCreate -and ($missing -or $PoolId -cne $Chosen -or $match.Paths.Count -ne 1)) { return @{Error='Unexpected destination after creation.'} }
    $parameters = @{PoolId=$PoolId}
    $fields = [ordered]@{}
    $vm = $identity = $source = $null
    if ($create) {
        $parent = Get-PmxPoolParent $PoolId
        if ($parent -and !$model.Pools.ContainsKey($parent)) { return @{Error='Create or verify the exact parent pool first.'} }
        if ($model.OrderedIds -contains $PoolId) { return @{Error='Another pool differs only in case. Review pmx pool list.'} }
        $operation = 'resource-pool-create'
        $title = 'CREATE RESOURCE POOL'
        $fields['Pool'] = $PoolId
        $fields['Parent'] = if ($parent) { $parent } else { '(root)' }
        $fields['Members'] = 'None. Only this pool will be created.'
        $warnings = @('Review inherited permissions. Guests and backup jobs stay unchanged.')
    } else {
        $hits = @(if (Test-PmxVmId $Selector) { $model.ById[[int]$Selector] }
                  else { $model.Guests | Where-Object { [string]::Equals($_.name,$Selector,[StringComparison]::OrdinalIgnoreCase) } })
        if ($hits.Count -gt 1) { return @{Error='Ambiguous name. Specify one VMID.'} }
        $vm = $hits[0]
        if (!$vm) { return @{Error='VM not found or not visible. Check pmx tree.'} }
        if ($vm.type -cne 'qemu') { return @{Error='Only QEMU VMs and QEMU templates can be moved. LXC is read only.'} }
        $source = $vm.poolId
        if ($vm.membership -eq 'unknown') { return @{Error='Source membership is unknown.'} }
        if (!$missing) {
            $destination = Get-PmxPoolDirectEvidence $Session $model $PoolId
            if (!$destination) { return @{Error='Could not confirm destination membership. Inspect pmx pool status.'} }
            if ($AfterCreate -and ($destination.GuestIds.Count + $destination.Storage + $destination.Other)) {
                return @{Error='New pool is no longer empty.'}
            }
        }
        if ($source -ceq $PoolId) { return @{NoChange='VM is already a member of this pool.';Vm=$vm} }
        $identity = Get-PmxPoolGuestIdentity $Session $vm
        if (!$identity) { return @{Error='Could not verify an unlocked VM, its owner and configuration.'} }
        $parameters.Vmid = $vm.vmid
        $operation = 'resource-pool-assign'
        $title = 'ASSIGN TO RESOURCE POOL'
        if ($source) {
            $original = Get-PmxPoolDirectEvidence $Session $model $source
            if (!$original -or !$original.GuestIds.Contains($vm.vmid)) { return @{Error='Could not confirm direct source membership.'} }
            $capability = Invoke-ProxmoxManagementQuery resource-pool-capability $Session.Connection
            if (!$capability.Success -or $capability.Data -isnot [bool] -or !$capability.Data) {
                return @{Error='Could not verify support for a single pool transfer. No change submitted.'}
            }
            $parameters.SourcePoolId = $source
            $operation = 'resource-pool-transfer'
            $title = 'TRANSFER BETWEEN RESOURCE POOLS'
        }
        $kind = if ($vm.template) { 'QEMU template' } else { 'QEMU VM' }
        $fields['Guest'] = "$kind $($vm.vmid)  $($vm.name)"
        $fields['Owner'] = $vm.node
        $fields['Power'] = "$($vm.status) (unchanged)"
        $fields['From'] = if ($source) { $source } else { 'Unassigned' }
        $fields['Search'] = "$query ($($match.Tier))"
        $fields['To'] = $PoolId
        if ($combined) {
            $title='CREATE POOL AND MOVE'
            $fields['Steps']="Create $PoolId, verify it is empty, then move VM $($vm.vmid)."
        }
        $warnings = @(
            'Inherited permissions may change. Review access to both pools.',
            'Pool-based backups may start or stop including this guest.',
            'Disks, network, startup, owner and power stay unchanged.',
            'Coordinate pool edits with other administrators.'
        )
    }
    $cluster = Get-PmxPoolClusterIdentity $Session
    if (!$cluster) { return @{Error='Could not verify the connected cluster and node.'} }
    # Include only fields relevant to this decision. The server does not support
    # an expected-source condition, so recheck as close as possible to submission.
    $comparison = [ordered]@{cluster=$cluster; operation=$operation; target=$PoolId; source=$source; vm=$identity; power=$vm.status}
    $question=if ($create) { "Create $PoolId?" }
        elseif ($combined) { "Create $PoolId and move VM $($vm.vmid) into it?" }
        else { "Move VM $($vm.vmid) to $PoolId?" }
    [pscustomobject]@{
        Question=$question; Combined=$combined
        Resolution=(@($query,$match.Tier)+@($match.Paths | Sort-Object -CaseSensitive) -join '|')
        Operation=$operation; Parameters=$parameters; Fields=$fields; Title=$title; Warnings=$warnings
        Vm=$vm; Cluster=$cluster; Identity=$identity; Comparison=($comparison | ConvertTo-Json -Compress)
    }
}

function Test-PmxPoolResult {
    param($Plan)
    $session = Get-PmxManagementSession
    if (!$session.Success -or (Get-PmxPoolClusterIdentity $session) -cne $Plan.Cluster) { return $false }
    $model = (Get-PmxPoolSnapshot $session).Model
    if ($model.Warnings.Count) { return $false }
    $target = $Plan.Parameters.PoolId
    $destination = Get-PmxPoolDirectEvidence $session $model $target
    if (!$destination) { return $false }
    if ($Plan.Operation -eq 'resource-pool-create') {
        return ($destination.GuestIds.Count + $destination.Storage + $destination.Other -eq 0)
    }
    $vm = $model.ById[$Plan.Vm.vmid]
    if (!$vm -or $vm.poolId -cne $target -or !$destination.GuestIds.Contains($vm.vmid) -or
        (Get-PmxPoolGuestIdentity $session $vm) -cne $Plan.Identity) { return $false }
    if ($Plan.Parameters.SourcePoolId) {
        $original = Get-PmxPoolDirectEvidence $session $model $Plan.Parameters.SourcePoolId
        if (!$original -or $original.GuestIds.Contains($vm.vmid)) { return $false }
    }
    return $true
}

function Invoke-PmxPoolChange {
    param([string]$Topic,[string]$PoolId,[string]$Selector,$Options)
    $session = Get-PmxManagementSession
    if (!$session.Success) { Write-PmxDisconnectedState -Session $session; return }
    $outcome = 'refused'
    $submitted = $false
    $plan = $null
    $created=$false
    $inspect = "pmx pool status $PoolId"
    try {
        $plan = Get-PmxPoolChangePlan $session $Topic $PoolId $Selector $Options
        if ($plan.NoChange) { $outcome='unchanged'; Write-Host $plan.NoChange; return }
        if ($plan.Error) { Write-Host "Refused. $($plan.Error)" -ForegroundColor Red; return }
        $target=$plan.Parameters.PoolId
        $inspect="pmx pool status $target"
        if ($plan.Combined) {
            $createParams=@{PoolId=$target}
            $createPreview=Invoke-ProxmoxManagementChange resource-pool-create $session.Connection $createParams -Preview
            if (!$createPreview.Success) { Write-Host 'Refused. Cannot preview creation.'; return }
        }
        $preview = Invoke-ProxmoxManagementChange $plan.Operation $session.Connection $plan.Parameters -Preview
        if (!$preview.Success) { Write-Host 'Refused. A safe preview could not be prepared.' -ForegroundColor Red; return }
        $native = if ($Options.ShowNative) { $preview.NativeCommand } else { '' }
        if ($plan.Combined -and $Options.ShowNative) { $native="$($createPreview.NativeCommand) then $native" }
        if ($Options.Piped -and !$Options.DryRun) { Write-Host 'Refused. Use an interactive terminal or --dry-run.'; return }
        if ($session.Config.Output -eq 'json') { Write-Host 'Pool changes use a human preview and require interactive approval.' }
        if ($Options.Explain) { Write-Host 'PowerFlow checks the cluster and membership again before each request, then reads the result back.' }
        $approved = Confirm-PmxAmberPlan -Question $plan.Question -Title $plan.Title -Fields $plan.Fields -NativeCommand $native -Warnings $plan.Warnings -DryRun:([bool]$Options.DryRun)
        if ($Options.DryRun) { $outcome='preview'; return }
        if ($approved -isnot [bool] -or !$approved) { $outcome='cancelled'; Write-Host 'Cancelled. No change submitted.'; return }

        $fresh = Get-PmxManagementSession
        $check = if ($fresh.Success) { Get-PmxPoolChangePlan $fresh $Topic $PoolId $Selector $Options $target }
        if (!$check.Comparison -or $check.Comparison -cne $plan.Comparison -or $check.Resolution -cne $plan.Resolution) {
            $outcome='stale'
            Write-Host 'Refused after revalidation. The target, access, configuration or membership changed. Review a new preview.' -ForegroundColor Yellow
            return
        }
        $script:PmxVisiblePools=$null
        $submitted = $true
        $outcome = 'unverified'
        if ($plan.Combined) {
            $creation=[pscustomobject]@{Operation='resource-pool-create';Parameters=$createParams;Cluster=$plan.Cluster}
            $first=$null
            try { $first=Invoke-ProxmoxManagementChange resource-pool-create $fresh.Connection $createParams }
            catch { $first=$null }
            $empty=Test-PmxPoolResult $creation
            if (!$first.Success -or !$empty) {
                Write-Host "Creation unverified. No move submitted. Check $inspect before a fresh preview." -ForegroundColor Yellow
                return
            }
            $created=$true
            $outcome='partial'
            $fresh=Get-PmxManagementSession
            $check=if ($fresh.Success) { Get-PmxPoolChangePlan $fresh $Topic $PoolId $Selector $Options $target -AfterCreate }
            if (!$check.Comparison -or $check.Comparison -cne $plan.Comparison) {
                Write-Host 'Refused after creation. Guest or pool evidence changed.' -ForegroundColor Yellow
                return
            }
        }
        try { $reply = Invoke-ProxmoxManagementChange $check.Operation $fresh.Connection $check.Parameters }
        catch { $reply = $null }
        if (!$reply.Success -and $reply.FailureKind -in 'permission-denied','host-key','authentication-required') {
            $outcome='denied'
            Write-Host 'Request refused. Check permissions, SSH authentication and host trust.' -ForegroundColor Red
            return
        }
        $observed = Test-PmxPoolResult $plan
        if (!$observed) {
            Start-Sleep -Milliseconds 250
            $observed = Test-PmxPoolResult $plan
        }
        if (!$observed) {
            Write-Host "Unverified. The request may have taken effect or the state changed concurrently. Check $inspect before retrying." -ForegroundColor Yellow
        } elseif (!$reply.Success) {
            $outcome='observed-unconfirmed'
            Write-Host "Requested state observed. The reply was lost and attribution is uncertain. Check $inspect." -ForegroundColor Yellow
        } else {
            $outcome='verified'
            $message = if ($plan.Vm) { "VM $($plan.Vm.vmid) is a direct member of $target." } else { "Empty pool $target exists." }
            Write-Host "Verified. $message" -ForegroundColor Green
        }
    } catch {
        if ($submitted) { Write-Host "Unverified. Inspect $inspect before retrying." -ForegroundColor Yellow }
        else { Write-Host 'Refused. Unable to verify this pool operation.' -ForegroundColor Red }
    } finally {
        if ($created -and $outcome -notin 'verified','observed-unconfirmed') {
            Write-Host "Created $target and left it in place. VM membership is unverified. Check $inspect and rerun for a fresh preview." -ForegroundColor Yellow
            $outcome='partial'
        }
        $label = if ($session.Connection.Transport -eq 'local') { 'local' } elseif ($session.Connection.Label -cmatch '\A[a-zA-Z0-9][a-zA-Z0-9_-]{0,63}\z') { $session.Connection.Label } else { 'saved-server' }
        $operation = if ($plan.Operation) { $plan.Operation } else { $Topic }
        try {
            if ($plan.Combined -and $submitted) {
                $firstOutcome=if ($created) { 'verified' } else { 'unverified' }
                Write-PmxAuditRecord -Operation resource-pool-create -Target $label -Outcome $firstOutcome -Config $session.Config
            }
            Write-PmxAuditRecord -Operation $operation -Target $label -Outcome $outcome -VmId "$($plan.Vm.vmid)" -DryRun:([bool]$Options.DryRun) -Config $session.Config }
        catch { Write-Warning 'Could not record the pool operation locally.' }
    }
}
