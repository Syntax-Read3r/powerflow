# ==============================================================================
# PowerFlow — Storage (storage)
# ==============================================================================
# Domain   : System
# File     : components/system/storage.ps1
# Purpose  : One noun for "where did my space go", across every volume.
# Depends  : platform adapters (apps.ps1), help/registry.ps1, system/apps.ps1
# ==============================================================================
#
# WHY THIS EXISTS
#
# `installed-apps` and `disk-big` both answer "where did my space go", under two unrelated
# names — and NEITHER could answer the question that comes first: *which drive* is full.
# Get-DiskHotspot only ever returned system-drive locations ($env:LOCALAPPDATA,
# $env:ProgramFiles, $HOME\...), so on a machine with data drives everything but C: was
# invisible. Measured on the author's own box: four volumes, three of them unreachable,
# including a 1.8 TB external.
#
# THE SHAPE IS `dkr`'s, DELIBERATELY
#
#   storage              bare command does the most useful thing — every volume, fullest first
#   storage D:           REFINEMENT IS A WORD (or a target), never a flag
#   storage /mnt/data    the same word works on Linux, which is the point
#   storage apps         verbs are words
#   storage big
#   --show-native        flags are for MODIFIERS only
#
# WHY THE VOLUME IS POSITIONAL AND NOT `-D`
#
# A flag per drive letter is an unbounded set (-C -D -E -F …), which is exactly the
# "memorise flags" trap. It also cannot survive the port: Linux has no drive letters, so
# `-D` would have to mean something different there. And PowerShell resolves unambiguous
# parameter PREFIXES, so a `-D` switch silently competes with -Detailed and -Depth — the
# same class of collision as pwsh-h's [switch]$a / $advanced / $all.
#
# Nothing is renamed. `installed-apps`, `i-a`, `disk-big` and `d-b` keep working; the verbs
# below delegate to them, so no muscle memory breaks.
# ==============================================================================

function Format-StorageSize {
    param($Bytes)
    Format-PFCapacity $Bytes -Fixed -WholeSmall
}

# A bar answers "is this a problem" faster than a percentage does.
function Format-StorageBar {
    param([double]$UsedFraction, [int]$Width = 18)
    $filled = [Math]::Max(0, [Math]::Min($Width, [int][Math]::Round($UsedFraction * $Width)))
    return ('#' * $filled) + ('.' * ($Width - $filled))
}

# Colour by headroom, not by percentage alone: 10% of a 4 TB disk is still 400 GB, whereas
# 10% of a 128 GB SSD is trouble. Both a ratio AND an absolute floor have to be crossed.
function Get-StorageColour {
    param([double]$UsedFraction, [double]$FreeBytes)
    if ($UsedFraction -ge 0.90 -and $FreeBytes -lt 25GB) { return 'Red' }
    if ($UsedFraction -ge 0.85 -and $FreeBytes -lt 50GB) { return 'Yellow' }
    return 'Green'
}

# Sort only measured utilisation. A missing counter must never make a disk look full.
function Get-StorageUsage {
    param($Volume)
    $total=ConvertTo-PFByteCount $Volume.SizeBytes
    $free=ConvertTo-PFByteCount $Volume.FreeBytes
    $used=if ($total -gt 0 -and $null -ne $free -and $free -le $total) { $total-$free }
    $fraction=if ($null -ne $used) { $used/$total }
    [pscustomobject]@{
        Volume=$Volume
        Used=$used
        Fraction=$fraction
        Color=if ($null -ne $fraction) { Get-StorageColour $fraction $free } else { 'Yellow' }
        Percent=Format-PFUsedPercent $used $total
        Capacity="$(Format-StorageSize $free) free of $(Format-StorageSize $total)"
    }
}

function Show-StorageNative {
    param([string]$Command)
    Write-PFNativePreview $Command
}

<#
.SYNOPSIS
    Every volume, fullest first — the answer to "which drive is full".
#>
function Show-StorageOverview {
    param([switch]$ShowNative)

    $volumes = @(Get-StorageVolume)
    if (-not $volumes.Count) {
        Write-Host 'No storage volumes could be enumerated.' -ForegroundColor Yellow
        return
    }

    # The adapter owns the native string — a component that branches on the OS to build one
    # has already broken the boundary, however harmless the string looks.
    if ($ShowNative) { Show-StorageNative (Get-StorageNativeCommand -Operation 'list') }

    Write-Host ''
    $view=Get-PFView
    Write-PFLine 'STORAGE' Cyan $view
    Write-Host ''

    # Fullest first: the volume you need to act on should not be the one you have to hunt for.
    $ordered=$volumes | ForEach-Object { Get-StorageUsage $_ } | Sort-Object Fraction -Descending
    foreach ($usage in $ordered) {
        $volume=$usage.Volume
        $colour=$usage.Color
        $label    = if ($volume.Label) { $volume.Label } else { $volume.FileSystem }
        $marker   = if ($volume.IsSystem) { '*' } else { ' ' }

        $name=ConvertTo-PFVisibleText $volume.Name
        $label=ConvertTo-PFVisibleText $label
        $capacity=$usage.Capacity
        $percent=$usage.Percent
        $bar=if ($null -ne $usage.Fraction) { Format-StorageBar $usage.Fraction }
        $line='{0}{1,-12} {2,-16} {3} {4,7} used  {5}' -f $marker,$name,$label,$bar,$percent,$capacity
        if ((Get-PFCells $line) -le $view.Width) { Write-PFLine $line $colour $view }
        else {
            Write-PFLine "$marker$name  $label" Cyan $view '' '  '
            Write-PFLine "$percent used  $capacity" $colour $view '  ' '  '
        }
    }

    Write-Host ''

    Write-Host '  * system volume' -ForegroundColor DarkGray
    Write-PFLine '  storage <volume> [relative-folder]   inspect a volume or folder   storage apps   installed apps by size' DarkGray $view '' '  '
    Write-PFLine '  storage big      large folders and files      storage docker container space' DarkGray $view '' '  '
    Write-Host ''
}

<#
.SYNOPSIS
    What is taking the space on ONE volume — its top-level directories, biggest first.
.DESCRIPTION
    Deliberately NOT the curated hot-spot list. That list exists because the system drive has
    a known layout worth knowing about - the local app-data tree, the docker root. A data
    drive has no conventional layout at all, so the honest answer is to size its top-level children and
    let the sizes speak.

    Only the immediate children are measured. Going deeper re-reports the same bytes at every
    level, which reads as a much bigger problem than it is.
#>
Register-PFEducation -Topic 'storage-overview' `
    -Analogy 'Each row is one place files can live — a drive on Windows, a mounted filesystem on Linux — with a bar showing how full it is.' `
    -Lines @(
        @{ Term = 'the bar';  Means = 'How much of that volume is already used. It turns amber, then red, as it fills.' }
        @{ Term = 'free';     Means = 'What is left. This is the number that runs out and stops things working.' }
        @{ Term = 'order';    Means = 'Fullest first, because the one about to cause a problem should be the one you see.' }
        @{ Term = 'missing?'; Means = 'Pseudo-filesystems (snap loops, per-session tmpfs) are hidden — they are not real storage.' }
    ) `
    -Footer 'storage <path> drills into a volume or folder · storage report adds memory and layout.'

function Show-StorageVolumeDetail {
    param([Parameter(Mandatory)]$Volume, [switch]$ShowNative,[string]$Selector=$Volume.Name,$Target,$Boundary)
    if ($Target) {
        Write-PFLine $Target.Path Cyan
        Show-StorageChildren -Root $Target.Path -Relative $Target.Relative -Selector $Selector -Boundary $Boundary -ShowNative:$ShowNative
        return
    }
    Write-Host ''
    $used=(Get-StorageUsage $Volume).Used
    $view=Get-PFView
    Write-PFLine "$($Volume.Name)  $(Format-StorageSize $used) used of $(Format-StorageSize $Volume.SizeBytes)  ($(Format-StorageSize $Volume.FreeBytes) free)" Cyan $view
    if ($Volume.Label) { Write-PFLine $Volume.Label DarkGray $view '  ' '  ' }
    Write-Host ''

    Show-StorageChildren -Root $Volume.Root -Selector $Selector -Boundary $Boundary -UsedBytes $used -ShowNative:$ShowNative
}

function Format-PFStorageOperand {
    param([string]$Value)
    if ($Value -match '\A[./a-zA-Z0-9_][-./a-zA-Z0-9_:]*\z') { return $Value }
    "'"+[Management.Automation.Language.CodeGeneration]::EscapeSingleQuotedStringContent($Value)+"'"
}

function Show-StorageChildren {
    param([Parameter(Mandatory)][string]$Root, [double]$UsedBytes, [switch]$ShowNative,
        [string]$Selector,[string]$Relative,$Boundary)

    if (!$Boundary) { $Boundary=Get-StorageBoundary }
    $skipped=0

    if ($ShowNative) {
        # A pasted command must preserve its exact path, even at 40 cells.
        if ($Root -match '[\p{C}\p{Zl}\p{Zp}]') {
            Write-PFLine 'Native preview hidden because the path contains control characters.' Warning
        } else {
            $native=Get-StorageNativeCommand -Operation 'measure' -Root $Root
            Write-PFRun "  $native" DarkGray (Get-PFView)
        }
    }

    $current=Get-Item -LiteralPath $Root -Force -ErrorAction SilentlyContinue
    if ($current -and ($current.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        Write-PFLine 'Folder redirected. Nothing measured.' Warning
        return
    }
    Write-Host '  sizing top-level folders...' -ForegroundColor DarkGray

    $rows = [Collections.Generic.List[object]]::new()
    try { $children = @(Get-ChildItem -LiteralPath $Root -Force -ErrorAction Stop) }
    catch {
        Write-PFLine "Could not list '$Root'. Check that the folder is accessible." Warning
        return
    }
    $index = 0
    try {
        foreach ($child in $children) {
            $index++
            Write-Progress -Activity (ConvertTo-PFVisibleText "Sizing $Root") -Status (ConvertTo-PFVisibleText $child.Name) `
                -PercentComplete (($index / [Math]::Max(1, $children.Count)) * 100)
            if (($child.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $Boundary.Mounts.Contains($child.FullName)) {
                $skipped++; continue
            }
            $partial=$false
            if ($child.PSIsContainer) {
                $measured=Measure-FolderSize -Path $child.FullName -Detailed -Boundary $Boundary
                $bytes=$measured.Bytes
                $partial=!$measured.Complete
                $skipped+=$measured.Skipped
            } else { $bytes=$child.Length }
            $rows.Add([pscustomobject]@{ Name=$child.Name; Bytes=$bytes; IsFolder=$child.PSIsContainer; Partial=$partial; Path=$child.FullName })
        }
    } finally {
        Write-Progress -Activity (ConvertTo-PFVisibleText "Sizing $Root") -Completed
    }

    if (-not $PSBoundParameters.ContainsKey('UsedBytes')) {
        $UsedBytes = ($rows | Measure-Object Bytes -Sum).Sum
        Write-Host "  Measured total: $(Format-StorageSize $UsedBytes)" -ForegroundColor Cyan
    }

    if ($skipped) { Write-PFWarning "Partial measurement. $skipped inaccessible or redirected entries skipped. Totals are lower bounds." }
    elseif (!$rows.Count) { Write-Host '  Empty folder.' -ForegroundColor DarkGray }

    Write-Host ''
    $view=Get-PFView
    $ordered=@($rows | Sort-Object @{Expression='Bytes';Descending=$true},Name)
    foreach ($row in ($ordered | Select-Object -First 20)) {
        $share = if ($UsedBytes -gt 0) { $row.Bytes / $UsedBytes } else { 0 }
        $kind  = if ($row.IsFolder) { 'dir ' } else { 'file' }
        $size=Format-StorageSize $row.Bytes
        $name=ConvertTo-PFVisibleText $row.Name
        if ($row.Partial) { $name+=' (partial)' }
        $line='  {0,10}  {1}  {2} {3}' -f $size,(Format-StorageBar -UsedFraction $share -Width 12),$kind,$name
        if ($UsedBytes -le 0 -or (Get-PFCells $line) -gt $view.Width) { $line="  $size  $kind $name" }
        Write-PFLine $line '' $view '' '    '
    }
    Write-Host ''

    if ($rows.Count -gt 20) { Write-PFLine "$($rows.Count-20) omitted. Totals include every measured item." Secondary $view }
    $next=$ordered | Where-Object { $_.IsFolder -and !$_.Partial -and $_.Name -notmatch '[\p{C}\p{Zl}\p{Zp}]' } | Select-Object -First 1
    if ("$Selector$Root$Relative" -match '[\p{C}\p{Zl}\p{Zp}]') { return }
    $base='storage'
    if ($Selector) { $base+=' '+(Format-PFStorageOperand $Selector) }
    if ($next) {
        $path=if (!$Selector) { $next.Path } elseif ($Relative) { "$Relative/$($next.Name)" } else { $next.Name }
        if ($path -match '^-') { $path="./$path" }
        # Let the terminal soft-wrap the command. Hard line breaks or extra
        # indentation inside a quoted folder change the pasted argument.
        Write-PFRun "  Next  $base $(Format-PFStorageOperand $path)" Example $view
    }
    if ($Relative -or !$Selector) {
        $parent=if ($Relative) { $Relative -replace '(^|/)[^/]+$','' } else { Split-Path -LiteralPath $Root }
        if ($parent -like '-*') { $parent="./$parent" }
        if ($parent) { $base+=' '+(Format-PFStorageOperand $parent) }
        if ($Selector -or $parent) { Write-PFRun "  Up    $base" Example $view }
    }
    Write-Host ''
}

<#
.SYNOPSIS
    Reclaimable container space, from the daemon's own accounting.
.DESCRIPTION
    A filesystem walk of /var/lib/docker CANNOT answer this. overlay2 layers are shared
    between images, so summing directory sizes double-counts and reports a number that does
    not correspond to anything you can actually free. Only the daemon knows what is
    reclaimable, so this defers to it rather than guessing.
#>
function Show-StorageDocker {
    param([switch]$ShowNative)

    if (-not (Get-Command Get-ContainerEngineInfo -ErrorAction SilentlyContinue)) {
        Write-Host 'Docker support is not loaded.' -ForegroundColor Yellow
        return
    }
    $engine = Get-ContainerEngineInfo -Engine 'docker'
    if ($engine.State -ne 'ready') {
        Write-Host "Docker is not available ($($engine.State)): $($engine.Error)." -ForegroundColor Yellow
        Write-Host '  dkr   for the full diagnosis' -ForegroundColor DarkGray
        return
    }

    if ($ShowNative) { Show-StorageNative 'docker system df' }
    Write-Host ''
    Write-Host 'CONTAINER STORAGE' -ForegroundColor Cyan
    Write-Host '  Reported by the daemon - a directory walk of the docker root would' -ForegroundColor DarkGray
    Write-Host '  double-count shared overlay2 layers.' -ForegroundColor DarkGray
    Write-Host ''
    foreach ($line in @(Invoke-PFContainerEngine -Engine $engine -EngineArgs @('system', 'df'))) {
        Write-Host "  $line"
    }
    Write-Host ''
}

function Show-StorageHelp {
    $view=Get-PFView
    Write-PFHeading 'PowerFlow / Storage' $view
    Write-PFPair 'storage' 'List every volume, fullest first.' 20 $view
    Write-PFPair 'storage <volume> [relative-folder]' 'Show the largest immediate children. Quote folders with spaces.' 20 $view
    Write-PFPair 'storage d SteamLibrary/steamapps/common' 'Inspect a nested folder from anywhere.' 20 $view Example
    Write-PFPair 'storage /mnt/data Projects/Builds' 'Inspect a folder under a Linux mount.' 20 $view Example
    Write-PFPair 'storage apps browse' 'Choose an installed application size band.' 20 $view
    Write-PFPair 'storage <folder>' 'Size the immediate files and folders inside a path.' 20 $view
    Write-PFPair 'storage report' 'See volumes, memory, swap and layout.' 20 $view
    Write-PFPair 'storage root' 'Inspect system volume and growth locations.' 20 $view
    Write-PFPair 'storage apps [band]' 'Compare installed apps by size band.' 20 $view
    Write-PFPair 'storage big [band]' 'Look for large folders and files.' 20 $view
    Write-PFPair 'storage docker' 'Review reclaimable container space.' 20 $view
    Write-PFPair '--show-native' 'Show the underlying command where available.' 20 $view Example
}

<#
.SYNOPSIS
    Where did my space go - across every volume.
#>
# ══════════════════════════════════════════════════════════════════════════════
#  storage report — PF-FEAT-006
# ══════════════════════════════════════════════════════════════════════════════
# Replaces the sequence an admin runs on a new box to answer ONE question — how is this
# machine laid out, and is anything under pressure:
#
#     lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINTS
#     sudo fdisk -l /dev/sda
#     swapon --show
#     free -h
#     cat /etc/fstab
#
# Five commands, four of them read-only and one asking for a password. This is one command,
# read-only throughout, and it needs no sudo: everything comes from /proc and lsblk's JSON
# on Linux, and from CIM on Windows.
#
# Deliberately NOT a wrapper that shells out to all five. Each section is built from the
# adapter contract, so the same view renders on both platforms and neither `free` nor
# procps needs to be installed.
function Show-StorageReport {
    param([switch]$ShowNative)

    $volumes = @(Get-StorageVolume)
    $memory  = Get-StorageMemory
    $layout  = Get-StorageLayout

    Write-Host ''
    $view=Get-PFView
    Write-PFLine '  STORAGE AND MEMORY' Cyan $view
    if ($volumes.Count) {
        Write-Host ''
        Write-PFLine '  MOUNTED' Cyan $view
        $ordered=$volumes | ForEach-Object { Get-StorageUsage $_ } | Sort-Object Fraction -Descending
        foreach ($usage in $ordered) {
            Write-PFField $usage.Volume.Name "$($usage.Percent) used  $($usage.Capacity)" $usage.Color $view
        }
    } else { Write-PFLine '  Mounted volumes unavailable.' Yellow $view }

    Write-Host ''
    Write-PFLine '  MEMORY' Cyan $view
    if ($memory.Supported) {
        $ratio=Format-PFUsedPercent $memory.UsedBytes $memory.TotalBytes
        $ink=if ($ratio -ne 'Unknown') {
            $fraction=$memory.UsedBytes/$memory.TotalBytes
            if ($fraction -ge 0.90) { 'Red' } elseif ($fraction -ge 0.75) { 'Yellow' } else { 'Green' }
        }
        Write-PFField 'RAM' "$ratio used  $(Format-StorageSize $memory.AvailableBytes) available of $(Format-StorageSize $memory.TotalBytes)" $ink $view
        if ($memory.CacheBytes -gt 0) {
            Write-PFField 'Cache' "$(Format-StorageSize $memory.CacheBytes)  (reported separately)" '' $view
        }
        if ($memory.SwapTotalBytes -gt 0) {
            $ratio=Format-PFUsedPercent $memory.SwapUsedBytes $memory.SwapTotalBytes
            $ink=if ($ratio -ne 'Unknown') {
                $fraction=$memory.SwapUsedBytes/$memory.SwapTotalBytes
                if ($fraction -ge 0.50) { 'Red' } elseif ($fraction -ge 0.20) { 'Yellow' } else { 'Green' }
            }
            Write-PFField $memory.SwapLabel "$(Format-StorageSize $memory.SwapUsedBytes) used of $(Format-StorageSize $memory.SwapTotalBytes)  ($ratio)" $ink $view
            foreach ($area in $memory.SwapAreas) { Write-PFLine "$($area.Name)  $($area.Type)" DarkGray $view '    ' '    ' }
        } else {
            $state=if ($null -eq $memory.SwapTotalBytes) { 'Unknown' } else { 'none configured' }
            Write-PFField $memory.SwapLabel $state '' $view
        }
    } else { Write-PFLine '  Memory readings unavailable.' Yellow $view }

    # ── 3. the physical layout ────────────────────────────────────────────────
    if ($layout.Supported -and @($layout.Devices).Count) {
        Write-Host ''
        Write-Host '  LAYOUT' -ForegroundColor White
        foreach ($device in $layout.Devices) {
            Write-PFLine ("    {0}  {1}" -f $device.Name, (Format-StorageSize $device.SizeBytes)) Cyan $view
            foreach ($part in @($device.Partitions)) {
                $where = if ($part.MountPoint) { $part.MountPoint } else { 'not mounted' }
                $fs    = if ($part.FsType) { $part.FsType } else { '—' }
                Write-PFLine ("{0,-10} {1,8}  {2,-8}  {3}" -f $part.Name, (Format-StorageSize $part.SizeBytes), $fs, $where) DarkGray $view '      ' '      '
            }
        }
    }
    elseif (-not $layout.Supported -and $layout.Reason) {
        Write-Host ''
        Write-PFLine "  LAYOUT unavailable  $($layout.Reason)" DarkGray $view
    }

    if ($ShowNative) {
        Write-Host ''
        Show-StorageNative (Get-StorageNativeCommand -Operation 'report')
    }

    Write-Host ''
    Write-PFLine '  storage <path> drills into a volume or folder · storage big filters by size' DarkGray $view '' '  '
}

Register-PFEducation -Topic 'storage-report' `
    -Analogy 'Think of the machine as a building: the volumes are rooms and how full they are, memory is the desk space being worked on right now, and the layout is the floor plan underneath both.' `
    -Lines @(
        @{ Term = 'MOUNTED';   Means = 'Filesystems you can actually write to, fullest first.' }
        @{ Term = 'free';      Means = 'Space left on that volume — the number that runs out and stops things.' }
        @{ Term = 'RAM';       Means = 'Working memory. "Available" is what a new program could take right now.' }
        @{ Term = 'cache';     Means = 'Memory used for caching. It can overlap with reported availability, so do not add it again.' }
        @{ Term = 'swap / pagefile'; Means = 'Disk standing in for RAM — swap on Linux, pagefile on Windows. A little is normal; climbing steadily is not.' }
        @{ Term = 'LAYOUT';    Means = 'The physical disks and the partitions cut from them.' }
        @{ Term = 'not mounted'; Means = 'A partition with no path attached, so nothing can read or write it yet.' }
    ) `
    -Footer 'Everything here is read-only — this command changes nothing.'

# ==============================================================================
# storage root — where should what grows live, and what still does not
# ==============================================================================
#
# Read-only, always. It reports and points; it never moves, declares or deletes anything.
#
# Eligibility itself lives in components/shared/volumes.ps1, because `nav setup` asks the
# same question about directories that this asks about volumes, and two copies of a rule
# about hardware is precisely the drift this repository has been bitten by before.
# ==============================================================================

function Show-StorageRoot {
    param([switch]$ShowNative)

    $candidates = @(Get-PFStorageCandidate)
    $eligible   = @($candidates | Where-Object { $_.Eligible })

    Write-Host ''
    $view=Get-PFView
    Write-PFLine 'Storage root' Cyan $view
    $rows=@(foreach ($c in $candidates) {
        $verdict=if ($c.Eligible) { 'eligible' } else { $c.Reason }
        ,@($c.Name,$c.Label,(Format-StorageSize $c.SizeBytes),(Format-StorageSize $c.FreeBytes),$verdict)
    })
    Write-PFTable @('Volume','Label','Size','Free','Verdict') $rows @(2,3) $view -LabelHeading
    Write-Host ''
    if (!$candidates.Count) {
        Write-PFLine 'No volumes could be checked.' Yellow $view
    } elseif (!$eligible.Count) {
        Write-PFLine 'No other volume qualifies. Check the reasons above before choosing a storage location.' DarkGray $view '  ' '  '
    }

    # ---- what is still on the system drive ------------------------------------
    $stragglers = @()
    try { $stragglers = @(Get-StorageStraggler) } catch { }

    $unmoved   = @($stragglers | Where-Object { -not $_.Redirected })
    $linked    = @($stragglers | Where-Object { $_.Redirected })
    $totalSize = ($unmoved | Measure-Object SizeBytes -Sum).Sum

    Write-PFLine '  ON THE SYSTEM DRIVE' Cyan $view
    if (!$unmoved.Count) {
        Write-PFLine '    No known directories listed here.' '' $view
    } else {
        $rows=@(foreach ($s in $unmoved) {
            $how=if ($s.Variable) { $s.Variable } else { 'no variable — needs a link' }
            $row=@($s.Name,(Format-StorageSize $s.SizeBytes),$how)
            if ($ShowNative) { $row+=$s.Path }
            ,$row
        })
        $headers=@('What','Size','Moved by')
        if ($ShowNative) { $headers+='Path' }
        Write-PFTable $headers $rows @(1) $view
        Write-PFField 'Total' (Format-StorageSize $totalSize) '' $view
    }

    # Already-redirected paths still EXIST on the system drive and still measure the same
    # size through the link. Reporting them as unmoved would nag about finished work.
    if ($linked.Count) {
        Write-Host ''
        Write-PFLine 'ALREADY REDIRECTED (linked to another location)' Cyan $view '  ' '  '
        foreach ($s in $linked) {
            Write-PFField $s.Name (Format-StorageSize $s.SizeBytes) '' $view
            if ($ShowNative) { Write-PFLine $s.Path DarkGray $view '    ' '    ' }
        }
    }

    Write-Host ''
    Write-PFLine 'This report moves nothing.' DarkGray $view '  ' '  '
    Write-PFLine 'storage root --show-native   show directory paths' DarkGray $view '  ' '  '
    Write-Host ''
}

Register-PFEducation -Topic 'storage-root' `
    -Analogy 'A kitchen with one small worktop and a large empty table: the question is not whether the table is bigger, but whether it is yours to use and still there tomorrow.' `
    -Lines @(
        @{ Term = 'eligible';       Means = 'Not the system volume, not on a disk you can unplug, and PowerFlow could actually create a file there — probed, not assumed.' }
        @{ Term = 'removable disk'; Means = 'Windows reports USB drives as "Fixed", so this is decided by the bus the DISK is on, not by the volume type.' }
        @{ Term = 'not writable';   Means = 'A mount can be read-only or owned by another user while its permission bits look fine. The only honest test is to try writing.' }
        @{ Term = 'MOVED BY';       Means = 'The variable that relocates it. "needs a link" means the tool offers none, so a junction or symlink is the only route.' }
        @{ Term = 'already redirected'; Means = 'The directory is a link: it still exists and measures the same, but the bytes are elsewhere. Finished work, not a finding.' }
    ) `
    -Footer 'Nothing here changes anything. It is a report you can run before and after an install.'

function storage {
    # NO param() block. A param() would bind -a and -D as parameter NAMES, and PowerShell's
    # prefix matching would make -D ambiguous with any other D parameter. See the header.
    $showNative = $false
    $words      = @()

    # --educate is pulled out FIRST. This command hand-parses its arguments, so an
    # unrecognised token falls through to the verb switch and is reported as "no volume or
    # command matching '--educate'" — the unbindable-token failure the flag convention
    # exists to prevent.
    $educated = Split-PFEducateFlag -Argv $args -Command 'storage'
    $educate  = $educated.Educate

    foreach ($argument in $educated.Argv) {
        $token = "$argument"
        if (!$token.Trim()) { Write-Host 'Supply a nonempty folder path.' -ForegroundColor Red; return }
        if ($token -eq '--show-native') { $showNative = $true; continue }
        if ($token -in @('-h', '--help')) { Show-StorageHelp; return }
        $words += $token
    }

    $verb = if ($words.Count) { $words[0] } else { '' }
    $rest = @($words | Select-Object -Skip 1)

    switch ($verb.ToLowerInvariant()) {
        ''       {
            Show-StorageOverview -ShowNative:$showNative
            if ($educate) { Write-PFEducation -Topic 'storage-overview' }
            return
        }
        'help'   { Show-StorageHelp; return }
        'report' {
            Show-StorageReport -ShowNative:$showNative
            if ($educate) { Write-PFEducation -Topic 'storage-report' }
            return
        }
        'root' {
            Show-StorageRoot -ShowNative:$showNative
            if ($educate) { Write-PFEducation -Topic 'storage-root' }
            return
        }
        'docker' { Show-StorageDocker -ShowNative:$showNative; return }
        'apps'   {
            # Delegates rather than reimplements: installed-apps already owns the size-band
            # browser, and duplicating it would create two things to keep in step.
            if ($rest[0] -eq 'browse') {
                if ($rest.Count -ne 1) { Write-Host 'Use storage apps browse without additional words.' -ForegroundColor Red; return }
                installed-apps
            } elseif ($rest.Count) { installed-apps @rest } else { installed-apps -o }
            return
        }
        'big' {
            if ($rest.Count) { disk-big @rest } else { disk-big }
            return
        }
    }

    if ($rest.Count -gt 1) {
        Write-Host "Quote a folder with spaces. Try storage d 'Games/Example Game'." -ForegroundColor Red
        return
    }
    try {
        $volume=Resolve-StorageVolume -Selector $verb
        $boundary=Get-StorageBoundary
    } catch { Write-Host 'Cannot identify a unique volume. Check storage for the exact root.' -ForegroundColor Red; return }
    if ($volume) {
        $target=$null
        if ($rest.Count) {
            try { $target=Resolve-PFStorageDirectory $volume.Root $rest[0] $boundary }
            catch { Write-Host 'Folder missing, inaccessible or redirected. Nothing was measured. Check the relative folder path.' -ForegroundColor Red; return }
        }
        Show-StorageVolumeDetail -Volume $volume -Target $target -Boundary $boundary -Selector $verb -ShowNative:$showNative
        if ($educate) { Write-PFLine 'A folder includes its descendants. Next opens a child, Up shows its parent. Partial totals are lower bounds.' Secondary }
        return
    }
    if ($rest.Count) { Write-Host 'Unknown volume. Use storage to check available volumes.' -ForegroundColor Red; return }

    $folder = Get-Item -LiteralPath $verb -Force -ErrorAction SilentlyContinue
    if ($folder -and $folder.PSProvider.Name -eq 'FileSystem' -and $folder.PSIsContainer) {
        Write-Host ''
        Write-PFLine $folder.FullName Cyan
        for ($ancestor=$folder;$ancestor;$ancestor=$ancestor.Parent) {
            if ($ancestor.Attributes -band [IO.FileAttributes]::ReparsePoint) {
                Write-Host 'Choose the original folder instead of a link.' -ForegroundColor Red; return
            }
        }
        Show-StorageChildren -Root $folder.FullName -Boundary $boundary -ShowNative:$showNative
        if ($educate) { Write-PFLine 'Each row includes its descendants. Folder bars use the total measured here, including omitted rows.' Secondary }
        return
    }

    Write-PFLine "No volume, folder or command matching '$verb'." Red
    $names = @(Get-StorageVolume | ForEach-Object { $_.Name })
    if ($names.Count) { Write-Host "  Volumes here: $($names -join '  ')" -ForegroundColor DarkGray }
    Write-Host '  storage help' -ForegroundColor DarkGray
}

Register-PFCommand -Name 'storage' -Section '🗄️ DISK RECLAIM' `
    -Synopsis 'list volumes or show the largest immediate children of a volume or folder' -Example 'storage · storage D: · storage d SteamLibrary · storage ./SteamLibrary'
Register-PFCommand -Name 'storage report' -Section '🗄️ DISK RECLAIM' `
    -Synopsis 'volumes, memory, swap and disk layout in one read-only view' -Example 'storage report --educate'
Register-PFCommand -Name 'storage apps' -Section '🗄️ DISK RECLAIM' `
    -Synopsis 'overview by default, pass a size band to browse apps' -Example 'storage apps 2gb-4gb'
Register-PFCommand -Name 'storage big' -Section '🗄️ DISK RECLAIM' `
    -Synopsis 'large folders and files (vhdx, node_modules, caches)' -Example 'storage big 50gb-200gb'
Register-PFCommand -Name 'storage docker' -Section '🗄️ DISK RECLAIM' `
    -Synopsis 'reclaimable container space, per the daemon' -Example 'storage docker'
Register-PFCommand -Name 'storage root' -Section '🗄️ DISK RECLAIM' `
    -Synopsis 'which drive could hold what grows, and what is still on the system one' -Example 'storage root --educate'

function Get-PFStorageHelpActions {
    New-PFHelpAction 'storage <volume>' 'Size the immediate children of a volume or folder' 'storage <volume> [relative-folder]' -Example 'storage d SteamLibrary/steamapps/common'
    New-PFHelpAction 'storage help' 'Read disk usage options'
}
