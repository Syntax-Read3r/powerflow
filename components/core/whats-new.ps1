# Domain: Core | File: whats-new.ps1
# Purpose: Render inert, bundled release examples and deliver the first interactive notice.
# Depends: platform update adapter, installed release catalogue and the short command registry.

function Write-PFNoticeLine {
    param([string]$Text,[string]$Color,[switch]$NoNewline)
    $textOnly=ConvertTo-PFVisibleText $Text
    $width=Get-PFNoticeWidth
    $paint=$Color -and (Test-PFNoticeColor)
    if ($NoNewline) {
        if ($paint) { Write-Host $textOnly -ForegroundColor $Color -NoNewline }
        else { Write-Host $textOnly -NoNewline }
        return
    }
    if ((Get-PFCells $textOnly) -gt $width -and (Get-PFCells $textOnly.TrimStart()) -le $width) { $textOnly=$textOnly.TrimStart() }
    $indent=[regex]::Match($textOnly,'^ *').Value
    foreach ($line in Format-PFLines $textOnly.TrimStart() $width $indent $indent) {
        if ($paint) { Write-Host $line -ForegroundColor $Color }
        else { Write-Host $line }
    }
}

function Write-PFNoticeExample {
    param([string]$Command,[string]$Description,[int]$Column)
    if ($Column+2+(Get-PFCells $Description) -le (Get-PFNoticeWidth)) {
        Write-PFNoticeLine ('  '+$Command.PadRight($Command.Length+[math]::Max(1,$Column-(Get-PFCells $Command)))) -Color Cyan -NoNewline
        Write-PFNoticeLine $Description
    } else {
        Write-PFNoticeLine "  $Command" -Color Cyan
        Write-PFNoticeLine "    $Description"
    }
}

function ConvertTo-PFNoticeText {
    param($Value)
    if ($Value -isnot [string]) { return '' }
    (ConvertTo-PFVisibleText $Value).Trim()
}

function Get-PFReleaseCatalogue {
    try {
        $file=Join-Path $script:PowerFlowRoot 'components/core/releases.json'
        $data=Get-Content -LiteralPath $file -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        if ($data.schema -ne 1 -or $data.releases -isnot [array] -or $data.retired -isnot [array]) { return }
        $seen=@{}
        foreach ($release in $data.releases) {
            if (!(Test-PFReleaseVersion $release.version) -or !(Test-PFReleaseVersion $release.previous) -or
                [version]$release.previous -ge [version]$release.version -or $seen[$release.version] -or
                $release.features -isnot [array] -or $release.title -isnot [string] -or
                ($null -ne $release.fixesOnly -and $release.fixesOnly -isnot [bool])) { continue }
            if (!$release.features.Count -and !$release.fixesOnly) { continue }
            if ($release.features.Count -and $release.fixesOnly) { continue }
            $seen[$release.version]=$true
            $release.title=ConvertTo-PFNoticeText $release.title
            $valid=[bool]$release.title
            foreach ($feature in $release.features) {
                if ($feature.id -isnot [string] -or !$feature.id -or $feature.platform -notin 'Both','Linux','Windows' -or
                    $feature.commands -isnot [array] -or !$feature.commands.Count) { $valid=$false; break }
                foreach ($field in 'title','prerequisite','safety','help') {
                    if ($feature.$field -isnot [string]) { $valid=$false; break }
                    $feature.$field=ConvertTo-PFNoticeText $feature.$field
                }
                if (!$feature.title -or !$feature.help) { $valid=$false; break }
                foreach ($row in $feature.commands) {
                    foreach ($field in 'syntax','example','description') {
                        if ($row.$field -isnot [string]) { $valid=$false; break }
                        $row.$field=ConvertTo-PFNoticeText $row.$field
                        if (!$row.$field) { $valid=$false }
                    }
                    if ($row.id -isnot [string] -or !$row.id) { $valid=$false }
                }
                $feature.commands=@($feature.commands | Where-Object { "$($feature.id).$($_.id)" -notin $data.retired })
            }
            if ($valid) { $release }
        }
    } catch { return } # Replay still provides the project release link.
}

function Show-PFUpgradeSummary {
    param([string]$To,[string]$From,[switch]$Automatic)
    $entries=@(Get-PFReleaseCatalogue | Where-Object {
        $_.version -ceq $To -or ($From -and [version]$_.version -gt [version]$From -and [version]$_.version -lt [version]$To)
    } | Sort-Object { [version]$_.version } -Descending)
    $expected=$To
    $gap=!$entries.Count
    foreach ($entry in $entries) {
        if ($expected -cne $entry.version) { $gap=$true }
        $expected=$entry.previous
    }
    if ($From -and $expected -cne $From) { $gap=$true }
    if (!$gap -and !($entries | Where-Object { !$_.fixesOnly })) {
        Write-PFNoticeLine "✓ PowerFlow v$To  ·  Fixes and improvements" -Color Green
        return
    }

    $prefix=$script:PFShortNames | Select-Object -First 1
    $groups=@()
    $known=@{}
    $total=0
    $hints=@()
    foreach ($entry in $entries) {
        foreach ($feature in $entry.features) {
            if (!$feature.commands.Count) { continue }
            if ($feature.platform -notin 'Both',$script:PowerFlowOS) {
                $hints+="$($feature.title) ($($feature.platform))  ·  $($feature.prerequisite)"
                $hints+=$feature.help
                continue
            }
            if ($feature.id -like 'powerflow*' -and !$prefix) {
                $hints+='Both shortcuts are already in use. Run pwsh-help powerflow-update.'
                continue
            }
            $rows=@(foreach ($row in $feature.commands) {
                $key=$row.syntax -replace '\s+',' '
                if ($known[$key]) { continue }
                $known[$key]=$true
                if ($entry.version -eq '5.10.1') {
                    $command=$row.example.Split(' ')[0]
                    if ($command -eq 'pfw' -and $prefix) { $row.example=$row.example -replace '^pfw ', "$prefix " }
                    elseif ($command -eq 'file' -and $script:PFTaskBindings.Count -and !(Test-PFTaskName file) -and (Test-PFTaskName f)) {
                        $row.example=$row.example -replace '^file ','f '
                    }
                    elseif ($command -in 'tab','pc','file','room','shell','terminal','teach','wslo','pfw','github','here' -and
                        (Test-Path Function:Set-PFActionNames) -and ($command -eq 'pfw' -or
                        ($command -in 'github','here' -and !$script:PF_CommandRegistry[$command]) -or
                        ($command -notin 'github','here' -and !(Test-PFTaskName $command)))) {
                        $row.example=if ($prefix) { "$prefix help $command" } else { "pwsh-h $command" }
                    }
                }
                if ($feature.id -like 'powerflow*') { $row.example=$row.example -replace '\bpfw\b',$prefix }
                $row
            })
            if (!$rows.Count) { continue }
            $total+=$rows.Count
            $groups+=@{Feature=$feature;Rows=$rows;Version=$entry.version}
        }
    }

    $heading=if ($Automatic) { "✓ PowerFlow v$To" } else { "PowerFlow v$To" }
    Write-PFNoticeLine "$heading  ·  What’s new" -Color Green
    $shown=0
    $links=@()
    foreach ($group in $groups) {
        if ($Automatic -and $shown -ge 6) { break }
        $feature=$group.Feature
        $heading=$feature.title
        if ($entries.Count -gt 1 -or $gap) { $heading="v$($group.Version)  ·  $heading" }
        Write-PFNoticeLine ''
        Write-PFNoticeLine "  $heading" -Color Yellow
        if ($feature.prerequisite) { Write-PFNoticeLine "  $($feature.prerequisite)" }
        $column=($group.Rows.example | ForEach-Object { Get-PFCells $_ } | Measure-Object -Maximum).Maximum+3
        foreach ($row in $group.Rows) {
            if ($Automatic -and $shown -ge 6) { break }
            Write-PFNoticeExample $row.example $row.description $column
            $shown++
        }
        if ($feature.safety) { Write-PFNoticeLine "  $($feature.safety)" }
        $link=$feature.help -replace '\bpfw\b',[string]$prefix
        if ($link -notin $links -and $link -notin $group.Rows.example) { $links+=$link }
    }
    foreach ($hint in $hints | Select-Object -Unique) { Write-PFNoticeLine "  $hint" -Color DarkGray }
    if ($gap -or (!$total -and !$hints.Count)) {
        $reason=if ($entries.Count) { 'Command history is incomplete for this range.' } else { 'Command history is unavailable for this release.' }
        Write-PFNoticeLine "  $reason" -Color DarkGray
        Write-PFNoticeLine "  https://github.com/Syntax-Read3r/powerflow/releases/tag/v$To" -Color DarkGray
    }
    if ($Automatic -and $prefix -and $total) {
        if ($total -gt $shown) {
            $more=$total-$shown
            $unit=if ($more -eq 1) { 'example' } else { 'examples' }
            $links=@("$more more $unit  ·  $prefix new shows all $total")+$links
        } else { $links=@("$prefix new  Replay")+$links }
    }
    if ($links.Count) {
        $footer='  '+($links -join '  ·  ')
        if ((Get-PFCells $footer) -le (Get-PFNoticeWidth)) { Write-PFNoticeLine $footer -Color DarkGray }
        else { foreach ($link in $links) { Write-PFNoticeLine "  $link" -Color DarkGray } }
    }
}

function Show-PFWhatsNew {
    param([string]$Version)
    if ($Version) {
        $target=$Version -replace '^v',''
        if (!(Test-PFReleaseVersion $target)) { Write-PFWarning 'Use a release version such as 5.9.1 or v5.9.1.'; return }
        Show-PFUpgradeSummary -To $target
        return
    }
    $range=Get-PFUpgradeRange (Get-PFInstalledManifest)
    if ($range -and $range.to -ceq $script:POWERFLOW_VERSION) {
        Show-PFUpgradeSummary -From $range.from -To $range.to
    } elseif (Test-PFReleaseVersion $script:POWERFLOW_VERSION) {
        Write-PFNoticeLine 'No verified upgrade history for this shell. Showing the loaded release.' -Color DarkGray
        Show-PFUpgradeSummary -To $script:POWERFLOW_VERSION
    } else { Write-PFWarning 'This build has no release history. Specify a published version such as 5.9.1.' }
}

function Show-PFStartupNotice {
    # A true result also suppresses a competing update prompt on this launch.
    if (!(Test-PFUpdateInteractive)) { return $false }
    $record=Get-PFInstalledManifest
    if ($record.version -cne $script:POWERFLOW_VERSION -or !(Get-PFUpgradeRange $record)) { return $false }
    $ErrorActionPreference='Stop'
    $lock=$null
    try {
        $storage=Get-PFUpgradeStorage $script:PowerFlowRoot
        if (!(Test-PFUpgradePending $record $storage)) { return $false }
        $lock=Enter-PFUpgradeLock $storage
        if (!$lock) { return $true }
        $record=Get-PFInstalledManifest
        if ($record.version -cne $script:POWERFLOW_VERSION -or !(Test-PFUpgradePending $record $storage)) { return $false }
        Show-PFUpgradeSummary -From $record.lastUpgrade.from -To $record.version -Automatic
        Write-PFUpgradeFile $storage.Seen $record.noticeId
        return $true
    } catch {
        Write-PFNoticeLine 'PowerFlow could not finish the upgrade notice. It will retry on the next launch.' -Color DarkGray
        return $true
    } finally { if ($lock) { $lock.Dispose() } }
}
