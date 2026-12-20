# Domain: Proxmox | Local ZFS status, explicit mirror selection and plan review.
# Depends on zfs-model.ps1, shared.ps1 and local platform ZFS adapters.

function Write-PmxZfsMember {
    param($Item,[string]$Label,[int]$Indent)
    $counts=foreach ($key in 'Read','Write','Checksum') {
        if ("$($Item.$key)" -match '^\d+$') { $Item.$key } else { '?' }
    }
    $line=ConvertTo-PmxDisplayText "$Label  $($Item.State)  $($counts -join ' / ')"
    Write-Host ((' ' * $Indent) + $line)
}

function Format-PmxZfsCapacity {
    param([long]$Bytes)
    if ($Bytes -ge 1TB) { return '{0:N2} TiB' -f ($Bytes / 1TB) }
    Format-PmxBytes $Bytes
}

function Write-PmxZfsStatus {
    param($Snapshot)
    $s=$Snapshot
    Write-Host (ConvertTo-PmxDisplayText "ZFS  $($s.Name) on $($s.Node)  |  $($s.State)  |  GUID $($s.Guid)") -ForegroundColor Cyan
    Write-Host "  Size $(Format-PmxZfsCapacity $s.Size)  |  allocated $(Format-PmxZfsCapacity $s.Allocated)  |  pool free $(Format-PmxZfsCapacity $s.Free)"
    Write-Host "  Scan  $(ConvertTo-PmxDisplayText $s.Scan)"
    if ($s.Groups.Count) {
        $errors=if ($null -eq $s.DataErrors) { 'unknown' } else { $s.DataErrors }
        Write-Host "  Data errors $errors  |  counters below are read / write / checksum"
        Write-PmxZfsMember $s 'Pool' 0
        foreach ($item in $s.Groups) {
            $top="$($item.Name)  ashift $(if ($item.Ashift) { $item.Ashift } else { '?' })"
            Write-PmxZfsMember $item $top 2
            foreach ($leaf in $item.Leaves) {
                Write-PmxZfsMember $leaf $leaf.Name 4
                if ($leaf.Path -and $leaf.Path -cne $leaf.Name) { Write-Host "      member $(ConvertTo-PmxDisplayText $leaf.Path)" }
            }
        }
    }
    if (!$s.Groups.Count -or $s.Issues -match 'vdev|nested') {
        foreach ($line in $s.Display) {
            $indent=[math]::Min(16,$line.Length-$line.TrimStart().Length)
            Write-Host ((' ' * $indent) + (ConvertTo-PmxDisplayText $line))
        }
    }
    try { Assert-PmxZfsTopology $s }
    catch { Write-Host (ConvertTo-PmxDisplayText "  Inspection only. $($_.Exception.Message)") -ForegroundColor Yellow }
    if ($s.BootPool) { Write-Host '  Boot pool. Additional data disks will not become bootable.' -ForegroundColor Yellow }
}

function Write-PmxZfsDisk {
    param($Disk,[string]$Prefix)
    $bay=if ($Disk.Bay) { $Disk.Bay } else { 'unverified' }
    $id=if ($Disk.Id) { $Disk.Id } else { 'WWN unavailable' }
    Write-Host (ConvertTo-PmxDisplayText "$Prefix $id  ($($Disk.Path))")
    Write-Host ('    ' + (ConvertTo-PmxDisplayText "$($Disk.Model)  |  serial $($Disk.Serial)  |  bay $bay"))
    Write-Host ('    ' + (ConvertTo-PmxDisplayText "$($Disk.Size) bytes  |  sectors $($Disk.Logical)/$($Disk.Physical)  |  $($Disk.MajorMinor)  seq $($Disk.DiskSeq)"))
}

function Show-PmxZfsCandidates {
    param($Snapshot,$Candidates)
    $reason=$null
    try { Assert-PmxZfsTopology $Snapshot } catch { $reason=$_.Exception.Message }
    Write-Host (ConvertTo-PmxDisplayText "ZFS candidates for $($Snapshot.Name) on $($Snapshot.Node)") -ForegroundColor Cyan
    if ($reason) { Write-Host (ConvertTo-PmxDisplayText "Selection blocked. $reason") -ForegroundColor Yellow }
    if (!$Candidates.Count) { Write-Host 'Physical inventory unavailable or empty. No disks selectable.'; return }
    foreach ($disk in $Candidates) {
        $label=if (!$reason -and $disk.Eligible) { 'Eligible' } else { 'Blocked' }
        Write-PmxZfsDisk $disk $label
        foreach ($why in $disk.Reasons) { Write-Host "    - $(ConvertTo-PmxDisplayText $why)" -ForegroundColor Yellow }
    }
    Write-Host 'Check bays and controllers. Eligibility cannot establish disposability.'
}

function Test-PmxZfsTerminal {
    return !([Console]::IsInputRedirected -or [Console]::IsOutputRedirected)
}

function Select-PmxZfsPairs {
    param($Pool,$Candidates)
    $options=@($Candidates | Where-Object Eligible)
    if ($options.Count -lt 2) { throw 'Fewer than two eligible disks. Review pmx zfs candidates.' }
    Write-Host 'Choose both disks in each mirror by number. Nothing is preselected.'
    Write-Host 'After each pair, press Enter to review. U undoes one choice. Q cancels.'
    for ($i=0; $i -lt $options.Count; $i++) { Write-PmxZfsDisk $options[$i] "[$($i+1)]" }
    $choices=[Collections.Generic.List[int]]::new()
    while ($true) {
        $side=if ($choices.Count % 2) { 'second' } else { 'first' }
        $prompt=if ($choices.Count -eq $options.Count -and !($choices.Count % 2)) {
            'All disks paired. Enter to review, U to undo or Q to cancel'
        } else { "Mirror $([math]::Floor($choices.Count/2)+1), $side disk" }
        $answer=Read-Host $prompt
        if ($null -eq $answer -or $answer -eq 'q') { return }
        if ($answer -eq 'u') {
            if ($choices.Count) { $choices.RemoveAt($choices.Count-1) }
        } elseif ($answer -ceq '' -and $choices.Count -and !($choices.Count % 2)) { break }
        elseif ($answer -cnotmatch '\A[1-9][0-9]{0,5}\z' -or [int]$answer -gt $options.Count -or $choices.Contains([int]$answer-1)) {
            Write-Host 'Select an unused disk number, complete the pair, undo or cancel.' -ForegroundColor Yellow
            continue
        } else {
            $choices.Add([int]$answer-1)
            if (!($choices.Count % 2)) {
                $pair=[pscustomobject]@{Left=$options[$choices[-2]]; Right=$options[$choices[-1]]}
                try { Assert-PmxZfsSelection $Pool @($pair) $Candidates }
                catch { $choices.RemoveAt($choices.Count-1); Write-Host $_.Exception.Message -ForegroundColor Yellow }
            }
        }
        $summary=for ($i=0; $i -lt $choices.Count; $i+=2) {
            $partner=if ($i+1 -lt $choices.Count) { $choices[$i+1]+1 } else { '?' }
            "$($choices[$i]+1) + $partner"
        }
        if ($choices.Count) { Write-Host "  Pairs  $($summary -join '  |  ')" }
        else { Write-Host '  No disks selected.' }
    }
    for ($i=0; $i -lt $choices.Count; $i+=2) {
        [pscustomobject]@{ Left=$options[$choices[$i]]; Right=$options[$choices[$i+1]] }
    }
}

function Show-PmxZfsIntent {
    param($Plan)
    Write-PmxZfsStatus $Plan.Before
    $total=$Plan.Before.Groups.Count + $Plan.Pairs.Count
    Write-Host "Retain $($Plan.Before.Groups.Count) mirrors. Add $($Plan.Pairs.Count) mirrors. Expected $total mirrors, $($total*2) disks." -ForegroundColor Cyan
    $number=0
    foreach ($pair in $Plan.Pairs) {
        $number++
        Write-PmxZfsDisk $pair.Left "  Mirror $number A"
        Write-PmxZfsDisk $pair.Right "  Mirror $number B"
    }
    Write-Host 'An add can overwrite partition tables and metadata on these whole disks.' -ForegroundColor Yellow
    Write-Host 'Losing both disks of one mirror can lose the pool. Check bays and controllers.' -ForegroundColor Yellow
    Write-Host 'Confirm all selected disks are disposable. Keep a separate backup.' -ForegroundColor Yellow
    if ($Plan.Before.BootPool) { Write-Host 'Boot pool. You must have successfully restored an independent backup.' -ForegroundColor Yellow }
}

function Invoke-PmxZfsPlanning {
    param($Snapshot)
    Assert-PmxZfsTopology $Snapshot
    if (!(Test-PmxZfsTerminal)) { throw 'Planning requires an interactive terminal. No plan saved.' }
    $candidates=@(Get-ProxmoxZfsCandidates $Snapshot)
    $pairs=@(Select-PmxZfsPairs $Snapshot $candidates)
    if (!$pairs.Count) { Write-Host 'Cancelled. No plan saved.'; return }
    Assert-PmxZfsSelection $Snapshot $pairs $candidates
    $plan=[pscustomobject][ordered]@{
        Version=1; Nonce=[guid]::NewGuid().ToString('N'); Created=0L; Expires=0L
        Before=$Snapshot; Pairs=$pairs
    }
    Show-PmxZfsIntent $plan
    $text=Invoke-ProxmoxZfsPreview -Tokens @(Get-PmxZfsAddArguments $plan -Preview)
    Assert-PmxZfsPreview $plan $text
    Write-Host 'Native preview matched the entire proposed layout.' -ForegroundColor Green
    Write-Host $text.TrimEnd()
    Write-Host 'Live additions are disabled pending disposable Proxmox lab validation.'
    if ((Read-Host 'Save this preview locally for review? [y/N]') -ne 'y') { Write-Host 'Cancelled. No plan saved.'; return }
    $plan.Created=[DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $plan.Expires=$plan.Created+900
    $id=Save-ProxmoxZfsPlan $plan
    Write-Host "Saved plan $id"
    Write-Host "Approval expires in 15 minutes. Verification remains available."
    Write-Host "pmx zfs verify $id"
}

function Get-PmxZfsConfirmation {
    param($Plan,$Id)
    $phrase="ADD $($Plan.Before.Name) $($Plan.Pairs.Count) MIRRORS $Id DISPOSABLE"
    if ($Plan.Before.BootPool) { $phrase+=' BACKUP RESTORED' }
    return $phrase
}

function Assert-PmxZfsPermission {
    param($Record)
    if ($Record.Attempted -isnot [bool] -or $Record.Attempted) { throw 'An attempt was recorded. Verification only.' }
    $now=[DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    if ($Record.Plan.Created -gt $now -or $Record.Plan.Expires -le $now -or $Record.Plan.Expires-$Record.Plan.Created -ne 900) {
        throw 'Plan expired or clock changed. Verification only.'
    }
    if (!(Get-ProxmoxZfsContext).Root) { throw 'Local root required.' }
}

function Invoke-PmxZfsReview {
    param([string]$Id,[switch]$Apply)
    $record=Read-ProxmoxZfsPlan $Id
    $plan=$record.Plan
    $name=$plan.Before.Name
    if (!(Test-PmxZfsPoolName $name)) { throw 'Invalid saved pool.' }
    Assert-PmxZfsTopology $plan.Before
    if ($Apply) { Show-PmxZfsIntent $plan }
    $live=Get-ProxmoxZfsSnapshot $name
    if (!$Apply) { Write-PmxZfsStatus $live }
    $state=Get-PmxZfsPlanState $plan $live
    if ($state -eq 'AlreadyApplied') {
        Write-Host 'AlreadyApplied. All original mirrors and selected pairs verified.' -ForegroundColor Green
        Write-Host "  Pool size $(Format-PmxZfsCapacity $live.Size)."
        return
    }
    if (!$Apply) {
        if ($record.Attempted) { Write-Host 'Unverified. Attempt recorded, original topology observed. Do not retry.' -ForegroundColor Yellow }
        else { Write-Host 'Starting topology intact. The planned mirrors are absent.' }
        return
    }
    Assert-PmxZfsPermission $record
    if (!(Test-ProxmoxZfsApplyEnabled)) { throw 'Live add disabled pending lab validation. No change submitted.' }
    Assert-PmxZfsSelection $live $plan.Pairs @(Get-ProxmoxZfsCandidates $live)
    if (!(Test-PmxZfsTerminal)) { throw 'Interactive typed confirmation is required.' }
    $phrase=Get-PmxZfsConfirmation $plan $Id
    Write-Host "Type exactly to approve  $phrase" -ForegroundColor Yellow
    $answer=Read-Host 'Confirm or press Enter to cancel'
    if (![string]::Equals($answer,$phrase,[StringComparison]::Ordinal)) { Write-Host 'Cancelled. No change submitted.'; return }

    $lock=Enter-ProxmoxZfsLocks $plan
    if (!$lock) { throw 'Failed to acquire all required locks.' }
    try {
        Sync-ProxmoxZfsDevices
        $fresh=Read-ProxmoxZfsPlan $Id
        if ((ConvertTo-Json $fresh.Plan -Depth 24 -Compress) -cne (ConvertTo-Json $plan -Depth 24 -Compress)) { throw 'Plan changed after confirmation.' }
        $live=Get-ProxmoxZfsSnapshot $name
        if ((Get-PmxZfsPlanState $plan $live) -eq 'AlreadyApplied') { Write-Host 'AlreadyApplied. No change submitted.'; return }
        Assert-PmxZfsPermission $fresh
        Assert-PmxZfsSelection $live $plan.Pairs @(Get-ProxmoxZfsCandidates $live)
        $preview=@(Get-PmxZfsAddArguments $plan -Preview)
        Assert-PmxZfsPreview $plan (Invoke-ProxmoxZfsPreview -Tokens $preview)
        # Check the approved physical devices again immediately before the attempt.
        $latest=Get-ProxmoxZfsSnapshot $name
        if ((Get-PmxZfsPlanState $plan $latest) -ne 'Starting') { throw 'Topology changed during preview.' }
        Assert-PmxZfsSelection $latest $plan.Pairs @(Get-ProxmoxZfsCandidates $latest)
        Assert-PmxZfsPermission $fresh
        if (!(Test-ProxmoxZfsApplyEnabled)) { throw 'Live additions disabled.' }
        $tokens=@($preview[0]) + @($preview[2..($preview.Count-1)])
        Write-ProxmoxZfsEvent -Id $Id -Outcome Attempted
        $acknowledged=$false
        try {
            $reply=Invoke-ProxmoxZfsAdd -Tokens $tokens
            $acknowledged=($reply.Success -is [bool] -and $reply.Success)
        } catch { $acknowledged=$false }
        $outcome='Unverified'
        try {
            Sync-ProxmoxZfsDevices
            $observed=Get-ProxmoxZfsSnapshot $name
            Write-PmxZfsStatus $observed
            if ((Get-PmxZfsPlanState $plan $observed) -eq 'AlreadyApplied') {
                $outcome=if ($acknowledged) { 'Verified' } else { 'Observed' }
            }
        } catch { Write-Host (ConvertTo-PmxDisplayText "Verification failed. $($_.Exception.Message)") -ForegroundColor Yellow }
        try { Write-ProxmoxZfsEvent -Id $Id -Outcome $outcome }
        catch { Write-Warning 'Outcome record unavailable. Attempt retained. Do not repeat.' }
        switch ($outcome) {
            Verified { Write-Host 'Verified. All original members and new mirror pairs are healthy.' -ForegroundColor Green }
            Observed { Write-Host 'Observed requested layout. The response was uncertain. Do not repeat.' -ForegroundColor Yellow }
            default { Write-Host "Unverified. Do not retry. Inspect with pmx zfs verify $Id" -ForegroundColor Yellow }
        }
    } finally { Exit-ProxmoxZfsLocks $lock }
}

function Invoke-PmxZfsCommand {
    param([object[]]$Arguments)
    if (!$Arguments.Count) { Show-PmxTopicHelp 'zfs'; return }
    $verb=$Arguments[0]
    $key=$Arguments[1]
    if ($Arguments.Count -ne 2 -or $verb -isnot [string] -or $verb -cnotin 'status','candidates','plan','apply','verify' -or
        $key -isnot [string] -or $(if ($verb -in 'apply','verify') { $key -cnotmatch '\A[a-f0-9]{64}\z' } else { !(Test-PmxZfsPoolName $key) })) {
        Write-Host 'Expected one pool name or saved plan ID. No flags or paths. Run pmx help zfs.' -ForegroundColor Red
        return
    }
    try {
        $context=Get-ProxmoxZfsContext
        if ($verb -in 'plan','apply','verify' -and $context.Root -ne $true) { throw 'This action requires local root on the Proxmox node.' }
        if ($verb -in 'apply','verify') { Invoke-PmxZfsReview -Id $key -Apply:($verb -eq 'apply'); return }
        if ($verb -in 'plan','candidates' -and $context.Root) { Sync-ProxmoxZfsDevices }
        $snapshot=Get-ProxmoxZfsSnapshot -Pool $key
        if (!$snapshot -or $snapshot.Name -cne $key) { throw 'Requested ZFS pool unavailable.' }
        switch ($verb) {
            'status' { Write-PmxZfsStatus $snapshot }
            'candidates' { Show-PmxZfsCandidates $snapshot @(Get-ProxmoxZfsCandidates $snapshot) }
            'plan' { Invoke-PmxZfsPlanning $snapshot }
        }
    } catch { Write-Host (ConvertTo-PmxDisplayText "Stopped. $($_.Exception.Message)") -ForegroundColor Yellow }
}
