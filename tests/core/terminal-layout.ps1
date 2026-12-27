# Deterministic terminal fixtures. No real terminal, guest, host or dependency required.
$ErrorActionPreference='Stop'
$root=(Resolve-Path "$PSScriptRoot/../..").Path
. "$root/components/shared/terminal.ps1"
function Assert-Layout($Ok,[string]$Reason) { if (!$Ok) { throw $Reason } }
$source="ab`e[31mc`e[0m`e]52;c;hidden`ad`e]8;;https://example.invalid`e\e`e]8;;`e\`n`u{202E}z`e]unterminated"
Assert-Layout ((ConvertTo-PFVisibleText $source) -ceq 'abcde z') 'Strip OSC BEL/ST, CSI, bidi and line injection'
Assert-Layout ((ConvertTo-PFVisibleText "a`u{009b}31mA`e[31") -ceq 'aA') 'C1 and incomplete CSI'
Assert-Layout ((Get-PFCells "e`u{301}界👩‍💻") -eq 5) 'Text elements or wide cells counted incorrectly'
Assert-Layout ((Get-PFView -Capabilities @{Width=0}).Width -eq 80) 'Missing width fallback'
foreach ($digits in 0..5) {
    $bytes=[long][math]::Pow(1024,$digits)
    $unit=('B','KiB','MiB','GiB','TiB','PiB')[$digits]
    Assert-Layout ((Format-PFCapacity $bytes) -ceq "1 $unit") "Unit $unit"
    if ($digits) { Assert-Layout ((Format-PFCapacity ($bytes-1)) -notlike "* $unit") "Boundary $unit" }
}
foreach ($case in @(@(1,1048576,'<0.01%'),@(1,10000,'0.01%'),@(1,100,'1.0%'),@(12,64,'18.8%'),@(0,1,'0%'),
    @(0,0,'Unknown'),@(-1,100,'Unknown'),@(50,49,'Unknown'),@($null,100,'Unknown'))) {
    Assert-Layout ((Format-PFUsedPercent $case[0] $case[1]) -ceq $case[2]) "Ratio $case"
}
foreach ($invalid in 'bad','9223372036854775808',@('123'),$false) {
    Assert-Layout ((Format-PFCapacity $invalid) -ceq 'Unknown' -and (Format-PFUsedPercent 1 $invalid) -ceq 'Unknown') 'Invalid byte count'
}
foreach ($light in $true,$false) {
    $view=Get-PFView -Capabilities @{Width=40;Color=$true;Light=$light}
    $sample=Write-PFLine 'Storage' Cyan $view 6>&1
    $expected=if ($light) { 'DarkCyan' } else { 'Cyan' }
    Assert-Layout (("$sample" -ceq 'Storage') -and $sample.MessageData.ForegroundColor -eq $expected) 'Title contrast'
}
# Compare the visible characters across colour capabilities including wrapping.
function Get-RenderedText($Lines) {
    $parts=foreach ($item in $Lines) {
        "$item"
        if (!$item.MessageData.NoNewLine) { "`n" }
    }
    ($parts -join '') -replace '\x1b\[[0-9;]*m',''
}
foreach ($cells in 40,60,80,120) {
    foreach ($format in 'plain','dark','light','basic') {
        $v=Get-PFView -Capabilities @{Width=$cells;Color=$format -ne 'plain';TrueColor=$format -in 'dark','light';Light=$format -eq 'light';Box=$true}
        $runs=@(& {
            Write-PFHeading 'PowerFlow / Proxmox / VM console' $v 'linux'
            Write-PFPair 'pmx console --check' ('Read the current serial socket state. ' + ("東京e`u{301}" * 8)) 28 $v
            Write-PFInstruction 'fzf Enter Esc exit Ctrl+O' $v
            Write-PFInstruction 'Press Ctrl+O without typing into the guest.' $v Warning
        } 6>&1)
        $visible=Get-RenderedText $runs
        if ($format -eq 'plain') { $plain=$visible }
        if ($format -eq 'dark') {
            foreach ($rgb in '101;226;152','116;229;195','255;202;119','108;227;231') {
                Assert-Layout (($runs -join '').Contains("`e[38;2;${rgb}m")) "Missing RGB $rgb"
            }
        } else { Assert-Layout (($runs -join '') -notmatch '\x1b') "Leaked RGB in $format" }
        Assert-Layout ($visible -ceq $plain -and $visible.Contains('fzf Enter Esc exit Ctrl+O')) "Lost text in $format"
        foreach ($line in $visible.Split("`n")) { Assert-Layout ((Get-PFCells $line) -le $cells) "Overflow $format $cells" }
    }
}

$prior=[cultureinfo]::CurrentCulture
try {
    [cultureinfo]::CurrentCulture=[cultureinfo]'fr-FR'
    Assert-Layout ((Format-PFCapacity (1.5GB)) -ceq '1.5 GiB' -and (Format-PFUsedPercent 1 4) -ceq '25.0%') 'Culture leaked into arithmetic'
} finally { [cultureinfo]::CurrentCulture=$prior }

$defaultInk=(Write-Host 'plain' 6>&1).MessageData.ForegroundColor
foreach ($width in 40,60,80,120) {
    foreach ($paint in $true,$false) {
        $view=Get-PFView -Capabilities @{Width=$width;Color=$paint;Unicode=$paint}
        $target=("界e`u{301}"*48)+'-tail'
        $parts=@(Format-PFLines $target $width '|-- ' '|   ')
        Assert-Layout ((($parts | ForEach-Object { $_.Substring(4) }) -join '') -ceq $target) 'Branch or name lost'
        $table=@(Write-PFTable @('Name','Size','Status') @(@($target,'32.50 GiB','Configured'),@(($target+'2'),'0 B','Pending')) @(1) $view 6>&1)
        foreach ($item in @($parts)+$table) {
            Assert-Layout ((Get-PFCells "$item") -le $width -and "$item" -notmatch '^\p{M}') "Overflow or broken text element [$item]"
            if (!$paint -and $item -is [Management.Automation.InformationRecord]) {
                Assert-Layout ($defaultInk -eq $item.MessageData.ForegroundColor) 'Requested colour in plain text'
            }
        }
        Assert-Layout (($table -join '') -match 'tail2' -and ($table -join '') -match '32.50 GiB') 'Lost target or units'
        $line=(Write-PFField 'Capacity test' 'blocked' '' $view 6>&1) -join ''
        Assert-Layout ($line -match 'Capacity test +blocked') 'Long label has no gap'
    }
}
. "$root/platform/common/powerflow-update.ps1"
$oldTerm=$env:TERM
$oldNoColor=$env:NO_COLOR
try {
    $env:TERM='dumb'
    $caps=Get-PFView
    Assert-Layout (!$caps.Unicode -and !$caps.Color -and !$caps.Box) 'Dumb terminal'
    $env:TERM='xterm-256color'
    $env:NO_COLOR='1'
    Assert-Layout (!(Get-PFView).Color) 'NO_COLOR'
} finally { $env:TERM=$oldTerm; $env:NO_COLOR=$oldNoColor }
Write-Host 'PASS  Terminal controls, graphemes, widths, labels, locale and capacity boundaries'
