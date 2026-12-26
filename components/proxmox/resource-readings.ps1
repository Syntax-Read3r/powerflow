# Domain: Proxmox | File: components/proxmox/resource-readings.ps1
# Purpose: Validate reported values for display only. Never used for placement or mutations.
# Functions: ConvertTo-PmxReading, Get-PmxCapacityReading, Get-PmxStorageState,
#            Format-PmxReadingTime, Format-PmxCpuReading, Format-PmxReportedPercent,
#            Get-PmxReadingName, Get-PmxInventoryView, Get-PmxRunningSummary
# Depends: shared.ps1, components/shared/terminal.ps1

function ConvertTo-PmxReading {
    param($Value,[ValidateSet('B','KiB')][string]$Unit='B')
    $number=ConvertTo-PFByteCount $Value
    if ($null -eq $number) { return }
    if ($Unit -eq 'KiB') {
        if ($number -gt 9007199254740991L) { return }
        return $number*1024L
    }
    $number
}

function Get-PmxCapacityReading {
    param($Record,[int]$Precision=1,[string]$UsedField='used',[string]$TotalField='total',[string]$AvailableField='avail')
    $used=ConvertTo-PmxReading $Record.$UsedField
    $total=ConvertTo-PmxReading $Record.$TotalField
    $available=ConvertTo-PmxReading $Record.$AvailableField
    $invalid=($null -ne $Record.$UsedField -and $null -eq $used) -or
        ($null -ne $Record.$TotalField -and $null -eq $total) -or
        ($null -ne $Record.$AvailableField -and $null -eq $available)
    $conflict=$null -ne $total -and ($used -gt $total -or $available -gt $total -or
        ($null -ne $used -and $null -ne $available -and $available -gt ($total-$used)))
    $fixed=$Precision -gt 1
    @{
        Used=Format-PFCapacity $used $Precision -Fixed:$fixed
        Available=Format-PFCapacity $available $Precision -Fixed:$fixed
        Total=Format-PFCapacity $total $Precision -Fixed:$fixed
        Percent=if ($conflict) { 'Unknown' } else { Format-PFUsedPercent $used $total }
        Note=if ($conflict) { 'Conflicting capacity readings' } elseif ($invalid) { 'Invalid capacity reading' }
    }
}

function Get-PmxStorageState {
    param($Record)
    $enabled=[string]$Record.enabled
    $active=[string]$Record.active
    $status=[string]$Record.status
    if ($enabled -in '0','False' -or $status -eq 'disabled') { return 'disabled' }
    if (($null -ne $Record.enabled -and $enabled -notin '1','True') -or
        ($null -ne $Record.active -and $active -notin '0','1','True','False') -or
        ($status -and $status -notin 'active','available','inactive','unavailable','offline')) { return 'Unknown (invalid state)' }
    $yes=$status -in 'active','available'
    $no=$status -in 'inactive','unavailable','offline'
    if (($yes -and $active -in '0','False') -or ($no -and $active -in '1','True')) { return 'Unknown (conflict)' }
    if ($status -eq 'offline') { return 'offline' }
    if ($no -or $active -in '0','False') { return 'inactive' }
    if ($yes -or $active -in '1','True') { return 'active' }
    'Unknown'
}

function Format-PmxReadingTime {
    param($Value)
    $seconds=ConvertTo-PmxReading $Value
    if ($null -eq $seconds -or $seconds -gt 922337203685L) { return 'Unknown' }
    Format-PmxUptime $seconds
}

function Format-PmxReportedPercent {
    param($Value,[switch]$Fraction)
    $number=0D
    if ($null -eq $Value -or $Value -is [array]) { return 'Unknown' }
    $text=[string]$Value
    if (!$Fraction) { $text=$text -replace '%$','' }
    if ($text -notmatch '\A[0-9]+(?:\.[0-9]+)?(?:[eE][-+]?[0-9]+)?\z' -or
        ![decimal]::TryParse($text,[Globalization.NumberStyles]::Float,[cultureinfo]::InvariantCulture,[ref]$number)) { return 'Unknown' }
    if ($Fraction) {
        if ($number -gt 1) { return 'Unknown' }
        $number*=100D
    }
    if ($number -gt 100) { return 'Unknown' }
    if ($number -gt 0 -and $number -lt 0.01D) { return '<0.01%' }
    $format=if ($number -gt 0 -and $number -lt 1) { 'F2' } else { 'F1' }
    $number.ToString($format,[cultureinfo]::InvariantCulture)+'%'
}

function Format-PmxCpuReading {
    param($Count)
    $n=ConvertTo-PmxReading $Count
    if ($n -gt 0 -and $n -le [int]::MaxValue) { return "$n" }
    'Unknown'
}

function Get-PmxReadingName {
    param($Value)
    if ($Value -is [string]) {
        $text=(ConvertTo-PFVisibleText $Value).Trim()
        if ($text) { return $text }
    }
    'Unknown'
}

function Get-PmxInventoryView {
    param($Result,[string]$Identity)
    if (!$Result.Success -or $null -eq $Result.Data) { return @{Rows=@();Error='Unknown (query failed)'} }
    $rows=@(foreach ($item in $Result.Data) {
        if ($Identity -eq 'vmid') {
            if ((Test-PmxVmId $item.vmid) -and $item.type -in 'qemu','lxc') { $item }
        } elseif ($item.$Identity -is [string] -and ![string]::IsNullOrWhiteSpace($item.$Identity)) { $item }
    })
    @{Rows=$rows; Error=if ($rows.Count -ne @($Result.Data).Count) { 'Incomplete inventory (invalid rows)' }}
}

function Get-PmxRunningSummary {
    param($Inventory)
    if ($Inventory.Error) { return $Inventory.Error }
    $guests=@($Inventory.Rows | Where-Object { $_.template -ne 1 })
    $templates=$Inventory.Rows.Count-$guests.Count
    $unknown=@($guests | Where-Object { $_.status -notin 'running','stopped','paused','suspended' })
    $count=if ($unknown.Count) { 'Unknown' } else { @($guests | Where-Object status -eq 'running').Count }
    $summary="$count running of $($guests.Count)"
    if ($templates) { $summary+=", $templates template$(if ($templates -ne 1) { 's' })" }
    $summary
}
