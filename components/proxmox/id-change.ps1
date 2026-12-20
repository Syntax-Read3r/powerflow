# Domain: Proxmox | File: id-change.ps1
# Purpose: Review one local record at a time. Only an explicit confirmation commits a revision.
# Functions: Read-PmxIdAnswer, Read-PmxIdBinding, Read-PmxIdRange, Read-PmxIdGuest, Invoke-PmxIdChange
# Depends: id-model.ps1, id-live.ps1, config.ps1, proxmox-register adapter

function Read-PmxIdAnswer {
    param([string]$Question,[string]$Default,[string[]]$Choices,[switch]$Optional)
    $prompt=$Question
    if ($Choices) { $prompt+=" ($($Choices -join ' / '))" }
    if ($Default) { $prompt+=" [$Default]" }
    while ($true) {
        $reply=Read-Host $prompt
        if ($null -eq $reply -or $reply.Trim() -eq 'q') { throw 'Register: Cancelled. Unfinished changes were discarded.' }
        $answer=$reply.Trim()
        if (!$answer) { $answer=$Default }
        if ($Optional -and ($answer -eq '-' -or !$answer)) { return '' }
        if ($Choices) {
            if ($answer -match '^[1-9]$' -and [int]$answer -le $Choices.Count) { return $Choices[[int]$answer-1] }
            foreach ($choice in $Choices) {
                if ($answer -eq $choice -or ($Choices[0] -eq 'yes' -and $answer -eq $choice[0].ToString())) { return $choice }
            }
        } elseif ($answer) { return $answer }
        Write-Host 'Enter a value from the prompt or Q to cancel.' -ForegroundColor Yellow
    }
}

function Confirm-PmxIdAction {
    param([string]$Question)
    (Read-PmxIdAnswer $Question 'no' @('yes','no')) -eq 'yes'
}

function Set-PmxIdOptional {
    param($Item,$Key,$Question,$Default=$Item[$Key])
    $answer=Read-PmxIdAnswer $Question $Default -Optional
    if ($answer) { $Item[$Key]=$answer } else { $Item.Remove($Key) }
}

function Read-PmxIdNumber {
    param($Prompt,$Default)
    while ($true) {
        $number=Read-PmxIdAnswer $Prompt $Default
        if (Test-PmxVmId $number) { return [int]$number }
        Write-Host 'Enter a VMID from 100 through 999999999.'
    }
}

function Read-PmxIdBinding {
    param($Data)
    if (!(Confirm-PmxIdAction 'Associate this register with the configured PowerFlow target?')) { return }
    $target=Resolve-PmxManagementConnection
    if (!$target.Success) { throw 'Register: Configure a trusted target with pmx config first.' }
    $name=ConvertTo-PmxDisplayText $target.Connection.Label
    Write-Host "Target $name. Check cluster-id on a trusted console with pvesh get /cluster/status --output-format json."
    $id=Read-PmxIdAnswer 'Verified cluster-id (never enter credentials)'
    if ($id -cnotmatch '\A[A-Za-z0-9][A-Za-z0-9._-]{5,127}\z' -or $id -eq 'cluster') { throw 'Register: Invalid cluster-id.' }
    $hash=Get-PmxGuestHash $id
    if ($Data.targetBinding -and $Data.targetBinding.clusterHash -cne $hash) {
        throw 'Register: A different cluster needs its own register.'
    }
    if (!(Confirm-PmxIdAction "Trust $name for $($Data.displayName) with this verified identity?")) { throw 'Register: Cancelled.' }
    $Data.targetBinding=[ordered]@{targetHash=Get-PmxIdTargetHash $target.Connection;clusterHash=$hash}
}

function Read-PmxIdRange {
    param($Item,$Project,[switch]$Shortcut)
    if (!$Shortcut) {
        $Item.project=Read-PmxIdAnswer 'Which project or group owns this block?' $Project
        $Item.first=Read-PmxIdNumber 'First VMID' $Item.first
        $Item.last=Read-PmxIdNumber 'Last VMID' $Item.last
    }
    $use=if ($Item.use) { $Item.use } else { 'active' }
    $Item.use=Read-PmxIdAnswer 'Range use' $use @('active','reserved','temporary')
    Set-PmxIdOptional $Item parent 'Parent group (optional)'
    Set-PmxIdOptional $Item intendedPool 'Intended pool (optional)'
}

function Read-PmxIdGuest {
    param($Data,$Item,$Project,[switch]$Shortcut,[switch]$Hold,[switch]$Edit)
    if ($Shortcut) { Write-Host "VMID $($Item.vmid)  $($Item.name)" }
    $range=$Data.ranges | Where-Object { $_.first -le $Item.vmid -and $_.last -ge $Item.vmid }
    if ($range) { Write-Host "Matching range $($range.first)-$($range.last)  $($range.project)  $($range.use)" }
    else { Write-Host 'No matching range. You can still record this ID.' -ForegroundColor Yellow }
    if ($Edit -and $Item.hold -and (Confirm-PmxIdAction "Release the hold on $($Item.vmid)?")) {
        $Item.Remove('hold')
        if (!$Item.name) { return }
    }
    if ($Hold -or ($Edit -and !$Item.name)) {
        $reason=Read-PmxIdAnswer 'Why should this ID stay on hold?' $Item.hold.reason
        $date=$Item.hold.reviewDate
        $Item.hold=[ordered]@{reason=$reason}
        Set-PmxIdOptional $Item.hold reviewDate 'Review date YYYY-MM-DD (optional)' $date
        return
    }
    if (!$Shortcut) { $Item.name=Read-PmxIdAnswer 'Guest name' $Item.name }
    $kind=if ($Item.kind) { $Item.kind } else { 'vm' }
    $state=if ($Item.state) { $Item.state } else { 'planned' }
    $Item.kind=Read-PmxIdAnswer 'Guest kind' $kind @('vm','container','template')
    $Item.state=Read-PmxIdAnswer 'Recorded use' $state @('planned','assigned')
    Set-PmxIdOptional $Item purpose 'Purpose (optional)'
    $suggest=if ($Edit) { $Item.project } elseif ($range) { $range.project } else { $Project }
    Set-PmxIdOptional $Item project 'Project (optional)' $suggest
    Set-PmxIdOptional $Item expectedNode 'Expected node (optional)'
    Set-PmxIdOptional $Item intendedPool 'Intended pool (optional)'
    if ($Item.intendedPool -and $range.intendedPool -and $Item.intendedPool -cne $range.intendedPool) {
        Write-Host "Different pool. Range suggests $($range.intendedPool). Keeping $(ConvertTo-PmxDisplayText $Item.intendedPool)." -ForegroundColor Yellow
    }
    if ($Item.sourceId) {
        if (Confirm-PmxIdAction "Release the move from $($Item.sourceId)? Any separate record or hold stays protected.") { $Item.Remove('sourceId') }
    } else {
        $source=Read-PmxIdAnswer 'Migration source ID (optional)' -Optional
        if ($source) {
            if (!(Test-PmxVmId $source)) { throw 'Register: Invalid migration source.' }
            $Item.sourceId=[int]$source
            $Item.state='planned'
            Write-Host "Move $source -> $($Item.vmid). Destination recorded as planned. Both IDs stay protected."
        }
    }
    $temp=if ($Item.temporary -or (!$Edit -and $range.use -eq 'temporary')) { 'yes' } else { 'no' }
    if ((Read-PmxIdAnswer 'Temporary guest?' $temp @('yes','no')) -eq 'yes') {
        $Item.temporary=$true
        $Item.owner=Read-PmxIdAnswer 'Owner' $Item.owner
        $Item.reviewDate=Read-PmxIdAnswer 'Review date YYYY-MM-DD' $Item.reviewDate
    } elseif ($Item.temporary) {
        foreach ($field in 'temporary','owner','reviewDate') { $Item.Remove($field) }
    }
}

function Show-PmxIdPreview {
    param($Label,$Item)
    Write-Host $Label -ForegroundColor Cyan
    $lines=@(
        if ($Item.registerId) {
            "$($Item.displayName)  ·  revision $($Item.revision)  ·  $($Item.ranges.Count) ranges  ·  $($Item.entries.Count) records"
        }
        $records=if ($Item.registerId) { $Item.ranges+$Item.entries } else { $Item }
        foreach ($record in $records) {
            if ($record.first) {
                "$($record.first)–$($record.last)  $($record.project)  ·  $($record.use)"
                if ($record.parent) { "  Parent group  $($record.parent)" }
            } else {
                if ($record.name) { "$($record.vmid)  $($record.name)  ·  $($record.state) $($record.kind)" }
                else { "$($record.vmid)  On hold" }
                if ($record.project) { "  Project  $($record.project)" }
                if ($record.purpose) { "  Purpose  $($record.purpose)" }
                if ($record.expectedNode) { "  Expected node  $($record.expectedNode)" }
                if ($record.sourceId) { "  Migration source  $($record.sourceId)" }
                if ($record.temporary -or $record.owner -or $record.reviewDate) {
                    "  Temporary  $([bool]$record.temporary)  ·  owner $($record.owner)  ·  review $($record.reviewDate)"
                }
                if ($record.hold) {
                    "  Held  $($record.hold.reason)"
                    if ($record.hold.reviewDate) { "  Review  $($record.hold.reviewDate)" }
                }
            }
            if ($record.intendedPool) { "  Intended pool  $($record.intendedPool)" }
        }
    )
    $width=Get-PmxTextWidth
    foreach ($line in $lines) { foreach ($part in Format-PmxWrappedLine $line $width) { Write-Host $part } }
}

function Invoke-PmxIdBackup {
    param($Request,$Register)
    $path=Resolve-PmxBackupPath $Request.Value
    $before=$Register.Data
    Write-Host "$($before.displayName)  revision $($before.revision)  $($before.ranges.Count) ranges  $($before.entries.Count) records"
    Write-Host (ConvertTo-PmxDisplayText $path)
    if ($Request.Action -eq 'export') {
        if ([IO.File]::Exists($path)) { throw 'Register: File exists. Choose a new backup name.' }
        if (Confirm-PmxIdAction 'Write this private backup?') {
            Write-PmxPrivateFile $path $Register.Raw
            Write-Host 'Private backup saved.'
        } else { Write-Host 'Cancelled.' }
        return
    }
    $after=ConvertFrom-PmxRegister (Read-PmxPrivateFile $path)
    if ($after.registerId -cne $before.registerId -or $after.displayName -cne $before.displayName -or
        $after.targetBinding.clusterHash -cne $before.targetBinding.clusterHash -or
        $after.targetBinding.targetHash -cne $before.targetBinding.targetHash) {
        throw 'Register: Backup identity or target does not match the selected register.'
    }
    Show-PmxIdPreview 'Current local records' $before
    Show-PmxIdPreview 'Proposed replacement including holds and moves' $after
    if (!(Confirm-PmxIdAction "Replace all local records in $($before.displayName) with this backup?")) { Write-Host 'Cancelled.'; return }
    $saved=Save-PmxIdRegister $after $Register
    Write-Host "Restored $($saved.Data.displayName) at revision $($saved.Data.revision)."
}

function Invoke-PmxIdChange {
    param($Request)
    $available=@(Get-PmxIdRegisters)
    $label=$Request.Options.Register
    $register=if ($label) { $available | Where-Object { $_.Data.displayName -eq $label } }
        elseif ($available.Count -eq 1) { $available[0] }
    if (!$register -and ($Request.Action -ne 'add' -or (!$label -and $available.Count))) {
        Write-Host "Choose --register <name>. Available  $($available.Data.displayName -join ', '). Use pmx id add for a new register."
        return
    }
    Write-Host 'Local only. Q cancels. Enter accepts a default.'
    Write-Host 'Use - to clear an optional answer. Never enter credentials.'
    $project=''
    do {
        $adding=$Request.Action -eq 'add'
        $editing=$Request.Action -eq 'edit'
        $removing=$Request.Action -eq 'remove'
        $subject=$Request.Subject
        $shortcut=$adding -and $subject
        if ($adding -and !$subject) {
            $choice=Read-PmxIdAnswer 'What would you like to record?' '' @('ID range','Server or template','ID on hold')
            $subject=switch ($choice) { 'ID range' { 'range' } 'Server or template' { 'number' } 'ID on hold' { 'hold' } }
        }
        if (!$register) {
            if (!$label) { $label=Read-PmxIdAnswer 'Name this new local register' }
            if (!(Test-PmxIdLabel $label)) { throw 'Register: Invalid register name.' }
            $data=[ordered]@{schemaVersion=1;revision=1;registerId=[guid]::NewGuid().ToString();displayName=$label;targetBinding=$null;ranges=@();entries=@()}
            Write-Host "New register  $label"
        } else {
            $data=ConvertFrom-PmxRegister $register.Raw
            Write-Host "Register  $($data.displayName)  revision $($data.revision)"
        }
        if ($Request.Action -in 'export','import') { Invoke-PmxIdBackup $Request $register; return }
        if ($shortcut -and $subject -eq 'range') { Write-Host "$($Request.Value)  $($Request.Label)" }
        if ($adding -or $editing) {
            if (!$data.targetBinding -or $editing) { Read-PmxIdBinding $data }
        }
        if ($subject -eq 'range') {
            if ($adding) {
                $item=[ordered]@{}
                if ($shortcut) {
                    $item.first=$Request.Range.First
                    $item.last=$Request.Range.Last
                    $item.project=$Request.Label
                }
            } else {
                $item=$data.ranges | Where-Object { $_.first -eq $Request.Range.First -and $_.last -eq $Request.Range.Last }
                if (!$item) { throw 'Register: Specify an exact saved range.' }
                Show-PmxIdPreview 'Current range' $item
                $project=$item.project
                $data.ranges=@($data.ranges | Where-Object { $_ -ne $item })
            }
            if (!$removing) {
                Read-PmxIdRange $item $project -Shortcut:$shortcut
                $project=$item.project
                $data.ranges+=@($item)
            }
            $affected=@(foreach ($e in $data.entries) {
                foreach ($id in $e.vmid,$e.sourceId) {
                    if ($id -and (($id -ge $item.first -and $id -le $item.last) -or
                        (!$adding -and $id -ge $Request.Range.First -and $id -le $Request.Range.Last))) { $id }
                }
            })
            if ($affected.Count) {
                Write-Host 'Records and migration links stay intact.'
                Write-Host "Affected IDs  $(($affected | Sort-Object -Unique) -join ', ')"
            }
        } else {
            $id=if ($Request.Value) { [int]$Request.Value } else { Read-PmxIdNumber 'VMID' }
            $item=$data.entries | Where-Object { $_.vmid -eq $id }
            if ($item) {
                Show-PmxIdPreview 'Current record' $item
                if ($adding -and (($subject -eq 'hold' -and $item.hold) -or ($subject -ne 'hold' -and $item.name))) {
                    throw 'Register: Duplicate VMID. Use pmx id edit.'
                }
                $data.entries=@($data.entries | Where-Object { $_ -ne $item })
            } elseif (!$adding) { throw 'Register: No record at this number.' }
            else { $item=[ordered]@{vmid=$id} }
            if ($removing -and ($item.hold -or $item.sourceId)) { throw 'Register: Use pmx id edit to release the hold or move first.' }
            if (!$removing) {
                if ($shortcut) { $item.name=$Request.Label }
                Read-PmxIdGuest $data $item $project -Shortcut:$shortcut -Hold:($subject -eq 'hold') -Edit:$editing
                if ($item.project) { $project=$item.project }
                if ($item.hold -or $item.name) { $data.entries+=@($item) } else { $removing=$true }
            }
            foreach ($move in $data.entries | Where-Object { $_.sourceId -eq $id }) { Write-Host "Source $id stays protected by destination $($move.vmid)." }
        }
        Assert-PmxIdRegister $data
        if (!$removing) { Show-PmxIdPreview 'Proposed record' $item }
        $verb=if ($removing) { 'Remove this local record from' } else { 'Save to' }
        if (!(Confirm-PmxIdAction "$verb $($data.displayName)?")) { Write-Host 'Cancelled. No change saved.'; return }
        $register=Save-PmxIdRegister $data $register
        Write-Host "Saved $($data.displayName)  revision $($register.Data.revision)" -ForegroundColor Green
        if (!$adding -or !(Confirm-PmxIdAction 'Add another?')) { return }
        $Request.Subject=$Request.Value=$Request.Label=''
    } while ($true)
}
