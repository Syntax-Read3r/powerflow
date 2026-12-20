# This module runs only in the root-owned node installation. Writers use one short
# exclusive lock for record transitions, including cross-VM fingerprint reservations.
function Invoke-JobLock {
    param([scriptblock]$Body)
    $wait=[Diagnostics.Stopwatch]::StartNew()
    while ($true) {
        try {
            $lock=[IO.File]::Open("$Store/.lock",'OpenOrCreate','ReadWrite','None')
            break
        } catch [IO.IOException] {
            if ($wait.Elapsed.TotalSeconds -ge 10) { throw }
            Start-Sleep -Milliseconds 100
        }
    }
    try { & $Body } finally { $lock.Dispose() }
}

function Read-JobRecord {
    param($Id)
    $record=[IO.File]::ReadAllText("$Store/$Id.json") | ConvertFrom-Json -AsHashtable
    if ($record.Vmid -ne $Id -or $record.Node -cne $Session.Node) { throw 'Job identity mismatch.' }
    $record
}

function Save-JobRecord {
    param($Record)
    $path="$Store/$($Record.Vmid).json"
    $temp="$path.$([guid]::NewGuid().ToString('N'))"
    $file=[IO.File]::Open($temp,'CreateNew','Write','None')
    try {
        $bytes=[Text.Encoding]::UTF8.GetBytes(($Record | ConvertTo-Json -Compress))
        $file.Write($bytes,0,$bytes.Length)
        $file.Flush($true)
    } finally { $file.Dispose() }
    [IO.File]::Move($temp,$path,$true)
}

function Get-BootIdentity {
    param($Id)
    $processId=[IO.File]::ReadAllText("/run/qemu-server/$Id.pid").Trim()
    if ($processId -cnotmatch '\A[1-9][0-9]*\z') { throw 'Invalid QEMU process.' }
    $stat=[IO.File]::ReadAllText("/proc/$processId/stat")
    $started=($stat.Substring($stat.LastIndexOf(')')+2) -split ' ')[19]
    if ($started -cnotmatch '\A[0-9]+\z') { throw 'Missing process start.' }
    Get-PmxGuestHash "$([IO.File]::ReadAllText('/proc/sys/kernel/random/boot_id'))/$processId/$started"
}

function Get-JobTime { [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() }

function Test-JobSlot {
    param($Id)
    !(Test-Path -LiteralPath "$Store/$Id.json") -and !(Test-Path -LiteralPath "$Store/$Id.consumed")
}

function Get-JobTarget {
    param($Record,[switch]$BeforeHook,[switch]$AfterHook,[switch]$Running,[switch]$History)
    $target=Get-PmxGuestTarget $Session "$($Record.Vmid)"
    $cfg=$target.Details.Config
    if (!$target.Success -or !$target.Uuid -or $target.Uuid -cne $Record.Uuid -or $target.Vm.Template -or
        $target.Vm.Name -cne $Record.Name -or $cfg.name -cne $Record.Name -or $cfg.template -eq 1) { throw 'VM identity changed.' }
    if ($History) { return $target }
    if ($Record.Pool -and !$target.Vm.PoolReported) {
        $membership=Get-PmxCloneObservation $Session @{Target=$Record} -OwnerPower
        if (!$membership.Success) { throw 'Membership unavailable.' }
        $target.Vm.Pool=$membership.Pool
    }
    if ($target.Locked -or $target.Details.Status.lock -or $cfg.digest -cnotmatch '\A[a-f0-9]{40}\z' -or
        (!$AfterHook -and $cfg.digest -cne $Record.Digest) -or (Get-PmxAgentSetting $cfg.agent) -ne 'Enabled' -or
        ($Record.Pool -and $target.Vm.Pool -cne $Record.Pool) -or
        ($BeforeHook -and $cfg.hookscript) -or (!$BeforeHook -and $cfg.hookscript -cne $HookVolume)) { throw 'Configuration changed.' }
    if ($Running) {
        if ((Get-PmxSetupTargetError $target -Sync) -or !$Record.Boot -or (Get-BootIdentity $Record.Vmid) -cne $Record.Boot) { throw 'Boot changed.' }
    } elseif ($target.Details.Status.status -cne 'stopped' -or (Test-Path -LiteralPath "$Store/$($Record.Vmid).consumed")) { throw 'VM already started.' }
    $target
}

function Register-FirstBootJob {
    param($Request)
    Invoke-JobLock {
        if (!(Test-JobSlot $Request.Vmid)) { throw 'Existing record.' }
        $record=$Request.Clone()
        $record+=@{
            State='failed'; Reason='Registration interrupted. Inspect the hook.'; Boot=''; Deadline=0L
            HostnameState='not-attempted'; FingerprintState='not-attempted'; Fingerprint=''
            Previous=''; Hostname=''; Backup=''
        }
        $target=Get-JobTarget $record -BeforeHook
        Save-JobRecord $record
        Set-JobHook $record
        $updated=Get-JobTarget $record -AfterHook
        $edit=@{Kind='hook'}
        if ((Get-PmxConfigShape $updated.Details.Config $edit) -cne (Get-PmxConfigShape $target.Details.Config $edit)) { throw 'Unexpected edit.' }
        $record.Digest=$updated.Details.Config.digest
        $record.State='pending'
        $record.Reason=''
        Save-JobRecord $record
    }
}

function Cancel-FirstBootJob {
    param($Request)
    Invoke-JobLock {
        $record=Read-JobRecord $Request.Vmid
        if ($record.State -cne 'pending' -or $record.JobId -cne $Request.JobId -or
            $record.Uuid -cne $Request.Uuid -or $record.Digest -cne $Request.Digest) { throw 'Job changed.' }
        $target=Get-JobTarget $record
        $record.State='cancelled'
        $record.Reason='Disarmed. Hook removal unverified.'
        Save-JobRecord $record
        Set-JobHook $record -Remove
        $after=Get-JobTarget $record -History
        $edit=@{Kind='hook'}
        if ($after.Details.Config.hookscript -or
            (Get-PmxConfigShape $target.Details.Config $edit) -cne (Get-PmxConfigShape $after.Details.Config $edit)) { throw 'Check hook.' }
        $record.Reason=''
        Save-JobRecord $record
    }
}

function Get-FirstBootStatus {
    param($Id)
    $r=Read-JobRecord $Id
    $target=Get-JobTarget $r -History
    $r.CurrentBoot=if ($target.Running) { Get-BootIdentity $Id } else { '' }
    $r.Remaining=if ($r.State -in 'claimed','running','editing') { [math]::Max(0L,($r.Deadline-(Get-JobTime))) } else { 0 }
    $r.Armed=$false
    if ($r.State -eq 'pending') {
        try { $null=Get-JobTarget $r; $r.Armed=$true }
        catch { $r.Reason='Pending record exists but the stopped VM and hook could not be confirmed.' }
    } elseif ($r.State -in 'claimed','running','editing' -and !$r.Remaining) {
        $r.State='timeout'
        $r.Reason='Worker deadline elapsed. Inspect the VM and any backups.'
    }
    $r.Remove('Deadline')
    $r
}

function Start-FirstBootEvent {
    param($Id)
    Invoke-JobLock {
        $r=Read-JobRecord $Id
        if ($r.State -cne 'pending') { return }
        $r.State='claimed'
        $r.Deadline=(Get-JobTime)+180
        try {
            $r.Boot=Get-BootIdentity $Id
            Save-JobRecord $r
            Start-JobService $r
        } catch {
            $r.State='failed'
            $r.Reason='First start consumed. Worker launch unconfirmed.'
            Save-JobRecord $r
        }
    }
}

function Save-WorkerState {
    param($Record)
    Invoke-JobLock {
        $current=Read-JobRecord $Record.Vmid
        if ($current.JobId -cne $Record.JobId -or $current.State -notin 'running','editing') { throw 'Inactive job.' }
        if ($Record.Fingerprint) {
            foreach ($path in [IO.Directory]::EnumerateFiles($Store,'*.json')) {
                $other=[IO.File]::ReadAllText($path) | ConvertFrom-Json -AsHashtable
                if ($other.JobId -cne $Record.JobId -and $Record.Fingerprint -cin @($other.Fingerprint,$other.ObservedKey)) {
                    $Record.FingerprintState='duplicate'
                    $Record.State='review'
                    $Record.Reason='Known duplicate Ed25519 fingerprint. Verify independently before SSH.'
                }
            }
        }
        Save-JobRecord $Record
    }
}

function Invoke-FirstBootWorker {
    param($Id,$JobId)
    $r=Invoke-JobLock {
        $saved=Read-JobRecord $Id
        if ($saved.State -cne 'claimed' -or $saved.JobId -cne $JobId) { return }
        $saved.State='running'
        Save-JobRecord $saved
        $saved
    }
    if (!$r) { return }
    $Session.FirstBoot=$r
    try {
        while ((Get-JobTime) -lt $r.Deadline) {
            $target=Get-JobTarget $r -Running
            $before=Get-PmxSetupState $Session $target
            if (!$before.Retryable) { break }
            Start-Sleep -Seconds 2
        }
        if ((Get-JobTime) -ge $r.Deadline) {
            $r.State='timeout'; $r.Reason='Agent readiness deadline elapsed.'
        } elseif ($before.Error) {
            $r.State='review'; $r.Reason=$before.Error
        } else {
            $r.Previous=$before.Static
            $r.Fingerprint=$before.Fingerprint
            $r.FingerprintState='unverified'
            $r.HostnameState='unverified'
            if ($before.Plan.State -eq 'unchanged' -and $before.Resolved -eq '1') {
                $r.Hostname=$r.Name
                $r.HostnameState='verified'
            }
            if (!$before.Fingerprint) {
                $r.FingerprintState='unavailable'
                $r.State='review'; $r.Reason='Missing Ed25519 fingerprint. Verify the guest independently.'
            } elseif ($before.Plan.State -eq 'unchanged') {
                $null=Get-JobTarget $r -Running
                $r.FingerprintState='verified'
                if ($r.Hostname) { $r.State='complete' }
                else { $r.State='review'; $r.Reason='Local hostname resolution failed.' }
            } else {
                # Reserve the observed key under the same lock as other jobs before editing.
                Save-WorkerState $r
                if ($r.State -eq 'review') { return }
                $r.State='editing'
                $r.Backup="/var/backups/powerflow-hostname-$JobId"
                Save-WorkerState $r
                if ($r.State -eq 'review') { return }
                $result=Invoke-PmxReviewedHostnameChange $Session $target $before -BeforeWrite {
                    $null=Get-JobTarget $r -Running
                    if ((Get-JobTime) -ge $r.Deadline) { throw 'Expired.' }
                }
                $null=Get-JobTarget $r -Running
                if ($result.Data.NameVerified) { $r.Hostname=$r.Name; $r.HostnameState='verified' }
                $r.ObservedKey=$result.Data.ObservedKey
                if ($r.ObservedKey) {
                    $r.FingerprintState=if ($r.ObservedKey -ceq $r.Fingerprint) { 'verified' } else { 'changed' }
                }
                if ($result.State -ceq 'verified' -and $r.Hostname -and $r.FingerprintState -ceq 'verified') { $r.State='complete' }
                else { $r.State='review'; $r.Reason=$result.Message }
            }
        }
    } catch {
        $r.State='failed'
        $r.Reason='Worker stopped. Verify the owner, VM configuration, boot and any backups.'
    }
    Save-WorkerState $r
}
