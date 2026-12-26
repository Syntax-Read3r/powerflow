# Domain: Core | File: powerflow.ps1
# Purpose: One dispatcher, help vocabulary and completer for both PowerFlow names.
# Depends: flags.ps1, version.ps1, whats-new.ps1, registry.ps1 and the update adapter.

function Get-PFShortForms {
    @(
        'update', '-u', '--update', 'new', 'check', 'version', '-v',
        'status', 'help', '-h', 'find', 'reminders', 'recovery'
    )
}

function Show-PFShortHelp {
    $name=$script:PFShortNames[0]
    foreach ($spelling in $script:PFShortNames) {
        Write-Host "  $spelling update   $spelling -u   $spelling --update   $spelling -v   $spelling -h" -ForegroundColor Cyan
    }
    Write-Host '  Add --yes only to approve installation. The legacy powerflow-update command still works.'
    Write-Host "  $name check           Check without installing"
    Write-Host "  $name new [version]   Replay your last upgrade or read one release offline"
    Write-Host "  $name version (-v)    Loaded version       $name status      Installation details"
    Write-Host "  $name help [topic]    Manual (-h)          $name find        Search commands"
    Write-Host "  $name reminders       Update preferences   $name recovery    Recovery menu"
}

function Show-PFOverview {
    $name=$script:PFShortNames[0]
    $platform=if ($script:PowerFlowOS -eq 'linux') { 'Linux' } else { 'Windows' }
    Write-PFNoticeLine "PowerFlow  ·  v$script:POWERFLOW_VERSION  ·  $platform" -Color Green
    foreach ($pair in @(
        @('-u','Update','new','What changed'),
        @('check','Check for updates','status','Installation details'),
        @('-v','Version','find','Search commands'),
        @('-h','Manual','recovery','Recovery options')
    )) {
        $left="$name $($pair[0])"
        $right="$name $($pair[2])"
        $leftText='  '+$left.PadRight($name.Length+9)
        $rightText=$right.PadRight($name.Length+11)
        if ($leftText.Length+20+$rightText.Length+$pair[3].Length -le (Get-PFNoticeWidth)) {
            Write-PFNoticeLine $leftText -Color Cyan -NoNewline
            Write-PFNoticeLine ($pair[1].PadRight(20)) -NoNewline
            Write-PFNoticeLine $rightText -Color Cyan -NoNewline
            Write-PFNoticeLine $pair[3]
        }
        else {
            Write-PFNoticeExample $left $pair[1] ($name.Length+8)
            Write-PFNoticeExample $right $pair[3] ($name.Length+8)
        }
    }
}

function Invoke-PowerFlowCommand {
    $name=$script:PFShortNames[0]
    $piped=$MyInvocation.ExpectingInput -or $MyInvocation.PipelineLength -gt 1
    foreach ($item in $args) {
        if ($null -eq $item -or $item -is [array]) { Write-PFFailure 'Supply one argument at a time.'; return }
    }
    $request=Split-PFEducateFlag -Argv $args -Command $name
    $tokens=$request.Argv
    if (!$tokens.Count) { Show-PFOverview; return }
    $action=$tokens[0]
    $usage="Run $name help $name for available commands."
    if ($action -isnot [string] -or $action -notin (Get-PFShortForms) -or $action -match '\p{C}') {
        Write-PFFailure 'Unknown PowerFlow command or option.' -Hint $usage
        return
    }
    if ($action -in 'update','--update','-u') {
        $tail=@()
        if ($tokens.Count -gt 1) { $tail=$tokens[1..($tokens.Count-1)] }
        if ($request.Educate) { $tail+='--educate' }
        Invoke-PFUpdateRequest -Argv $tail -Command $name -Piped:$piped
        return
    }
    if ($tokens.Count -gt 1 -and ($action -notin 'new','help','-h' -or $tokens.Count -ne 2 -or
        "$($tokens[1])" -notmatch '\A(?:~|\.\.|[\p{L}\p{N}][\p{L}\p{N} ._/-]*)\z')) {
        Write-PFFailure 'Unexpected PowerFlow argument.' -Hint $usage
        return
    }
    $value=[string]$tokens[1]
    if ($action -in 'reminders','recovery' -and !(Test-PFUpdateInteractive -Piped:$piped)) {
        Write-PFWarning "Open an interactive terminal to run $name $action."
        return
    }
    switch ($action) {
        'new'       { Show-PFWhatsNew -Version $value }
        'check'     { Invoke-PFUpdateFlow -Mode Check }
        'status'    { Get-PowerFlowVersion }
        'version'   { powerflow-version }
        '-v'        { powerflow-version }
        'find'      { if (Test-PFUpdateInteractive -Piped:$piped) { pwsh-h -a } else { pwsh-h } }
        'reminders' { pwsh-reminders }
        'recovery'  { pwsh-recovery }
        default     { if ($value) { pwsh-h $value } else { pwsh-h } }
    }
}

# Do not shadow a user's function, alias, cmdlet or installed application.
$script:PFShortNames=@(foreach ($spelling in 'pfw','powerflow') {
    $existing=Get-Command $spelling -ErrorAction SilentlyContinue
    if (!$existing) { Set-Alias -Name $spelling -Value Invoke-PowerFlowCommand }
    elseif ($existing.CommandType -ne 'Alias' -or $existing.Definition -cne 'Invoke-PowerFlowCommand') { continue }
    $spelling
})
$shortEntry=@{Section='⚙️ CONFIGURATION & SETTINGS'; Synopsis='Update PowerFlow, check versions and replay changes offline'}
if ($script:PFShortNames.Count) {
    $prefix=$script:PFShortNames[0]
    $shortEntry.Example="$prefix update · $prefix -u · $prefix --update · $prefix new · $prefix help $prefix"
    if ($script:PFShortNames.Count -eq 2) { Register-PFCommand -Name 'pfw' -Aliases @('powerflow') @shortEntry }
    elseif ($prefix -eq 'pfw') { Register-PFCommand -Name 'pfw' @shortEntry }
    else { Register-PFCommand -Name 'powerflow' @shortEntry }

    Register-ArgumentCompleter -Native -CommandName $script:PFShortNames -ScriptBlock {
        param($wordToComplete,$commandAst,$cursorPosition)
        $parts=@(foreach ($element in $commandAst.CommandElements | Select-Object -Skip 1) {
            if ($element.Extent.EndOffset -le $cursorPosition-$wordToComplete.Length) { $element.Extent.Text }
        })
        $choices=if (!$parts.Count) { Get-PFShortForms }
        elseif ($parts.Count -eq 1) {
            switch ($parts[0]) {
                { $_ -in 'update','--update','-u' } { '--yes' }
                'new'  {
                    foreach ($release in Get-PFReleaseCatalogue) {
                        if ($wordToComplete -like 'v*') { "v$($release.version)" } else { $release.version }
                    }
                }
                'help' { foreach ($entry in Get-PFCommandRegistry) { $entry.Name; $entry.Aliases } }
            }
        }
        $choices | Where-Object { $_ -and $_.StartsWith($wordToComplete,[StringComparison]::OrdinalIgnoreCase) }
    }
}
function Show-PFShortNameWarning {
    if ($script:PFShortNames.Count -eq 2) { return }
    $fallback=if ($script:PFShortNames.Count) { "$($script:PFShortNames[0]) update" } else { 'powerflow-update' }
    Write-PFWarning "A PowerFlow shortcut is already in use. Existing commands were kept. Use $fallback."
}
