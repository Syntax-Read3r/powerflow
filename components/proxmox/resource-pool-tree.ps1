# Domain: Proxmox | File: resource-pool-tree.ps1
# Purpose: Render a single pool snapshot as a connected tree, including incomplete branches.
# Functions: Get-PmxTreeStyle, Get-PmxCells, Write-PmxTreeLine, Get-PmxTreeRows, Write-PmxPoolTree
# Depends: shared.ps1, resource-pool-read.ps1, fonts adapter

function Get-PmxTreeStyle {
    $view=Get-PFView
    $box=$view.Box
    $interactive=$view.Unicode
    $icons=$false
    if ($interactive -and (Get-Command Test-NerdFont -ErrorAction SilentlyContinue)) {
        try { $icons=Test-NerdFont } catch { $icons=$false }
    }
    $style=@{More='├── ';Last='└── ';Guide='│   ';Tree='';Folder='';Icons=$icons;Box=$box;Color=$view.Color;Light=$view.Light;TrueColor=$view.TrueColor}

    if (!$box) { $style.More='|-- '; $style.Last='\-- '; $style.Guide='|   ' }
    elseif ($interactive) { $style.Tree='🌳  ' }
    if ($icons) { $style.Folder="$([char]0xf115)  " }
    $style
}

function Get-PmxCells {
    param([string]$Text)
    Get-PFCells $Text
}

function Write-PmxTreeLine {
    param($Style,[string]$Text,[string]$Prefix='',[string]$Guide='',[string]$Color='Gray',[string]$Id,[string]$State,[string]$StateColor,[switch]$ContinueLine)
    $width=$Style.Width
    $Color=switch ($Color) { Blue { 'Heading' } Cyan { 'Heading' } Gray { 'Body' } DarkGray { 'Secondary' } Yellow { 'Warning' } default { $Color } }
    $Text=ConvertTo-PFVisibleText $Text
    $plain=$Prefix+$Text
    if ((Get-PmxCells $plain) -le $width) {
        if (!$Style.Color) { Write-Host $plain -NoNewline:$ContinueLine; return }
        if ($Prefix) { Write-PFRun $Prefix Connector $Style -NoNewline }
        if ($Id) {
            $start=$Text.IndexOf($Id,[StringComparison]::Ordinal)
            Write-PFRun $Text.Substring(0,$start) Example $Style -NoNewline
            Write-PFRun $Id Command $Style -NoNewline
            Write-PFRun $Text.Substring($start+$Id.Length,$Text.Length-$start-$Id.Length-$State.Length) Body $Style -NoNewline
            $role=switch ($StateColor) {
                Green { 'Command' }
                Yellow { 'Warning' }
                Red { 'Danger' }
                Magenta { 'Heading' }
                default { 'Secondary' }
            }
            Write-PFRun $State $role $Style -NoNewline:$ContinueLine
        } elseif ($Text.EndsWith('  empty')) {
            Write-PFRun $Text.Substring(0,$Text.Length-7) Heading $Style -NoNewline
            Write-PFRun '  empty' Secondary $Style
        } else { Write-PFRun $Text $Color $Style -NoNewline:$ContinueLine }
        return
    }
    Write-PFLine $Text $Color $Style $Prefix $Guide
}

function Get-PmxTreeRows {
    param($Node,$Style,[string]$Indent='')
    $siblings=@($Node.Children)+@($Node.Guests)
    $digits=$Style.Digits[$Node.Depth]
    for ($i=0;$i -lt $siblings.Count;$i++) {
        $child=$siblings[$i]
        $last=$i -eq $siblings.Count-1
        $branch=$Indent+$(if ($last) { $Style.Last } else { $Style.More })
        $guide=$Indent+$(if ($last) { '    ' } else { $Style.Guide })
        if ($child.vmid) {
            $type=switch ($child.type) { qemu { 'VM' } lxc { 'CT' } default { '??' } }
            if ($Style.Icons) {
                $type=if ($child.template) { [char]0xf5fd } elseif ($type -eq 'CT') { [char]0xf1b2 } else { [char]0xf108 }
            }
            $id=([string]$child.vmid).PadLeft($digits)
            $name=if ($child.name) { $child.name } else { '(unnamed)' }
            $owner=if ($child.node) { $child.node } else { 'unknown owner' }
            if (!$Style.Single) { $name+="  @ $owner" }
            $state=if ($child.template) { 'template' } else { $child.status }
            $symbol,$color=switch ($state) {
                running { '●','Green' }
                stopped { '○','DarkGray' }
                template { '◆','Magenta' }
                default { '·','Yellow' }
            }
            if ($Style.Box) { $state="$symbol $state" }
            $text="$type  $id  $name"
            [pscustomobject]@{Branch=$branch;Guide=$guide;Text=$text;Id=$id;State=$state;Color=$color
                Metrics=$child.metrics;Cells=(Get-PmxCells ($branch+$text));Detail="$($child.type)  raw state $($child.status)  owner $owner"}
        } else {
            $label=$child.Label
            if (!$child.Special) {
                $label=$Style.Folder+$label
                if (!$child.Pool) { $label+=' [unavailable]' }
                elseif ($Style.Complete -and !$child.Children.Count -and !$child.Guests.Count) { $label+='  empty' }
                if ($Style.Explain -and $child.Pool) {
                    $direct=$child.Pool.directGuestCount
                    $total=$child.Pool.subtreeGuestCount
                    if ($null -eq $direct) { $direct=$total='?' }
                    $label+="  [$direct direct / $total subtree]"
                }
            }
            [pscustomobject]@{Branch=$branch;Guide=$guide;Text=$label}
            Get-PmxTreeRows $child $Style $guide
        }
    }
}

function New-PmxTreeBranch {
    param([string]$Label,[int]$Depth=1,[switch]$Special)
    @{Label=$Label;Depth=$Depth;Special=$Special.IsPresent;Children=[Collections.Generic.List[object]]::new();Guests=[Collections.Generic.List[object]]::new()}
}

function Write-PmxPoolTree {
    param($Data)
    $style=Get-PmxTreeStyle
    $style.Width=Get-PmxTextWidth
    $style.Complete=$Data.coverage -eq 'complete'
    $style.Explain=[bool]$Data.explanation
    $nodes=[Collections.Generic.Dictionary[string,object]]::new([StringComparer]::Ordinal)
    $root=New-PmxTreeBranch '' 0
    $style.Digits=@{}
    $nodes['']=$root
    # The snapshot already orders pool paths depth first and guest IDs numerically.
    foreach ($pool in $Data.pools) {
        $parent=''
        foreach ($part in $pool.poolId.Split('/')) {
            $path=if ($parent) { "$parent/$part" } else { $part }
            if (!$nodes.ContainsKey($path)) {
                $nodes[$path]=New-PmxTreeBranch $part ($nodes[$parent].Depth+1)
                $nodes[$parent].Children.Add($nodes[$path])
            }
            $parent=$path
        }
        $nodes[$parent].Pool=$pool
    }
    $nodes['/unassigned']=New-PmxTreeBranch 'Unassigned' -Special
    $nodes['/unknown']=New-PmxTreeBranch 'Membership unknown' -Special
    $owners=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($guest in $Data.guests) {
        $key=if ($guest.poolId -and $nodes.ContainsKey($guest.poolId)) { $guest.poolId }
            elseif ($guest.membership -eq 'unassigned') { '/unassigned' } else { '/unknown' }
        $nodes[$key].Guests.Add($guest)
        $depth=$nodes[$key].Depth
        $style.Digits[$depth]=[math]::Max([int]$style.Digits[$depth],([string]$guest.vmid).Length)
        [void]$owners.Add([string]$guest.node)
    }
    foreach ($key in '/unassigned','/unknown') { if ($nodes[$key].Guests.Count) { $root.Children.Add($nodes[$key]) } }
    $style.Single=$style.Complete -and $owners.Count -eq 1 -and !$owners.Contains('')
    $title=if ($style.Single) { $Data.guests[0].node } else { 'Cluster' }
    $sep=if ($style.Box) { '  ·  ' } else { '  |  ' }
    Write-PmxTreeLine $style ($style.Tree+(@($title,'Resource pools',$Data.coverage) -join $sep)) -Color Cyan
    foreach ($warning in Get-PmxPoolWarnings $Data) { Write-PmxTreeLine $style $warning -Color Yellow }
    $rows=@(Get-PmxTreeRows $root $style)
    $column=0
    foreach ($row in $rows) {
        if ($row.Id -and $row.Cells+2+(Get-PmxCells $row.State) -le $style.Width) { $column=[math]::Max($column,$row.Cells+2) }
    }
    if ($Data.schemaVersion -eq 2) {
        $columns=[ordered]@{}
        $titles=@{disk='Disk GiB';memory='RAM GiB';cpu='CPU / vCPUs'}
        foreach ($kind in 'disk','memory','cpu') {
            if ($Data.metricCoverage.Contains($kind)) { $columns[$kind]=$titles[$kind].Length }
        }
        $edge=$column+6
        foreach ($row in $rows) {
            if (!$row.Id) { continue }
            $edge=[math]::Max($edge,[math]::Max($column,$row.Cells+2)+(Get-PmxCells $row.State))
            $values=@{}
            foreach ($key in @($columns.Keys)) {
                $values[$key]=Format-PmxTreeMetric $key $row.Metrics[$key] $style.Box
                $columns[$key]=[math]::Max($columns[$key],(Get-PmxCells $values[$key]))
            }
            $row | Add-Member NoteProperty Values $values
        }
        $wide=$edge+($columns.Values | Measure-Object -Sum).Sum+2*$columns.Count -le $style.Width
        $legend=@(
            if ($columns.Contains('disk')) { 'Disk: filesystem used / provisioned' }
            if ($columns.Contains('memory')) { 'RAM: used / limit' }
            if ($columns.Contains('cpu')) { 'CPU % and vCPU count' }
        ) -join $sep
        if ($wide) {
            $header='Guest'.PadRight($edge)
            foreach ($key in $columns.Keys) { $header+='  '+$titles[$key].PadLeft($columns[$key]) }
            Write-PmxTreeLine $style $header -Color Cyan
        }
        Write-PmxTreeLine $style $legend -Color DarkGray
    }
    foreach ($row in $rows) {
        if (!$row.Id) { Write-PmxTreeLine $style $row.Text $row.Branch $row.Guide Blue; continue }
        $spaces=if ($column+(Get-PmxCells $row.State) -le $style.Width) { [math]::Max(1,$column-$row.Cells) } else { 1 }
        $line=$row.Text+(' '*$spaces)+$row.State
        Write-PmxTreeLine $style $line $row.Branch $row.Guide -Id $row.Id -State $row.State -StateColor $row.Color -ContinueLine:($Data.schemaVersion -eq 2 -and $wide)
        if ($Data.schemaVersion -eq 2) {
            if ($wide) { Write-Host (' '*($edge-(Get-PmxCells ($row.Branch+$line)))) -NoNewline }
            foreach ($key in $columns.Keys) {
                $cell=$row.Values[$key]
                if ($wide) {
                    $split=$cell -split '(?=/| · | of )',2
                    $value=(' '*(2+$columns[$key]-(Get-PmxCells $cell)))+$split[0]
                    if ($style.Color) {
                        Write-PFRun $value Body $style -NoNewline
                        Write-PFRun $split[1] Secondary $style -NoNewline
                    } else { Write-Host "  $($cell.PadLeft($columns[$key]))" -NoNewline }
                } else { Write-PmxTreeLine $style "$($titles[$key])  $cell" $row.Guide $row.Guide }
            }
            if ($wide) { Write-Host '' }
            if ($style.Explain) {
                foreach ($key in $columns.Keys) {
                    $reason=@($row.Metrics[$key].reason,$row.Metrics[$key].capacityReason | Where-Object { $_ } | Select-Object -Unique)
                    if ($reason.Count) { Write-PmxTreeLine $style "$key  $($reason -join ', ')" $row.Guide $row.Guide DarkGray }
                }
            }
        }
        if ($style.Explain) { Write-PmxTreeLine $style $row.Detail $row.Guide $row.Guide DarkGray }
    }
    $n=$Data.totals
    Write-Host ''
    if ($null -eq $n.guests) { Write-PmxTreeLine $style 'Guest counts unknown.' }
    else {
        $counts=@(
            "$($n.guests) guest$(if ($n.guests -ne 1) { 's' })"
            "$($n.running) running"
            "$($n.stopped) stopped"
            "$($n.templates) template$(if ($n.templates -ne 1) { 's' })"
            if ($n.other) { "$($n.other) other" }
            if ($n.unknown) { "$($n.unknown) unknown" }
        )
        $scope=if (!$style.Complete) { 'Observed  ' } else { '' }
        Write-PmxTreeLine $style ($scope+($counts -join $sep))
    }
    if ($Data.schemaVersion -eq 2) { Write-PmxServerSummary $Data $style }
    if ($style.Explain) {
        Write-PmxTreeLine $style 'VM = QEMU, CT = LXC. A template counts once, regardless of raw state.'
        Write-PmxTreeLine $style $Data.explanation
    }
    foreach ($command in $Data.nativeCommands) { Write-PmxTreeLine $style $command -Color DarkGray }
}
function Format-PmxMetricNumber {
    param($Value,[double]$Scale=1,[bool]$Box=$false)
    if ($null -eq $Value) { if ($Box) { return '—' }; return 'unknown' }
    $number=$Value*$Scale
    if ($number -gt 0 -and $number -lt 0.05) { return '<0.1' }
    $number.ToString('#,##0.#',[cultureinfo]::InvariantCulture)
}

function Format-PmxTreeMetric {
    param($Kind,$Sample,[bool]$Box)
    if ($Kind -eq 'cpu') {
        $usage=Format-PmxMetricNumber $Sample.fraction 100 $Box
        if ($null -ne $Sample.fraction) { $usage+='%' }
        $sep=if ($Box) { ' · ' } else { ' of ' }
        return $usage+$sep+(Format-PmxMetricNumber $Sample.vcpus 1 $Box)
    }
    $limit=if ($Kind -eq 'disk') { $Sample.capacityBytes } else { $Sample.limitBytes }
    (Format-PmxMetricNumber $Sample.usedBytes (1/1GB) $Box)+'/'+(Format-PmxMetricNumber $limit (1/1GB) $Box)
}

function Write-PmxServerSummary {
    param($Data,$Style)
    $summary=$Data.hostSummary
    $label=if ($summary.node) { $summary.node } else { 'unknown' }
    $sep=if ($Style.Box) { ' · ' } else { ' | ' }
    Write-Host ''
    Write-PmxTreeLine $Style "Selected server$sep$label$($sep)Used / total" -Color Cyan
    $lines=@(
        if ($summary.storage) {
            foreach ($pool in $summary.storage.pools) {
                $ratio=Format-PmxMetricNumber ($pool.usedBytes/$pool.totalBytes) 100
                "Storage (ZFS) $($pool.name)  $(Format-PFCapacity $pool.usedBytes) / $(Format-PFCapacity $pool.totalBytes)$sep$ratio%"
            }
            if ($summary.storage.reason) { "Storage (ZFS)  $($summary.storage.reason)" }
        }
        if ($summary.memory) {
            $mem=$summary.memory
            $value=Format-PmxTreeMetric memory $mem $Style.Box
            if (!$mem.reason) { $value+=" GiB$sep$(Format-PmxMetricNumber ($mem.usedBytes/$mem.limitBytes) 100)%" }
            else { $value+=' GiB' }
            "RAM  $value"
        }
        if ($summary.cpu) {
            $cpu=$summary.cpu
            $equiv=Format-PmxMetricNumber $cpu.busyEquivalent 1 $Style.Box
            $percent=Format-PmxMetricNumber $cpu.fraction 100 $Style.Box
            if ($null -ne $cpu.fraction) { $percent+='%' }
            "CPU  approx. $equiv / $(Format-PmxMetricNumber $cpu.logicalCPUs 1 $Style.Box) logical CPUs$sep$percent"
        }
    )
    if ((Get-PmxCells ($lines -join '    ')) -le $Style.Width) { Write-PmxTreeLine $Style ($lines -join '    ') }
    else { foreach ($line in $lines) { Write-PmxTreeLine $Style $line } }
    $coverage=$Data.metricCoverage
    foreach ($kind in 'disk','memory','cpu') {
        if (!$coverage.Contains($kind)) { continue }
        # Filesystem coverage is QEMU only. CPU and memory also include running containers.
        $total=if ($kind -eq 'disk') { $coverage.runningVMs } else { $Data.totals.running }
        $unit=if ($kind -eq 'disk') { 'VMs' } else { 'guests' }
        $label=switch ($kind) { memory { 'RAM' } cpu { 'CPU' } default { 'disk' } }
        if ($null -eq $Data.totals.running) {
            Write-PmxTreeLine $Style "Guest $label readings$($sep)unknown" -Color Yellow
            continue
        }
        $ink=if ($coverage[$kind] -lt $total) { 'Yellow' } else { 'DarkGray' }
        Write-PmxTreeLine $Style "Guest $label readings$sep$($coverage[$kind]) of $total running $unit" -Color $ink
    }
}
