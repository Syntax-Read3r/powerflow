# Domain: Proxmox | File: id-read.ps1
# Purpose: Sparse number, interval and project views. Keep observations separate from manual records.
# Functions: Get-PmxIdSummary, Get-PmxIdRows, Get-PmxIdView, Write-PmxIdView, Show-PmxIdView
# Depends: id-model.ps1, id-live.ps1, shared.ps1

function Test-PmxIdDescendant {
    param([string]$Name,[string]$Project)
    $Name -eq $Project -or $Name.StartsWith("$Project/",[StringComparison]::OrdinalIgnoreCase)
}

function Get-PmxIdSummary {
    param([int]$First,[int]$Last,$Rows)
    $summary=[ordered]@{first=$First;last=$Last;total=$Last-$First+1;assigned=0;planned=0;held=0;unrecorded=0;gaps=@()}
    $cursor=$First
    $summary.gaps=@(
        foreach ($row in $Rows) {
            if ($row.vmid -lt $First -or !$row.localUse) { continue }
            if ($row.vmid -gt $Last) { break }
            if ($cursor -lt $row.vmid) { [ordered]@{first=$cursor;last=$row.vmid-1} }
            $cursor=$row.vmid+1
            $summary[$row.localUse]++
        }
        if ($cursor -le $Last) { [ordered]@{first=$cursor;last=$Last} }
    )
    $summary.unrecorded=$summary.total-$summary.held-$summary.assigned-$summary.planned
    $summary
}

function Get-PmxIdRows {
    param($Data,$View,$Live,$Request,$Ranges)
    $saved=@{}
    $moves=@{}
    $observed=@{}
    $ids=[Collections.Generic.SortedSet[int]]::new()
    $include=[Collections.Generic.HashSet[int]]::new()
    $pools=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $project=$View.project
    $linkedProjects=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($block in $Ranges) {
        if ($block.intendedPool) { [void]$pools.Add($block.intendedPool) }
        [void]$linkedProjects.Add($block.project)
    }
    foreach ($e in $Data.entries) {
        $saved[[int]$e.vmid]=$e
        [void]$ids.Add($e.vmid)
        if ($e.sourceId) {
            $moves[[int]$e.sourceId]=[int]$e.vmid
            [void]$ids.Add($e.sourceId)
        }
        if ($project -and ($linkedProjects.Contains($e.project) -or (Test-PmxIdDescendant $e.project $project))) {
            [void]$include.Add($e.vmid)
            if ($e.intendedPool) { [void]$pools.Add($e.intendedPool) }
        }
    }
    foreach ($guest in $Live.Model.Guests) {
        $observed[[int]$guest.vmid]=$guest
        [void]$ids.Add($guest.vmid)
        if ($project -and $pools.Contains($guest.poolId)) { [void]$include.Add($guest.vmid) }
    }
    if ($Request.Subject -eq 'number') { [void]$ids.Add([int]$Request.Value) }
    $index=0
    $inside=@{}
    foreach ($number in $ids) {
        while ($index -lt $Ranges.Count -and $Ranges[$index].last -lt $number) { $index++ }
        $inBlock=$index -lt $Ranges.Count -and $Ranges[$index].first -le $number
        if ($inBlock) { $inside[$number]=$Ranges[$index].project }
        $selected=switch ($Request.Subject) {
            'number' { $number -eq [int]$Request.Value }
            'range' { $number -ge $Request.Range.First -and $number -le $Request.Range.Last }
            'project' { $inBlock }
            default { $true }
        }
        if ($selected) { [void]$include.Add($number) }
    }
    # Include linked exceptions in both directions, even after a range has been removed.
    $queue=[Collections.Generic.Queue[int]]::new($include)
    while ($queue.Count) {
        $number=$queue.Dequeue()
        foreach ($linked in $saved[$number].sourceId,$moves[$number]) {
            if ($linked -and $include.Add($linked)) { $queue.Enqueue($linked) }
        }
    }
    foreach ($number in $ids) {
        if (!$include.Contains($number)) { continue }
        $record=$saved[$number]
        $vm=$observed[$number]
        $use=if ($record.hold -or $moves[$number]) { 'held' } else { $record.state }
        $status=if (!$View.live) { 'Not checked' } elseif (!$vm) {
            if ($View.coverage -eq 'complete') { 'Not seen' } else { 'Unknown' }
        } elseif (!$record.name) { 'Found in Proxmox only' } else { 'Observed' }
        $kind=if ($vm.template) { 'template' } elseif ($vm.type -eq 'qemu') { 'vm' } elseif ($vm.type -eq 'lxc') { 'container' }
        $differences=@(
            if ($record.name -and $vm) {
                if ($record.name -cne $vm.name) { 'name' }
                if ($record.kind -ne $kind) { 'kind' }
                if ($record.expectedNode -and $record.expectedNode -cne $vm.node) { 'node' }
                if ($record.intendedPool -and $vm.membership -ne 'unknown' -and $record.intendedPool -cne $vm.poolId) { 'pool' }
            }
        )
        [pscustomobject]@{vmid=$number;rangeProject=$inside[$number];localUse=$use;saved=$record
            moveTo=$moves[$number];liveCheck=$status;observed=$vm;differences=$differences}
    }
}

function Get-PmxIdView {
    param($Request,$View,[bool]$Interactive)
    $all=@(Get-PmxIdRegisters | Sort-Object { $_.Data.displayName })
    $name=$Request.Options.Register
    $register=if ($name) { $all | Where-Object { $_.Data.displayName -eq $name } } elseif ($all.Count -eq 1) { $all[0] }
    if (!$register) {
        $View.choices=@($all.Data.displayName | Where-Object { $_ -and (!$name -or $_.IndexOf($name,[StringComparison]::OrdinalIgnoreCase) -ge 0) })
        if (!$all.Count) { $View.result='empty'; $View.message='No local records. Start with pmx id add.' }
        elseif (!$name) { $View.result='ambiguous'; $View.message='Choose a register with --register <name>.' }
        else { $View.result='unknown'; $View.message='Unknown register. Only pmx id add can create one.' }
        return
    }
    $data=$register.Data
    $View.register=$data.displayName
    $View.revision=$data.revision
    $ranges=@($data.ranges | Sort-Object { $_.first })
    if ($Request.Subject -eq 'project') {
        $paths=@(Get-PmxIdProjects $data)
        $full=@($paths | Where-Object { $_ -eq $Request.Value -or (!$Request.Value.Contains('/') -and $_.Split('/')[-1] -eq $Request.Value) })
        if ($full.Count -ne 1) {
            $View.result=if ($full.Count) { 'ambiguous' } else { 'unknown' }
            $View.choices=$full
            $View.message='Choose a unique saved project or full path.'
            return
        }
        $View.project=$full[0]
        $ranges=@($ranges | Where-Object { (Test-PmxIdDescendant $_.project $View.project) -or (Test-PmxIdDescendant $_.parent $View.project) })
    } elseif ($Request.Subject -in 'number','range') {
        $lo=$hi=0
        if ($Request.Subject -eq 'number') { $lo=$hi=[int]$Request.Value }
        else { $lo=$Request.Range.First; $hi=$Request.Range.Last }
        $ranges=@($ranges | Where-Object { $_.first -le $hi -and $_.last -ge $lo })
    }
    $next=$Request.Action -eq 'next'
    if ($next) {
        $ranges=@($ranges | Where-Object { $_.use -eq 'active' })
        if (!$ranges.Count) { $View.result='inactive'; $View.message='No active range for this project.'; return }
        if ($ranges.Count -gt 1) {
            $View.choices=@($ranges | ForEach-Object { "$($_.first)-$($_.last)  $($_.project)" })
            if (!$Interactive) { $View.result='ambiguous'; $View.message='Select one active range interactively.'; return }
            Write-Host "Register  $($data.displayName)"
            for ($i=0;$i -lt $ranges.Count;$i++) { Write-Host "$($i+1)  $($View.choices[$i])" }
            $pick=Read-PmxIdAnswer 'Select an active range by number or Q to cancel'
            if ($pick -notmatch '^[1-9][0-9]{0,6}$' -or [int]$pick -gt $ranges.Count) { throw 'Register: Invalid selection.' }
            $ranges=@($ranges[[int]$pick-1])
            $View.choices=@()
        }
    }
    $live=$null
    if ($View.live) {
        $View.coverage='unavailable'
        try { $live=Get-PmxIdLive $data $View }
        catch { $View.result='unavailable'; $View.message=Get-PmxIdFailure $_ }
    }
    $rows=@(Get-PmxIdRows $data $View $live $Request $ranges)
    $View.ranges=@(foreach ($block in $ranges) {
        [ordered]@{range=$block;counts=Get-PmxIdSummary $block.first $block.last $rows}
    })
    if ($Request.Subject -in 'number','range') { $View.interval=Get-PmxIdSummary $lo $hi $rows }
    if ($next) {
        if ($live) { Find-PmxIdCandidate $register $ranges[0] $live $View }
    } else {
        $View.rows=$rows
        if (!$rows.Count -and !$ranges.Count -and !$View.message) { $View.message='No local records. Start with pmx id add.' }
    }
}

function Format-PmxIdSummary {
    param($Summary)
    $s=$Summary
    "$($s.total) ID$(if ($s.total -ne 1) { 's' })  ·  $($s.assigned) assigned  ·  $($s.planned) planned  ·  $($s.held) held"
    if ($s.gaps.Count) {
        $gaps=foreach ($gap in $s.gaps) {
            if ($gap.first -eq $gap.last) { "$($gap.first)" } else { "$($gap.first)–$($gap.last)" }
        }
        "Unrecorded ($($s.unrecorded))  $($gaps -join ', '). These IDs may already be in use."
    }
}

function Write-PmxIdView {
    param($View)
    $width=Get-PmxTextWidth
    $lines=@(
        if ($View.register) {
            "$($View.register)  ·  Local records  ·  revision $($View.revision)"
            if ($View.live) {
                @('Live check',$View.target,$View.checkedAt,$View.coverage,($View.warnings -join ', ') | Where-Object { $_ }) -join '  '
            }
        }
        foreach ($block in $View.ranges) {
            $b=$block.range
            "$($b.project)  ·  $($b.first)–$($b.last)  ·  $($b.use)$(if ($b.parent) { '  group '+$b.parent })$(if ($b.intendedPool) { '  intended pool '+$b.intendedPool })"
            if (!$View.interval) { Format-PmxIdSummary $block.counts }
        }
        if ($View.interval) {
            if (!$View.ranges.Count) { 'No matching range.' }
            Format-PmxIdSummary $View.interval
        }
        if ($View.rows.Count) { 'VMID  Saved name and use  ·  Live check' }
        foreach ($row in $View.rows) {
            $e=$row.saved
            $vm=$row.observed
            $parts=@(
                if ($e.name) { "$($e.name)  $($e.state) $($e.kind)" }
                elseif (!$row.localUse) { 'Unrecorded' }
                if ($e.hold) { "Held  $($e.hold.reason) $($e.hold.reviewDate)" }
                if ($e.sourceId) { "Move from $($e.sourceId)" }
                if ($row.moveTo) { "Held for move to $($row.moveTo)" }
                if ($e.project) { $e.project }
                if (!$row.rangeProject) { 'Outside selected ranges' }
                if ($e.expectedNode) { "node $($e.expectedNode)" }
                if ($e.intendedPool) { "pool $($e.intendedPool)" }
                if ($e.purpose) { $e.purpose }
                if ($e.temporary) { "Temporary  $($e.owner)  review $($e.reviewDate)" }
                $row.liveCheck
                if ($vm) {
                    $pool=if ($vm.poolId) { $vm.poolId } else { $vm.membership }
                    "$($vm.name)  $($vm.type)$(if ($vm.template) { ' template' })  $($vm.status)  node $($vm.node)  pool $pool"
                }
                if ($row.differences.Count) { "Different $($row.differences -join ', ')" }
            )
            "$($row.vmid)  $($parts -join '  ·  ')"
        }
        $View.choices
        if ($View.message) { "$(if ($View.candidate) { [string]$View.candidate+'  ' })$($View.message)" }
    )
    foreach ($line in $lines) { foreach ($part in Format-PmxWrappedLine $line $width) { Write-Host $part } }
}

function Show-PmxIdView {
    param($Request)
    $view=[ordered]@{schemaVersion=1;register=$null;revision=$null;result='ok';message='';choices=@();project=$null
        live=[bool]($Request.Options.Live -or $Request.Action -eq 'next');target=$null;checkedAt=$null;coverage='not-checked'
        warnings=@();ranges=@();interval=$null;rows=@();candidate=$null}
    $json=$Request.Options.Json
    try {
        $json=(Get-PmxOutputMode -Options $Request.Options).Mode -eq 'json'
        $interactive=!$json -and !$Request.Piped -and $Request.Action -eq 'next' -and (Test-PmxRegisterTerminal)
        Get-PmxIdView $Request $view $interactive
    } catch {
        $view.result='error'
        $view.message=Get-PmxIdFailure $_
    }
    if ($json) { Write-PmxJson $view } else { Write-PmxIdView $view }
}
