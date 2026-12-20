# Domain: Proxmox | File: id-catalog.ps1
# Purpose: One grammar for private VMID planning, the offline reference and completion.
# Functions: Get-PmxIdCatalog, ConvertFrom-PmxIdArguments, Get-PmxIdCompletion, Invoke-PmxIdCommand
# Depends: shared.ps1, id-model.ps1, id-read.ps1, id-change.ps1

function Get-PmxIdCatalog {
    $forms = @(
        @('read','','List ranges, counts and ungrouped records in numerical order.',"pmx id --register 'Example lab'"),
        @('read','number','Look up an ID, its range, recorded use, holds and planned moves.','pmx id 4101'),
        @('read','range','List an inclusive interval, intersecting ranges and gaps.','pmx id 4100-4199 --live'),
        @('read','project','Show a project or group, its ranges and any exceptions.','pmx id Web/Example --live --json'),
        @('add','','Walk through adding a range, guest or hold. Confirm before saving.','pmx id add'),
        @('add','range','Start a range entry with the bounds and project filled in.','pmx id add 4100-4199 Web/Example'),
        @('add','number','Start a VM, container or template entry with its ID and name.','pmx id add 4101 example-api'),
        @('edit','number','Review a record, mark it assigned or release a hold.','pmx id edit 4101'),
        @('edit','range','Review a range and see which records a change would affect.','pmx id edit 4100-4199'),
        @('remove','number','Remove one local record after confirmation. The guest stays intact.','pmx id remove 4102'),
        @('remove','range','Remove an exact local range after confirmation. Keep its guest records.','pmx id remove 4100-4199'),
        @('next','project','Check live inventory for a candidate in an active range. No reservation.','pmx id next Web/Example --json'),
        @('export','file','Save a private JSON backup to the specified file.',"pmx id export './Example lab.json'"),
        @('import','file','Preview a backup and confirm before restoring local records.',"pmx id import './Example lab.json'")
    )
    foreach ($form in $forms) {
        $action,$subject,$purpose,$example = $form
        $syntax = 'pmx id'
        if ($action -ne 'read') { $syntax += " $action" }
        if ($subject) {
            $syntax += $(if ($subject -eq 'range') { ' <first>-<last>' } else { " <$subject>" })
            if ($action -eq 'add') { $syntax += $(if ($subject -eq 'range') { ' <project>' } else { ' <name>' }) }
        }
        $flags = @('--register')
        $read = $action -in 'read','next'
        $native = 'Local only'
        $options = ''
        if ($read) {
            if ($action -eq 'read') {
                $flags += '--live'
                $options += ' [--live]'
                $native += ' unless --live. '
            } else { $native = '' }
            $flags += @('--json','-j','--table','-t')
            $options += ' [--json|-j|--table|-t]'
            $native += 'pvesh get /cluster/status, /pools and /cluster/resources --type vm'
            if ($action -eq 'next') { $native += ' · pvesh get /cluster/nextid --vmid <number>' }
        }
        $effect = switch ($action) {
            read { 'Local only by default. --live reads Proxmox without saving results.' }
            next { 'Read only. Check retained backups before reuse. No reservation made.' }
            export { 'Local only. Writes a new private file after confirmation.' }
            import { 'Local only. Replaces the selected register after review and confirmation.' }
            default { 'Local only. Review and confirm before changing this register.' }
        }
        [pscustomobject]@{Id=$syntax.Substring(4);Action=$action;Subject=$subject;Flags=$flags
            Syntax="$syntax$options [--register <name>]";Purpose=$purpose;Example=$example;Native=$native
            Safety=$effect;Change=(!$read)}
    }
}

function Get-PmxIdInterval {
    param([string]$Value)
    if ($Value -cnotmatch '\A([0-9]+)-([0-9]+)\z') { return }
    $lo,$hi=$Matches[1],$Matches[2]
    if ((Test-PmxVmId $lo) -and (Test-PmxVmId $hi) -and [int]$lo -le [int]$hi) {
        [pscustomobject]@{First=[int]$lo;Last=[int]$hi}
    }
}

function ConvertFrom-PmxIdArguments {
    param([object[]]$Arguments)
    $catalog = @(Get-PmxIdCatalog)
    if ($Arguments -contains '--') { return }
    $tokens = @(foreach ($token in $Arguments) {
        switch -CaseSensitive ($token) { '-j' { '--json' } '-t' { '--table' } default { $token } }
    })
    $parsed = ConvertFrom-PmxArguments -Arguments $tokens -ValueOptions @{register='Register'} `
        -SwitchOptions @{live='Live';json='Json';table='Table'} -MaxPositionals 3
    $opt=$parsed.Options
    if (!$parsed.Success -or ($opt.Json -and $opt.Table) -or
        ($opt.Register -and !(Test-PmxIdLabel $opt.Register))) { return }
    $parts = @($parsed.Positionals)
    $action = 'read'
    if ($parts.Count -and $parts[0] -in ($catalog.Action | Where-Object { $_ -ne 'read' })) {
        $action=$parts[0].ToLowerInvariant()
        $parts=@($parts | Select-Object -Skip 1)
    }
    $subject=''
    $value=$parts[0]
    $range=$null
    if ($parts.Count) {
        if ($action -in 'import','export') { $subject='file' }
        elseif (Test-PmxVmId $value) { $subject='number' }
        elseif ($range=Get-PmxIdInterval $value) { $subject='range' }
        elseif (Test-PmxIdProject $value) { $subject='project' }
        else { return }
    }
    $route=$catalog | Where-Object { $_.Action -eq $action -and $_.Subject -eq $subject }
    if (!$route) { return }
    $count = if (!$subject) { 0 } elseif ($action -eq 'add') { 2 } else { 1 }
    if ($parts.Count -ne $count -or ($subject -eq 'file' -and [string]::IsNullOrWhiteSpace($value))) { return }
    if ($count -eq 2 -and (($subject -eq 'number' -and !(Test-PmxGuestName $parts[1])) -or
        ($subject -eq 'range' -and !(Test-PmxIdProject $parts[1])))) { return }
    foreach ($option in $opt.Keys) {
        if ("--$option" -notin $route.Flags) { return }
    }
    [pscustomobject]@{Route=$route;Action=$action;Subject=$subject;Value=$value;Range=$range;Label=$parts[1];Options=$opt}
}

function Get-PmxIdCompletion {
    param($Word,$Parts)
    $catalog=@(Get-PmxIdCatalog)
    $names = @($catalog.Action | Where-Object { $_ -ne 'read' } | Sort-Object -Unique)
    $positional=@(for ($j=0;$j -lt $Parts.Count;$j++) {
        if ($Parts[$j] -eq '--register') { $j++; continue }
        if (!$Parts[$j].StartsWith('-')) { $Parts[$j] }
    })
    $choices = if ($Word -like '-*') {
        $action=if ($positional[0] -in $names) { $positional[0] } else { 'read' }
        ($catalog | Where-Object Action -eq $action).Flags | Sort-Object -Unique
        '--help'
    } elseif ($positional.Count -eq 0 -or $positional[0] -eq 'next' -or $Parts[-1] -eq '--register') {
        if (!$positional.Count -and $Parts[-1] -ne '--register') { $names }
        try {
            $available=@(Get-PmxIdRegisters)
            if ($Parts[-1] -eq '--register') { $available.Data.displayName }
            else {
                $i=[array]::IndexOf($Parts,'--register')
                if ($i -ge 0) { $available=@($available | Where-Object { $_.Data.displayName -eq $Parts[$i+1] }) }
                if ($available.Count -eq 1) { Get-PmxIdProjects $available[0].Data }
            }
        } catch { }
    }
    foreach ($choice in $choices) {
        if ($choice -and $choice.StartsWith($Word,[StringComparison]::OrdinalIgnoreCase)) {
            if ($choice -match '\s') { "'$($choice.Replace("'","''"))'" } else { $choice }
        }
    }
}

function Invoke-PmxIdCommand {
    param([object[]]$Arguments,[switch]$Piped)
    if ($Arguments[0] -eq 'help') { Write-Host 'Use pmx help'; return }
    $request=ConvertFrom-PmxIdArguments $Arguments
    if (!$request) {
        $hint='Check the ID, project and options. Use pmx help'
        if ($Arguments -contains '--json' -or $Arguments -contains '-j') {
            Write-PmxJson ([ordered]@{schemaVersion=1;result='invalid';message=$hint;choices=@();ranges=@();rows=@();candidate=$null})
        } else { Write-Host $hint -ForegroundColor Yellow }
        return
    }
    if ($request.Route.Change) {
        if ($Piped -or !(Test-PmxRegisterTerminal)) { Write-Host 'Use an interactive terminal for local register changes.'; return }
        try { Invoke-PmxIdChange $request } catch { Write-PmxIdFailure $_ }
    } else {
        $request | Add-Member -NotePropertyName Piped -NotePropertyValue $Piped.IsPresent
        Show-PmxIdView $request
    }
}
