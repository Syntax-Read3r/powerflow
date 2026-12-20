# Follow-up changes are scoped to the exact target established by the verified full clone.
function Test-PmxDeploymentSource {
    param($Session,$Details,$Vmid,$Start,$Setup)
    $cfg=$Details.Config
    $uuid=Get-PmxVmUuid $cfg
    if (!$uuid -or !(Get-PmxConfigDigest $cfg) -or $cfg.name -cne $Details.Vm.Name -or $cfg.template -ne 1 -or
        $cfg.lock -or $Details.Status.lock -or $Details.Status.status -cne 'stopped') {
        return @{Error='Cannot verify a stopped, unlocked template with a unique UUID, name and digest.'}
    }
    if ($Start) {
        $preview=Invoke-ProxmoxManagementChange -Operation vm-start -Connection $Session.Connection -Parameters @{Vmid=$Vmid} -Preview
        if (!$preview.Success) { return @{Error='Start preflight failed on the selected owner.'} }
    }
    if ($Setup) {
        if ((Get-PmxAgentSetting $cfg.agent) -ne 'Enabled' -or $cfg.hookscript -or $cfg.cicustom -or
            @($cfg.PSObject.Properties | Where-Object { $_.Name -match '^(scsi|ide|virtio|sata)\d+$' -and $_.Value -match 'cloudinit' }).Count) {
            return @{Error='Setup needs an enabled guest agent and a template without cloud-init or an existing hook.'}
        }
        $check=Invoke-ProxmoxManagementQuery -Operation first-boot-check -Connection $Session.Connection -Parameters @{Vmid=$Vmid;Node=$Session.Node}
        if (!$check.Success -or $check.Data.version -cne '1' -or $check.Data.node -cne $Session.Node -or
            $check.Data.hook -cne 'local:snippets/powerflow-first-boot' -or $check.Data.available -isnot [bool] -or !$check.Data.available) {
            return @{Error='First-boot helper, local snippets storage or free job slot unavailable. Check the owner installation.'}
        }
    }
    @{Success=$true;Uuid=$uuid}
}

function New-PmxDeployment {
    param($Plan)
    @{
        Power='unknown'; Config=$null; Digest=''; Uuid=''; Attempted=$false; Running=$false
        JobId=([guid]::NewGuid().ToString('N')); Job=$null; Registered=$false; RegistrationAttempted=$false
        Error=''; Complete=$false; Uncertain=$false
    }
}

function Get-PmxConfigShape {
    param($Config,$Edit)
    $shape=[ordered]@{}
    foreach ($key in @($Config.PSObject.Properties.Name | Sort-Object -CaseSensitive)) {
        if ($key -eq 'digest' -or ($Edit.Kind -eq 'cpu' -and $key -eq 'cores') -or
            ($Edit.Kind -eq 'memory' -and $key -eq 'memory') -or ($Edit.Kind -eq 'hook' -and $key -eq 'hookscript')) { continue }
        $value=$Config.$key
        if ($Edit.Kind -eq 'disk' -and $key -eq $Edit.Disk) { $value=$value -replace ',size=[^,]+','' }
        $shape[$key]=$value
    }
    ConvertTo-Json -InputObject $shape -Depth 10 -Compress
}

function Get-PmxDeploymentTarget {
    param($Session,$Plan,$State,[switch]$Initial,$Edit,[switch]$Running)
    $to=$Plan.Target
    $State.Power='unknown'
    $cluster=Get-PmxCloneCluster $Session $to.Node
    if (!$cluster.Success -or $cluster.Identity -cne $Plan.ClusterIdentity) { return @{Error='Cluster identity changed.'} }
    $obs=Get-PmxCloneObservation $Session $Plan -OwnerPower
    if (!$obs.Success) { return $obs }
    $details=Get-PmxManagedVmDetails -Session $Session -Vm $obs.Data
    $cfg=$details.Config
    $digest=Get-PmxConfigDigest $cfg
    $uuid=Get-PmxVmUuid $cfg
    if (!$details.Success -or !$uuid -or $uuid -ceq $Plan.SourceUuid -or (!$Initial -and $uuid -cne $State.Uuid) -or
        !$digest -or $cfg.name -cne $to.Name -or $cfg.template -eq 1 -or $cfg.lock -or $details.Status.lock -or
        ($details.Status.name -and $details.Status.name -cne $to.Name) -or
        ($details.Status.vmid -and $details.Status.vmid -ne $to.VmId)) {
        return @{Error='Cannot verify clone UUID, configuration, owner power or lock.'}
    }
    $power=$details.Status.status
    if ($power -cin 'running','stopped') { $State.Power=$power }
    $obs.Data.Status=$State.Power
    if ($Initial) {
        if ($Plan.Setup -and ($cfg.hookscript -or $cfg.cicustom -or (Get-PmxAgentSetting $cfg.agent) -ne 'Enabled' -or
            @($cfg.PSObject.Properties | Where-Object { $_.Name -match '^(scsi|ide|virtio|sata)\d+$' -and $_.Value -match 'cloudinit' }).Count)) {
            return @{Error='Unexpected hook or disabled guest agent on clone.'}
        }
        if ($details.Disks.Count -ne $Plan.Disks.Count) { return @{Error='Clone disk count changed.'} }
        foreach ($disk in $Plan.Disks) {
            $actual=@($details.Disks | Where-Object Disk -CEQ $disk.Slot)
            if ($actual.Count -ne 1 -or $actual[0].Storage -cne $disk.TargetStorage -or
                $actual[0].SizeBytes -ne $disk.SizeBytes -or $actual[0].Backing -ceq $disk.Backing) {
                return @{Error='Independent clone disk placement or size could not be verified.'}
            }
        }
        $State.Uuid=$uuid
    } else {
        if ((!$Edit -and $digest -cne $State.Digest) -or
            (Get-PmxConfigShape $cfg $Edit) -cne (Get-PmxConfigShape $State.Config $Edit)) {
            return @{Error='Clone configuration changed outside the approved steps.'}
        }
        if ($Edit) {
            $verified=switch ($Edit.Kind) {
                cpu { $cfg.cores -eq $Edit.Value }
                memory { $cfg.memory -eq $Edit.Value }
                disk { ($details.Disks | Where-Object Disk -CEQ $Edit.Disk).SizeBytes -eq $Edit.Value }
                hook { $cfg.hookscript -ceq 'local:snippets/powerflow-first-boot' }
            }
            if (!$verified) { return @{Error="Could not verify $($Edit.Kind) change."} }
        }
    }
    $State.Digest=$digest
    $State.Config=$cfg.PSObject.Copy()
    if (!$Running -and $power -ceq 'running') { return @{Error='External start observed. No additional start sent.';External=$true} }
    if ($power -cne $(if ($Running) { 'running' } else { 'stopped' })) { return @{Error="Owner reports $($State.Power)."} }
    $obs
}

function Read-PmxDeploymentJob {
    param($Session,$Plan,$State)
    $job=Get-PmxFirstBootJob $Session $Plan.Target.VmId
    if (!$job -or $job.JobId -cne $State.JobId -or $job.Uuid -cne $State.Uuid -or
        $job.Name -cne $Plan.Target.Name -or $job.Digest -cne $State.Digest -or
        ($State.Job.Boot -and $job.Boot -cne $State.Job.Boot)) {
        $State.Job=$null
        $State.Uncertain=$true
        return $false
    }
    $State.Job=$job
    return $true
}

function Wait-PmxDeploymentJob {
    param($Session,$Plan,$State)
    $timer=[Diagnostics.Stopwatch]::StartNew()
    $limit=180
    for ($attempt=0; $attempt -le 91; $attempt++) {
        if (!(Read-PmxDeploymentJob $Session $Plan $State)) {
            $State.Uncertain=$true
            $State.Error='Matching job or boot unavailable. The worker may still be running.'
            return
        }
        $job=$State.Job
        if ($job.State -notin 'pending','claimed','running','editing') { break }
        if ($job.State -eq 'pending' -and $attempt -ge 2) { break }
        if ($job.Boot -and $job.Boot -cne $job.CurrentBoot) { break }
        if ($job.Boot) { $limit=[math]::Min([double]$limit,$timer.Elapsed.TotalSeconds+[double]$job.Remaining) }
        if ($timer.Elapsed.TotalSeconds -ge $limit) {
            if (!(Read-PmxDeploymentJob $Session $Plan $State)) { $State.Error='Final job check unavailable.'; return }
            $job=$State.Job
            break
        }
        Start-Sleep -Seconds 2
    }
    if ($job.State -cne 'complete' -or !$job.Boot -or $job.Boot -cne $job.CurrentBoot -or
        $job.HostnameState -cne 'verified' -or $job.Hostname -cne $Plan.Target.Name -or
        $job.FingerprintState -cne 'verified' -or $job.Fingerprint -cnotmatch '\ASHA256:[A-Za-z0-9+/]{43}\z' -or $job.Reason) {
        $State.Error="Setup $($job.State). $($job.Reason) Check the job and boot before using SSH."
    }
}

function Invoke-PmxDeployment {
    param($Session,$Plan,$State,[switch]$Json)
    $to=$Plan.Target
    if (!$Plan.Start -and !$Plan.Setup) { $State.Complete=$true; return }
    if ($Plan.Setup) {
        $guard=Get-PmxDeploymentTarget $Session $Plan $State
        if (!$guard.Success) { $State.Error=$guard.Error; return }
        $p=@{Vmid=$to.VmId;Node=$to.Node;Name=$to.Name;Uuid=$State.Uuid;JobId=$State.JobId;Digest=$State.Digest}
        if ($to.Pool) { $p.Pool=$to.Pool }
        $State.RegistrationAttempted=$true
        try { $registered=Invoke-ProxmoxManagementChange -Operation first-boot-register -Connection $Session.Connection -Parameters $p }
        catch { $registered=$null }
        $guard=Get-PmxDeploymentTarget $Session $Plan $State -Edit @{Kind='hook'}
        $matched=Read-PmxDeploymentJob $Session $Plan $State
        if (!$registered.Success -or !$guard.Success -or !$matched -or $State.Job.State -cne 'pending' -or !$State.Job.Armed) {
            $State.Error="Registration not confirmed. $($guard.Error)"
            $State.Uncertain=!$matched
            return
        }
        $State.Registered=$true
        if (!$Json) { Write-Host '  First-boot setup registered and verified while stopped.' -ForegroundColor Green }
        if (!$Plan.Start) { $State.Complete=$true; return }
    }
    if ($Plan.Setup -and (!(Read-PmxDeploymentJob $Session $Plan $State) -or $State.Job.State -cne 'pending' -or !$State.Job.Armed)) {
        $State.Power=Get-PmxOwnerPower $Session $to
        $State.Error=if ($State.Power -ceq 'running') { 'External start observed. No additional start sent.' } else { 'Pending job changed before start.' }
        return
    }
    $guard=Get-PmxDeploymentTarget $Session $Plan $State
    if (!$guard.Success) {
        $State.Error=$guard.Error
        if ($guard.External -and $Plan.Setup) { $null=Read-PmxDeploymentJob $Session $Plan $State }
        return
    }
    $State.Attempted=$true
    try { $reply=Invoke-ProxmoxManagementChange -Operation vm-start -Connection $Session.Connection -Parameters @{Vmid=$to.VmId} }
    catch { $reply=$null }
    for ($i=0; $i -lt 3; $i++) {
        if ($i) { Start-Sleep -Seconds 1 }
        $State.Power=Get-PmxOwnerPower $Session $to
        if ($State.Power -eq 'running') { break }
    }
    if ($State.Power -ne 'running') {
        if ($Plan.Setup) { $null=Read-PmxDeploymentJob $Session $Plan $State }
        $State.Error='Start did not verify. No retry sent.'
        return
    }
    $guard=Get-PmxDeploymentTarget $Session $Plan $State -Running
    if (!$guard.Success) { $State.Error=$guard.Error; return }
    $State.Running=$true
    if (!$Json) { Write-Host "  VM $($to.VmId) running on $($to.Node)." -ForegroundColor Green }
    if ($Plan.Setup) {
        if (!$Json) { Write-Host '  Following first-boot setup on the owner…' -ForegroundColor Cyan }
        Wait-PmxDeploymentJob $Session $Plan $State
        $final=Get-PmxDeploymentTarget $Session $Plan $State -Running
        if (!$final.Success) { $State.Error=$final.Error; $State.Running=$false }
    }
    if (!$reply.Success) { $State.Error="Start reply unconfirmed. No retry sent. $($State.Error)"; $State.Uncertain=$true }
    $State.Complete=!$State.Error
}

function Get-PmxDeploymentRecovery {
    param($Plan,$State)
    $id=$Plan.Target.VmId
    "pmx vm status $id"
    if ($Plan.Setup) {
        "pmx vm first-boot status $id"
        if ($State.Job.Armed -and $State.Job.State -eq 'pending' -and $State.Power -eq 'stopped') { "pmx vm first-boot cancel $id --dry-run" }
    }
}

function Show-PmxDeployment {
    param($Plan,$State)
    if ($State.Job) { Show-PmxFirstBootJob $State.Job }
    if ($State.Complete) {
        if ($Plan.Start) { Write-Host '  Complete' -ForegroundColor Green }
        else { Write-Host '  Pending first boot. VM remains stopped.' -ForegroundColor Cyan }
        return
    }
    Write-Host "  Incomplete. $($State.Error) Power $($State.Power)." -ForegroundColor Yellow
    if ($Plan.Setup -and !$State.Job) {
        if ($State.RegistrationAttempted) { Write-Host '  Job state unknown. Check registration before starting.' }
        else { Write-Host '  No first-boot job submitted.' }
    }
    if ($State.Job.Armed -and $State.Power -eq 'stopped') { Write-Host '  The next deliberate start can still trigger setup.' }
    foreach ($command in Get-PmxDeploymentRecovery $Plan $State) { Write-Host "  $command" -ForegroundColor Cyan }
}
