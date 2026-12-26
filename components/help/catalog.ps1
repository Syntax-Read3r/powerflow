# Domain: Help | File: catalog.ps1
# Purpose: Project owner metadata into passive action records on first use.
# Functions: New-PFHelpAction, Get-PFHelpBrowserRows, Get-PFHelpMatch
# Depends: registry.ps1 and loaded family catalogues

function New-PFHelpAction {
    param([string]$Name,[string]$Synopsis,[string]$Syntax,[string[]]$Aliases=@(),[string]$Note,
        [string[]]$Hints=@(),[string]$Example,[string]$Section,[string]$Platform='Both',[string]$Id)
    if (!$Id) { $Id=$Name }
    if (!$Syntax) { $Syntax=$Name }
    [pscustomobject]@{Id=$Id;Name=$Name;Synopsis=$Synopsis;Syntax=$Syntax;Aliases=$Aliases;Hints=$Hints
        Section=$Section;Platform=$Platform;Note=$Note;Example=$Example;Search=(@($Name,$Syntax)+$Aliases+$Hints -join ' ')}
}

function Get-PFHelpBrowserRows {
    if ($script:PFActionCache) { return $script:PFActionCache }
    $base=@(Get-PFCommandRegistry)
    $names=@($script:PFShortNames)
    $preferred=@{}
    $expanded=[Collections.Generic.List[object]]::new()
    if ($names.Count -and $names[0] -in $base.Name) {
        $prefix=$names[0]
        $root=New-PFHelpAction $prefix 'Manage PowerFlow and browse commands' -Section 'PowerFlow' -Aliases @($names | Select-Object -Skip 1)
        $root.Search=(@(foreach ($name in $names) { foreach ($form in Get-PFShortForms) { "$name $form" } }) -join ' ')
        $expanded.Add($root)
        foreach ($item in Get-PFPreferenceActions $prefix) {
            $item.Section='PowerFlow'
            foreach ($old in $item.Hints) { $preferred[$old]=$item.Name }
            if ($names.Count -eq 2) {
                $item.Aliases+=@(@($item.Name)+$item.Aliases | ForEach-Object { $_ -replace '^pfw ','powerflow ' })
            }
            $item.Search+=' '+($item.Aliases -join ' ')
            $expanded.Add($item)
        }
    }
    foreach ($entry in $base) {
        if ($entry.Name -in $names) { continue }
        if ($entry.Name -eq 'yubi') {
            foreach ($item in Get-PFYubiCatalog) {
                $item.Aliases=@($item.Example)
                $expanded.Add($item)
            }
            continue
        }
        if ($preferred.ContainsKey($entry.Name)) {
            $owner=$expanded | Where-Object Name -eq $preferred[$entry.Name] | Select-Object -First 1
            $owner.Hints+=@($entry.Aliases)
            $owner.Search+=' '+($entry.Aliases -join ' ')
            continue
        }
        $row=New-PFHelpAction $entry.Name $entry.Synopsis -Aliases $entry.Aliases -Example $entry.Example -Section $entry.Section -Platform $entry.Platform
        if ($entry.ManualHint) { $row.Note=$entry.ManualHint }
        if ($entry.Name -eq 'srv info') {
            $row.Name=$row.Syntax='srv <name> info'
            $row.Hints=@('srv info')
            $row.Example=''
        }
        if ($entry.Name -eq 'srv') { $row.Example='srv list' }
        if ($entry.Name -eq 'team-room') { $row.Example='team-room list' }
        if ($entry.Name -eq 'next-t') {
            $row.Aliases=@()
            $expanded.Add((New-PFHelpAction 'prev-t' 'Switch to the previous tab or tmux window' -Section $entry.Section))
        }
        $expanded.Add($row)
        if ($entry.Name -eq 'pmx') {
            # guest abbreviates the guest branch, never the dashboard.
            $row.Aliases=@()
            $expanded.Add((New-PFHelpAction 'pmx help' 'Read the full offline Proxmox reference' -Section $entry.Section))
            foreach ($pmx in Get-PmxCommandInventory) {
                $label="pmx $($pmx.Id)"
                if ($pmx.Id -eq 'dashboard') { $row.Synopsis=$pmx.Purpose; $row.Id='pmx:dashboard'; $row.Syntax=$pmx.Syntax; continue }
                if ($pmx.Id -in 'disk test','disk report','disk capacity-test') { $label=$label.Replace('disk ','disk <device|serial> ') }
                $alternate=@(foreach ($a in $pmx.Aliases) { "pmx $a" })
                $hints=@($pmx.Example)
                if ($pmx.Id -eq 'tree') { $hints+='pmx tree --cpu','pmx tree --memory','pmx tree --storage' }
                if ($pmx.Id -like 'guest *' -and 'guest' -in $entry.Aliases) { $alternate+=$pmx.Id }
                $note=(@($pmx.Story)+@($pmx.Safety) -join ' ').Trim()
                $action=New-PFHelpAction $label $pmx.Purpose ($pmx.Syntax -join '  |  ') $alternate $note $hints ($pmx.Example -join '  |  ') $entry.Section -Id "pmx:$($pmx.Id)"
                $action.Syntax=$pmx.Syntax
                $action | Add-Member NoteProperty Group $pmx.Group
                $expanded.Add($action)
            }
        }
    }
    $owners=@{
        dkr='Get-PFContainerHelpActions';pman='Get-PFContainerHelpActions';srv='Get-PFServerHelpActions'
        nav='Get-PFNavHelpActions';github='Get-PFGitHubHelpActions';release='Get-PFReleaseHelpActions'
        'team-room'='Get-PFRoomHelpActions';storage='Get-PFStorageHelpActions';'pc-whoami'='Get-PFHealthHelpActions'
    }
    $byName=@{}
    foreach ($item in $expanded) { $byName[$item.Name]=$item }
    foreach ($entry in $base) {
        $provider=$owners[$entry.Name]
        if (!$provider -or !(Test-Path "Function:$provider")) { continue }
        foreach ($item in & $provider $entry.Name) {
            $item.Section=$entry.Section
            $existing=$byName[$item.Name]
            $byName[$item.Name]=$item
            if ($existing) { [void]$expanded.Remove($existing) }
            $expanded.Add($item)
        }
    }
    if ($script:PowerFlowOS -eq 'windows' -and (Test-Path Function:Get-PFBindingHelpActions)) {
        foreach ($item in Get-PFBindingHelpActions) { $expanded.Add($item) }
    }
    $script:PFActionCache=$expanded.ToArray()
    return $script:PFActionCache
}

function Get-PFHelpMatch {
    param([string]$Topic,$Rows)
    if ($Topic -cmatch '^pmx (?:-t[smc]*|-c|tree)(?: (?:-[smc]+|--(?:cpu|storage|memory|explain|show-native|json|table)|storage|-j|-t))*$') {
        $Topic='pmx tree'
    }
    foreach ($item in $Rows) { if ($item.Name -eq $Topic) { return $item } }
    foreach ($item in $Rows) {
        if ($Topic -in $item.Aliases -or $Topic -in $item.Hints -or $Topic -in $item.Syntax) { return $item }
    }
}
function Get-PFHelpIndex {
    # Keys select help groups. They are not installed commands.
    param($Rows)
    $prefix=$script:PFShortNames | Select-Object -First 1
    $groups=@(
        ,@('PowerFlow',"$prefix",'Updates, settings and recovery',"$prefix new",'PowerFlow|CONFIGURATION')
        ,@('Servers & containers','pmx','Proxmox hosts, VMs and pools','pmx tree','PROXMOX')
        ,@('Servers & containers','srv','Saved SSH connections','srv list','SSH SERVERS')
        ,@('Servers & containers','yubi','YubiKey setup and SSH keys','yubi status','YubiKey')
        ,@('Servers & containers','dkr','Docker containers','dkr inspect demo','^dkr')
        ,@('Servers & containers','pman','Podman containers','pman stores','^pman')
        ,@('Files & system','nav','Navigation and bookmarks','nav roots','NAVIGATION')
        ,@('Files & system','file-ops','List, copy and move files','ls --tree','FILE OPERATIONS')
        ,@('Files & system','storage','Disk usage and large files','storage report','DISK RECLAIM')
        ,@('Files & system','health','Machine health and power','pc-whoami --ram','MACHINE HEALTH')
        ,@('Development','git','Branches, commits and rollback','git-s','GIT WORKFLOW')
        ,@('Development','github','Repositories and access','github stale','GITHUB BROWSER')
        ,@('Development','release','Project releases','release help','RELEASE WORKFLOWS')
        ,@('Development','team-room','Agent rooms and watchers','team-room list','^team-room')
        ,@('Development','projects','Project templates','create-next','PROJECT GENERATORS')
        ,@('Shell & learning','lesson','Linux command lessons','lesson chmod','LEARN LINUX')
        ,@('Shell & learning','shell','Variables, jobs and history','jobs','BASH BUILTINS')
        ,@('Shell & learning','tabs','Terminal tabs and windows','next-t','TERMINAL TABS')
        ,@('Shell & learning','wsl','Linux on Windows','open-ubuntu','WSL')
    )
    $remaining=[Collections.Generic.List[object]]::new()
    $remaining.AddRange([object[]]$Rows)
    foreach ($group in $groups) {
        $key=$group[1]
        if (!$key) { continue }
        $members=@(foreach ($row in $remaining) {
            if ($row.Name -like 'team-room*' -and $key -ne 'team-room') { continue }
            if ($row.Section -match $group[4] -or ($group[4].StartsWith('^') -and $row.Name -match $group[4])) { $row }
        })
        if (!$members.Count) { continue }
        foreach ($member in $members) { [void]$remaining.Remove($member) }
        [pscustomobject]@{Category=$group[0];Key=$key;Title=$group[2];Example=$group[3];Rows=$members}
    }
    if ($remaining.Count) { [pscustomobject]@{Category='Other';Key='more';Title='Other commands';Example='pwsh-h';Rows=$remaining.ToArray()} }
}
