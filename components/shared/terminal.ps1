# Domain: Shared | File: components/shared/terminal.ps1
# Purpose: Format human-readable output, keeping identity and numeric data separate.
# Functions: Get-PFView, ConvertTo-PFVisibleText, Get-PFCells, Format-PFLines,
#            Write-PFLine, Write-PFField, Write-PFTable, Write-PFNativePreview,
#            ConvertTo-PFByteCount, Format-PFCapacity, Format-PFUsedPercent, Get-PFInk
#            Write-PFRun, Write-PFRule, Write-PFHeading, Write-PFPair, Write-PFInstruction
# Depends: terminal capabilities from the platform update adapter, where loaded

function Get-PFView {
    param([int]$Width, $Capabilities)
    if (!$Capabilities -and (Test-Path Function:Get-PFTerminalCapabilities)) {
        $Capabilities=Get-PFTerminalCapabilities
    }
    if (!$Width) { $Width=[int]$Capabilities.Width }
    if ($Width -lt 16) { $Width=80 }
    $unicode=[bool]$Capabilities.Unicode
    @{
        Width=$Width
        Color=[bool]$Capabilities.Color
        TrueColor=[bool]$Capabilities.TrueColor
        Light=[bool]$Capabilities.Light
        Unicode=$unicode
        Box=if ($Capabilities) { [bool]$Capabilities.Box } else { $true }
        Separator=if ($unicode) { '  ·  ' } else { '  |  ' }
    }
}

function ConvertTo-PFVisibleText {
    param([string]$Text)
    if ($Text -notmatch '[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]') { return $Text }
    # Remove control strings, including an unterminated final sequence. Do this
    # before replacing line breaks so no hidden OSC payload becomes a second row.
    $Text=$Text -replace '(?s)(?:\x1b[\]P^_X]|[\x90\x98\x9d-\x9f]).*?(?:\x07|\x1b\\|\x9c|\z)',''
    $Text=$Text -replace '(?:\x1b\[|\x9b)[0-?]*[ -/]*(?:[@-~]|\z)',''
    $Text=$Text -replace '\x1b[ -/]*[@-~]',''
    $Text=$Text -replace '[\r\n\t\p{Zl}\p{Zp}]+',' '
    # Keep emoji joiners inside text elements. Strip bidi controls and soft hyphens.
    $Text -replace '[\p{Cc}\p{Cf}-[\u200d]]',''
}

function Get-PFCells {
    param([string]$Text)
    if ($Text -notmatch '[^\x20-\x7e\u2500-\u257f\u25a0-\u25ff\ue000-\uf8ff]') { return $Text.Length }
    $cells=0
    $parts=[Globalization.StringInfo]::GetTextElementEnumerator($Text)
    while ($parts.MoveNext()) {
        $element=$parts.GetTextElement()
        if ($element -match '^[\p{Mn}\p{Me}\p{Cf}]') { continue }
        $code=[char]::ConvertToUtf32($element,0)
        if ($code -ge 0x1f000 -or $element -match '^[\u1100-\u115f\u2329\u232a\u26a1\u2e80-\ua4cf\uac00-\ud7a3\uf900-\ufaff\ufe10-\ufe19\ufe30-\ufe6f\uff01-\uff60\uffe0-\uffe6]|\ufe0f') { $cells++ }
        $cells++
    }
    $cells
}

function Format-PFLines {
    param([string]$Text,[int]$Width=80,[string]$Prefix='',[string]$Continuation='')
    $Text=ConvertTo-PFVisibleText $Text
    if ((Get-PFCells ($Prefix+$Text)) -le $Width) { return $Prefix+$Text }
    if ((Get-PFCells $Continuation) -gt $Width-2) { $Continuation='' }
    $line=$Prefix
    $used=Get-PFCells $line
    $start=$used
    foreach ($token in [regex]::Matches($Text,'( *)([◆●○◷·?] +\S+|[0-9][0-9.,]* +(?:[KMGTPE]iB|B|guests?|running|stopped|templates?|other|unknown)\b|\S+)')) {
        $word=$token.Groups[2].Value
        $spaces=$token.Groups[1].Value
        $size=Get-PFCells $word
        if ($used -gt $start -and $used+$spaces.Length+$size -gt $Width) {
            $line
            $line=$Continuation
            $start=$used=Get-PFCells $line
        }
        if ($used -gt $start) { $line+=$spaces; $used+=$spaces.Length }
        if ($used+$size -le $Width) { $line+=$word; $used+=$size; continue }
        $parts=[Globalization.StringInfo]::GetTextElementEnumerator($word)
        while ($parts.MoveNext()) {
            $part=$parts.GetTextElement()
            $n=Get-PFCells $part
            if ($used+$n -gt $Width) { $line; $line=$Continuation; $used=Get-PFCells $line }
            $line+=$part
            $used+=$n
        }
    }
    $line
}

function Get-PFInk {
    param([string]$Color,$View)
    if ($View.Light) {
        switch ($Color) {
            'Cyan'   { return 'DarkCyan' }
            'Yellow' { return 'DarkYellow' }
            'Green'  { return 'DarkGreen' }
            'Red'    { return 'DarkRed' }
        }
    }
    $Color
}

function Write-PFLine {
    param([string]$Text,[string]$Color,$View=(Get-PFView),[string]$Prefix='',[string]$Continuation='')
    foreach ($line in Format-PFLines $Text $View.Width $Prefix $Continuation) {
        if ($View.Color) { Write-PFRun $line $Color $View } else { Write-Host $line }
    }
}


# Choose a palette only for interactive text. Calculations, wrapping and the
# plain branch always see the original visible characters, never ANSI bytes.
function Write-PFRun {
    param([string]$Text,[string]$Role,$View,[switch]$NoNewline)
    if (!$View.Color -or !$Role) { Write-Host $Text -NoNewline:$NoNewline; return }
    if (!$script:PFRolePalette) {
        # Dark RGB, basic console, light console
        $script:PFRolePalette=@{
            Command   = @(0x65E298,'Green','DarkGreen')
            Heading   = @(0x84BAFF,'Blue','DarkBlue')
            Example   = @(0x6CE3E7,'Cyan','DarkCyan')
            Body      = @(0xD4D9DE,'Gray','Black')
            Warning   = @(0xFFCA77,'Yellow','DarkYellow')
            Danger    = @(0xFF6371,'Red','DarkRed')
            Brand     = @(0x74E5C3,'Cyan','DarkCyan')
            Title     = @(0xFFFFFF,'White','Black')
            Secondary = @(0xA4B1BE,'DarkGray','DarkGray')
            Platform  = @(0x9AABB9,'Gray','DarkGray')
            Connector = @(0x788591,'DarkGray','DarkGray')
            TitleRule = @(0x47535C,'DarkGray','DarkGray')
            ColumnRule= @(0x313B43,'DarkGray','DarkGray')
            FooterRule= @(0x3B464F,'DarkGray','DarkGray')
            Divider   = @(0x2D383F,'DarkGray','DarkGray')
        }
    }
    $ink=$script:PFRolePalette[$Role]
    if ($ink -and $View.TrueColor -and !$View.Light) {
        Write-Host ($PSStyle.Foreground.FromRgb($ink[0])+$Text+$PSStyle.Reset) -NoNewline:$NoNewline
    } else {
        $color=if ($ink) { $ink[1+[int]$View.Light] } else { Get-PFInk $Role $View }
        Write-Host $Text -ForegroundColor $color -NoNewline:$NoNewline
    }
}

function Write-PFRule {
    param($View,[string]$Role='TitleRule')
    $glyph=if ($View.Box) { '─' } else { '-' }
    Write-PFRun ($glyph*$View.Width) $Role $View
}

function Write-PFHeading {
    param([string]$Path,$View,[string]$Platform)
    $pathText=ConvertTo-PFVisibleText $Path
    $platformText=ConvertTo-PFVisibleText $Platform
    if ($platformText -eq 'windows') { $platformText='Windows' }
    if ($platformText -eq 'linux') { $platformText='Linux' }
    $gap=$View.Width-(Get-PFCells $pathText)-(Get-PFCells $platformText)
    if (!$platformText -or $gap -lt 2) {
        Write-PFLine $pathText Heading $View
        if ($platformText) { Write-PFLine $platformText Platform $View }
    } elseif (!$View.Color) { Write-Host ($pathText+(' '*$gap)+$platformText) }
    else {
        $segments=$pathText -split ' / '
        for ($i=0;$i -lt $segments.Count;$i++) {
            if ($i) { Write-PFRun ' / ' Connector $View -NoNewline }
            $role=if (!$i) { 'Brand' } else { 'Title' }
            Write-PFRun $segments[$i] $role $View -NoNewline
        }
        Write-PFRun ((' '*$gap)+$platformText) Platform $View
    }
    Write-PFRule $View
}

# A short label and prose with a hanging indent. Stack when either column
# would leave too little space for a useful description.
function Write-PFPair {
    param([string]$Label,[string]$Text,[int]$Column,$View,[string]$Role='Command',[string]$ValueRole='Body')
    $left=ConvertTo-PFVisibleText $Label
    $n=Get-PFCells $left
    if ($n -gt $Column -or $View.Width -lt $Column+28) {
        Write-PFLine $left $Role $View '  ' '    '
        Write-PFLine $Text $ValueRole $View '    ' '    '
        return
    }
    $prefix='  '+$left+(' '*($Column+2-$n))
    $first=$true
    foreach ($part in Format-PFLines $Text $View.Width $prefix (' '*($Column+4))) {
        if ($first -and $View.Color) {
            Write-PFRun $prefix $Role $View -NoNewline
            Write-PFRun $part.Substring($prefix.Length) $ValueRole $View
        } else { Write-PFRun $part $ValueRole $View }
        $first=$false
    }
}

function Write-PFInstruction {
    param([string]$Text,$View,[string]$Role='Body')
    foreach ($part in Format-PFLines $Text $View.Width '  ' '  ') {
        if (!$View.Color) { Write-Host $part; continue }
        $start=0
        foreach ($match in [regex]::Matches($part,'\b(?:Ctrl\+O|Enter|Esc|exit|fzf)\b')) {
            Write-PFRun $part.Substring($start,$match.Index-$start) $Role $View -NoNewline
            Write-PFRun $match.Value Example $View -NoNewline
            $start=$match.Index+$match.Length
        }
        Write-PFRun $part.Substring($start) $Role $View
    }
}

function Write-PFField {
    param([string]$Label,[string]$Value,[string]$Color,$View=(Get-PFView),[int]$Column=13)
    $labelText=ConvertTo-PFVisibleText $Label
    $valueText=ConvertTo-PFVisibleText $Value
    $left='  '+$labelText+(' '*[math]::Max(1,$Column+1-(Get-PFCells $labelText)))
    if ((Get-PFCells ($left+$valueText)) -gt $View.Width) {
        Write-PFLine $labelText DarkGray $View '  ' '  '
        Write-PFLine $valueText $Color $View '    ' '    '
        return
    }
    if (!$View.Color) { Write-Host ($left+$valueText); return }
    Write-PFRun $left Secondary $View -NoNewline
    Write-PFRun $valueText $Color $View
}

# Each row is a string array. A narrow record uses its first field as a heading.
# When requested, pair neighbouring measures only if the whole group fits.
function Write-PFTable {
    param([string[]]$Headers,[object[]]$Rows,[int[]]$Numeric=@(),$View=(Get-PFView),
        [int]$HeadingFields=1,[switch]$Pairs,[switch]$LabelHeading)
    if (!$Rows.Count) { return }
    $sizes=@(foreach ($title in $Headers) { Get-PFCells $title })
    $data=@(foreach ($row in $Rows) {
        if ($row.Count -ne $Headers.Count) { throw 'Table row does not match its headings.' }
        $fields=for ($i=0;$i -lt $Headers.Count;$i++) {
            $text=ConvertTo-PFVisibleText $row[$i]
            if ([string]::IsNullOrWhiteSpace($text)) { $text='Unknown' }
            $sizes[$i]=[math]::Max($sizes[$i],(Get-PFCells $text))
            $text
        }
        ,$fields
    })
    if (($sizes | Measure-Object -Sum).Sum+2*$Headers.Count -le $View.Width) {
        foreach ($row in (,$Headers)+$data) {
            $cells=for ($i=0;$i -lt $Headers.Count;$i++) {
                $pad=' '*($sizes[$i]-(Get-PFCells $row[$i]))
                if ($Numeric -contains $i) { $pad+$row[$i] } else { $row[$i]+$pad }
            }
            $ink=if ([object]::ReferenceEquals($row,$Headers)) { 'DarkGray' }
            Write-PFLine ('  '+($cells -join '  ')).TrimEnd() $ink $View
        }
        return
    }
    $last=$Headers.Count-1
    $column=($Headers[$HeadingFields..$last] | ForEach-Object { Get-PFCells $_ } | Measure-Object -Maximum).Maximum
    $gap=[math]::Max(12,($sizes[$HeadingFields..$last] | Measure-Object -Maximum).Maximum)
    $first=$true
    foreach ($row in $data) {
        if (!$first) { Write-Host '' }
        $first=$false
        $head=$row[0..($HeadingFields-1)] -join $View.Separator
        if ($LabelHeading) { $head=$Headers[0]+'  '+$head }
        Write-PFLine $head Cyan $View '' '  '
        for ($i=$HeadingFields;$i -le $last;$i++) {
            if ($Pairs -and $i -lt $last -and 2*($column+$gap)+9 -le $View.Width) {
                $line='  '+$Headers[$i].PadRight($column+2)+$row[$i].PadRight($gap)+'   '+$Headers[$i+1].PadRight($column+2)+$row[$i+1]
                Write-PFLine $line '' $View
                $i++
            } else { Write-PFField $Headers[$i] $row[$i] '' $View ($column+1) }
        }
    }
}

function Write-PFNativePreview {
    param([string]$Command)
    Write-PFLine $Command DarkGray (Get-PFView) '  ' '    '
}

function ConvertTo-PFByteCount {
    param($Value)
    if ($null -eq $Value -or $Value -is [array]) { return }
    $count=0L
    # PowerShell can retain literal spelling such as 1GB on a numeric argument.
    $text=[Convert]::ToString($Value.PSObject.BaseObject,[cultureinfo]::InvariantCulture)
    if ([long]::TryParse($text,[Globalization.NumberStyles]::None,[cultureinfo]::InvariantCulture,[ref]$count)) { $count }
}

function Format-PFCapacity {
    param($Bytes,[int]$Precision=1,[switch]$Fixed,[switch]$WholeSmall)
    $Bytes=ConvertTo-PFByteCount $Bytes
    if ($null -eq $Bytes) { return 'Unknown' }
    $units='B','KiB','MiB','GiB','TiB','PiB'
    $size=[decimal]$Bytes
    $index=0
    while ($size -ge 1024 -and $index -lt 5) { $size/=1024D; $index++ }
    if (!$index -or ($WholeSmall -and $index -lt 3) -or (!$Fixed -and $size%1 -eq 0)) { $Precision=0 }
    $number=[math]::Round($size,$Precision,[MidpointRounding]::ToEven)
    $number.ToString("F$Precision",[cultureinfo]::InvariantCulture)+' '+$units[$index]
}

function Format-PFUsedPercent {
    param($Used,$Total)
    $Used=ConvertTo-PFByteCount $Used
    $Total=ConvertTo-PFByteCount $Total
    if ($null -eq $Used -or !$Total -or $Used -gt $Total) { return 'Unknown' }
    if ($Used -eq 0) { return '0%' }
    $percent=[decimal]$Used*100D/[decimal]$Total
    if ($percent -lt 0.01D) { return '<0.01%' }
    $digits=if ($percent -lt 1) { 2 } else { 1 }
    [math]::Round($percent,$digits,[MidpointRounding]::AwayFromZero).ToString("F$digits",[cultureinfo]::InvariantCulture)+'%'
}
