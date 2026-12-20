# Read the fixed owner helper's public projection. Never expose raw records or stderr.
function Get-PmxFirstBootJob {
    param($Session,$Vmid)
    try {
        $read=Invoke-ProxmoxManagementQuery -Operation first-boot-status -Connection $Session.Connection -Parameters @{Vmid=$Vmid;Node=$Session.Node}
    } catch { return }
    $job=$read.Data
    if (!$read.Success -or $job.Vmid -ne $Vmid -or $job.Node -cne $Session.Node -or !(Test-PmxGuestName $job.Name) -or
        $job.JobId -cnotmatch '\A[0-9a-f]{32}\z' -or $job.Digest -cnotmatch '\A[0-9a-f]{40}\z' -or
        $job.Uuid -cnotmatch '\A[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}\z' -or
        $job.State -cnotin 'pending','claimed','running','editing','complete','review','timeout','cancelled','failed' -or
        $job.Armed -isnot [bool] -or ($job.Armed -and $job.State -cne 'pending') -or
        $job.HostnameState -cnotin 'not-attempted','verified','unverified' -or
        $job.FingerprintState -cnotin 'not-attempted','unavailable','duplicate','changed','unverified','verified' -or
        ($job.Fingerprint -and $job.Fingerprint -cnotmatch '\ASHA256:[A-Za-z0-9+/]{43}\z') -or
        ($job.Backup -and $job.Backup -cnotmatch '\A/var/backups/powerflow-hostname-[a-f0-9]{32}\z') -or
        ($job.Previous -and !(Test-PmxGuestName $job.Previous)) -or ($job.Hostname -and !(Test-PmxGuestName $job.Hostname)) -or
        ($job.Boot -and $job.Boot -cnotmatch '\A[a-f0-9]{64}\z') -or
        ($job.CurrentBoot -and $job.CurrentBoot -cnotmatch '\A[a-f0-9]{64}\z') -or
        $job.Remaining -notmatch '\A[0-9]{1,3}\z' -or [int]$job.Remaining -gt 180) { return }
    if ($job.State -ceq 'complete' -and (!$job.Boot -or $job.HostnameState -cne 'verified' -or
        $job.Hostname -cne $job.Name -or $job.FingerprintState -cne 'verified' -or !$job.Fingerprint -or $job.Reason)) { return }
    $job.Reason=ConvertTo-PmxDisplayText $job.Reason
    $job
}

function Show-PmxFirstBootJob {
    param($Job)
    Write-Host "  First boot for VM $($Job.Vmid) ($($Job.Name)) · $($Job.State)"
    if ($Job.Reason) { Write-Host "  $($Job.Reason)" -ForegroundColor Yellow }
    if ($Job.Boot -and $Job.CurrentBoot -cne $Job.Boot) { Write-Host '  Historical result from an earlier boot.' -ForegroundColor Yellow }
    if ($Job.State -eq 'pending') { Write-Host "  Armed for next start · $($Job.Armed)" }
    if ($Job.Previous) { Write-Host "  Hostname · $($Job.Previous) → $($Job.Name) · $($Job.HostnameState)" }
    if ($Job.FingerprintState -ne 'not-attempted') {
        $keyState=$Job.FingerprintState
        if ($keyState -eq 'verified' -and $Job.Previous -cne $Job.Name -and $Job.HostnameState -eq 'verified') { $keyState='verified unchanged' }
        Write-Host "  Ed25519 · $($Job.Fingerprint) · $keyState"
    }
    if ($Job.Backup) { Write-Host "  Check guest backups in $($Job.Backup)" }
}

function Invoke-PmxFirstBoot {
    param([object[]]$Arguments)
    $job=$mutation=$null
    if ($Arguments -contains '--help') { Show-PmxHelp; return }
    $parsed=ConvertFrom-PmxArguments -Arguments $Arguments -SwitchOptions (Get-PmxGlobalSwitchMap) -MaxPositionals 2
    $json=$Arguments -contains '--json'
    $action,$id=$parsed.Positionals
    $reason=''
    if (!$parsed.Success -or $action -cnotin 'status','cancel' -or !(Test-PmxVmId $id)) {
        $reason='Use pmx vm first-boot status <vmid> or pmx vm first-boot cancel <vmid> [--dry-run].'
    } else {
        $session=Get-PmxManagementSession
        $mode=Get-PmxOutputMode -Options $parsed.Options -Config $session.Config
        if (!$session.Success -or !$mode.Success) { $reason='Check the selected owner connection and output options.' }
        else {
            $json=$mode.Mode -eq 'json'
            $parsed.Options.Json=$json
            $job=Get-PmxFirstBootJob $session $id
            if (!$job) { $reason='Matching first-boot job unavailable. Check the VM identity and helper on its owner.' }
        }
    }
    if (!$reason -and $action -eq 'cancel') {
        if (!$job.Armed -or $job.State -ne 'pending') { $reason='Only an armed pending job on a stopped VM can be cancelled.' }
        else {
            $parameters=@{Vmid=$id;Node=$session.Node;JobId=$job.JobId;Uuid=$job.Uuid;Digest=$job.Digest}
            $review={
                $now=Get-PmxFirstBootJob $session $id
                if (!$now.Armed -or $now.JobId -cne $job.JobId -or $now.Digest -cne $job.Digest -or $now.Uuid -cne $job.Uuid) {
                    return @{Error='Pending job changed.'}
                }
                [pscustomobject]@{Success=$true;Parameters=$parameters}
            }.GetNewClosure()
            $verify={
                $now=Get-PmxFirstBootJob $session $id
                if ($now.JobId -cne $job.JobId -or $now.State -cne 'cancelled' -or $now.Reason) { return @{Error='Check current job and hook.'} }
                @{Success=$true;Message="First-boot job cancelled on VM $id.";Job=$now}
            }.GetNewClosure()
            $mutation=Invoke-PmxAmberMutation -Session $session -Operation first-boot-cancel -Parameters $parameters -Title 'CANCEL FIRST-BOOT SETUP' `
                -Fields ([ordered]@{VM="$id $($job.Name)";Owner=$job.Node;Action='Disarm the pending job and detach its hook'}) `
                -Options $parsed.Options -Revalidate $review -Verify $verify -VmId "$id"
            if ($mutation.Verification.Job) { $job=$mutation.Verification.Job }
            $reason=$mutation.Error
        }
    }
    if ($json) {
        $public=if ($job) { $job | Select-Object Vmid,Name,Node,State,Armed,Remaining,Previous,Hostname,HostnameState,Fingerprint,FingerprintState,Backup,Reason,
            @{Name='Current';Expression={[bool]($_.Boot -and $_.Boot -ceq $_.CurrentBoot)}} }
        Write-PmxJson ([ordered]@{operation='first-boot';action=$action;dry_run=[bool]$parsed.Options.DryRun;result=$public;error=$reason})
    } elseif ($reason -and !$mutation) { Write-Host "  $reason" -ForegroundColor Yellow }
    elseif ($action -eq 'status') { Show-PmxFirstBootJob $job }
}
