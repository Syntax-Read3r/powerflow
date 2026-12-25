# Domain: Proxmox | File: resource-pool-tree.ps1
# Purpose: Render a single pool snapshot as a connected tree, including incomplete branches.
# Functions: Get-PmxTreeStyle, Get-PmxCells, Write-PmxTreeLine, Get-PmxTreeRows, Write-PmxPoolTree
# Depends: shared.ps1, resource-pool-read.ps1, fonts adapter

function Get-PmxTreeStyle {
    $interactive=$false
    $box=$true
    $icons=$false
    try {
        $interactive=![Console]::IsOutputRedirected -and $Host.UI.SupportsVirtualTerminal -and $env:TERM -ne 'dumb' -and
            $PSStyle.OutputRendering -ne 'PlainText'
        $encoding=[Console]::OutputEncoding
        $box=$encoding.GetString($encoding.GetBytes('├── ●')) -ceq '├── ●'
        if ($interactive -and $box -and (Get-Command Test-NerdFont -ErrorAction SilentlyContinue)) { $icons=Test-NerdFont }
    } catch { $icons=$false }
    $style=@{More='├── ';Last='└── ';Guide='│   ';Tree='';Folder='';Icons=$icons;Box=$box
        Color=($interactive -and !$env:NO_COLOR -and $PSStyle.OutputRendering -ne 'PlainText')}
    if (!$box) { $style.More='|-- '; $style.Last='\-- '; $style.Guide='|   ' }
    elseif ($interactive) { $style.Tree='🌳  ' }
    if ($icons) { $style.Folder="$([char]0xf115)  " }
    $style
}

function Get-PmxCells {
    param([string]$Text)
    if ($Text -notmatch '[^\x20-\x7e\u2500-\u257f\u25a0-\u25ff\ue000-\uf8ff]') { return $Text.Length }
    $cells=0
    $parts=[Globalization.StringInfo]::GetTextElementEnumerator($Text)
    while ($parts.MoveNext()) {
        $element=$parts.GetTextElement()
        $code=[char]::ConvertToUtf32($element,0)
        if ($element -match '^[\p{Mn}\p{Me}]') { continue }
        if ($code -ge 0x1f300 -or $element -match '^[\u1100-\u115f\u2329\u232a\u2e80-\ua4cf\uac00-\ud7a3\uf900-\ufaff\ufe10-\ufe19\ufe30-\ufe6f\uff01-\uff60\uffe0-\uffe6]|\ufe0f') { $cells++ }
        $cells++
    }
    $cells
}

function Write-PmxTreeLine {
    param($Style,[string]$Text,[string]$Prefix='',[string]$Guide='',[string]$Color='Gray',[string]$Id,[string]$State,[string]$StateColor)
    $width=$Style.Width
    $plain=$Prefix+$Text
    if ((Get-PmxCells $plain) -le $width) {
        if (!$Style.Color) { Write-Host $plain; return }
        if ($Prefix) { Write-Host $Prefix -NoNewline -ForegroundColor DarkGray }
        if ($Id) {
            $start=$Text.IndexOf($Id,[StringComparison]::Ordinal)
            Write-Host $Text.Substring(0,$start) -NoNewline -ForegroundColor Cyan
            Write-Host $Id -NoNewline -ForegroundColor Yellow
            Write-Host $Text.Substring($start+$Id.Length,$Text.Length-$start-$Id.Length-$State.Length) -NoNewline -ForegroundColor Gray
            Write-Host $State -ForegroundColor $StateColor
        } elseif ($Text.EndsWith('  empty')) {
            Write-Host $Text.Substring(0,$Text.Length-7) -NoNewline -ForegroundColor $Color
            Write-Host '  empty' -ForegroundColor DarkGray
        } else { Write-Host $Text -ForegroundColor $Color }
        return
    }
    # On a narrow terminal keep whole names together whenever possible. Never slice a grapheme.
    $line=$Prefix
    $used=Get-PmxCells $Prefix
    $base=Get-PmxCells $Guide
    foreach ($token in [regex]::Matches($Text.Trim(),'[◆●○◷·@] +\S+|\? +Unknown|[0-9]+ +(?:guests?|running|stopped|templates?|other|unknown)\b|\S+')) {
        $word=$token.Value
        $size=Get-PmxCells $word
        if ($used -gt $base -and $used+1+$size -gt $width) {
            Write-Host $line
            $line=$Guide
            $used=$base
        }
        if ($used -gt $base) { $line+=' '; $used++ }
        if ($used+$size -le $width) { $line+=$word; $used+=$size; continue }
        $parts=[Globalization.StringInfo]::GetTextElementEnumerator($word)
        while ($parts.MoveNext()) {
            $part=$parts.GetTextElement()
            $n=Get-PmxCells $part
            if ($used+$n -gt $width) { Write-Host $line; $line=$Guide; $used=$base }
            $line+=$part
            $used+=$n
        }
    }
    Write-Host $line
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
                Cells=(Get-PmxCells ($branch+$text));Detail="$($child.type)  raw state $($child.status)  owner $owner"}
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
        if ($row.Id -and $row.Cells+2+$row.State.Length -le $style.Width) { $column=[math]::Max($column,$row.Cells+2) }
    }
    foreach ($row in $rows) {
        if (!$row.Id) { Write-PmxTreeLine $style $row.Text $row.Branch $row.Guide Blue; continue }
        $spaces=if ($column+$row.State.Length -le $style.Width) { [math]::Max(1,$column-$row.Cells) } else { 1 }
        $line=$row.Text+(' '*$spaces)+$row.State
        Write-PmxTreeLine $style $line $row.Branch $row.Guide -Id $row.Id -State $row.State -StateColor $row.Color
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
    if ($style.Explain) {
        Write-PmxTreeLine $style 'VM = QEMU, CT = LXC. A template counts once, regardless of raw state.'
        Write-PmxTreeLine $style $Data.explanation
    }
    foreach ($command in $Data.nativeCommands) { Write-PmxTreeLine $style $command -Color DarkGray }
}
