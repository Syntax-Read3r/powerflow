# ==============================================================================
# PowerFlow — Team Room
# ==============================================================================
# Domain   : System
# File     : components/system/team-room.ps1
# Purpose  : team-room — see which agent watchers are live, stop them, and re-arm
#            a room that was set up earlier
# Functions: team-room, Show-TeamRoomList, Show-TeamRoomDetail, Invoke-TeamRoomAction
# Depends  : team-room adapter (platform/<os>/adapters/team-room.ps1)
# ==============================================================================
#
# WHY THIS EXISTS
#
# team-room wakes AI agents in the background: a scheduled connector that ticks every few
# minutes, and one-shot watcher processes. Both are invisible from the shell. Until now the
# only way to stop one was to ASK AN AGENT to stop it — which means the off switch depended
# on the very thing being switched off.
#
# On the machine this was built against, four connector tasks and a live watcher were
# running with no way to see or stop them from a prompt.
#
# THREE STATES, NOT ONE
#
# A room is not simply on or off. It has:
#   armed    the boot-scoped stamp the connector checks (fails closed after a reboot)
#   task     the scheduled connector — Ready / Disabled / Running / absent
#   watcher  a live one-shot `node teamchat-wait.js` process
#
# Any combination is possible and each means something different, so all three are shown.
# Armed with no task fires nothing. A task with no arm stamp ticks and deliberately does
# nothing. The command says which, rather than collapsing it into a lie.
#
# DISARM IS THE OFF SWITCH. It is the toolkit's own dormancy path and is instantly
# reversible; disabling the task is offered separately as the heavier hammer.
# ==============================================================================

function Format-TeamRoomAge {
    param($When)
    if (-not $When) { return '' }
    try { $span = (Get-Date) - [datetime]$When } catch { return '' }
    if ($span.Ticks -lt 0) { return '' }
    if ($span.TotalDays -ge 1)  { return ('{0}d ago' -f [int][math]::Floor($span.TotalDays)) }
    if ($span.TotalHours -ge 1) { return ('{0}h ago' -f [int][math]::Floor($span.TotalHours)) }
    return ('{0}m ago' -f [int][math]::Floor($span.TotalMinutes))
}

# Arm reasons are diagnostic strings, not column values — 'armed-in-previous-boot' is 22
# characters. A fixed-width slot is a MINIMUM width in .NET, never a truncation, so a long
# reason emitted no padding and ran straight into the next column ('no-repo-pathtask:Ready').
# The list gets a short tag; the detail view keeps the full reason, which is where you go
# when you need to know exactly why.
function Format-TeamRoomArmTag {
    param($Room)
    if ($Room.Armed) { return 'armed' }
    switch ($Room.ArmReason) {
        'never-armed-this-boot'  { 'disarmed' }
        'armed-in-previous-boot' { 'prev-boot' }
        'unreadable-arm-stamp'   { 'bad-stamp' }
        'malformed-arm-stamp'    { 'bad-stamp' }
        'no-repo-path'           { 'no-repo' }
        default                  { if ("$($Room.ArmReason)".Length -gt 9) { "$($Room.ArmReason)".Substring(0, 8) + '…' } else { "$($Room.ArmReason)" } }
    }
}

function Show-TeamRoomList {
    param($Rooms)
    $view=Get-PFView
    $live = @($Rooms | Where-Object Live).Count
    Write-PFHeading "PowerFlow / Team rooms / $live live of $(@($Rooms).Count)" $view
    if (!$Rooms.Count) {
        Write-PFInstruction 'No team rooms found. A room appears once its connector is installed or a watcher runs.' $view
        return
    }
    $rows=@(foreach ($room in $Rooms) {
        $state=if ($room.Live) { 'Live' } else { 'Inert' }
        $task=if ($room.HasTask) { $room.TaskState } else { 'No task' }
        $count=@($room.Watchers).Count
        $age=Format-TeamRoomAge $room.TaskLastRun
        $last=if (!$age) { '-' } elseif ($room.Armed -or $count) { "ran $age" } else { "ticked $age (no-op)" }
        ,@($room.Name,$state,(Format-TeamRoomArmTag $room),$task,$count,$last)
    })
    Write-PFTable @('Room','State','Arm','Task','Watchers','Last run') $rows @(4) $view
    Write-Host ''
    Write-PFInstruction 'Live rooms can wake agents. A disarmed connector can tick without waking an agent.' $view
    Write-PFPair 'team-room <name>' 'Inspect one room' 24 $view Example
    Write-PFPair 'team-room stop <name>' 'Disarm and stop watchers. -All also disables the scheduled connector.' 24 $view Example
    Write-PFPair 'team-room start <name>' 'Re-arm an existing room. -All also enables its connector.' 24 $view Example
}

function Show-TeamRoomDetail {
    param($Room)
    $view=Get-PFView
    Write-PFHeading "PowerFlow / Team rooms / $($Room.Name)" $view
    Write-PFField 'Repo' $(if ($Room.RepoRoot) { $Room.RepoRoot } else { 'Unknown (no config)' }) Body $view
    if ($Room.Armed) {
        Write-PFField 'Armed' "Yes, $($Room.ArmedAt) by $($Room.ArmedBy)" Command $view
    } else {
        Write-PFField 'Armed' "No, $($Room.ArmReason)" Warning $view
        if ($Room.ArmReason -eq 'armed-in-previous-boot') { Write-PFInstruction 'Rebooting disarms this room.' $view }
    }
    if ($Room.HasTask) {
        Write-PFField 'Connector' "$($Room.TaskName) ($($Room.TaskState))" Body $view
        Write-PFField 'Last run' "$($Room.TaskLastRun) (result $($Room.TaskResult))" Body $view
        Write-PFField 'Next run' $Room.TaskNextRun Body $view
        if (!$Room.Installed) { Write-PFInstruction 'No config directory. The teamchat CLI cannot inspect or uninstall this task.' $view Warning }
    } else { Write-PFField 'Connector' 'None registered' Secondary $view }
    Write-PFField 'Watchers' "$(@($Room.Watchers).Count) running" Body $view
    foreach ($watcher in $Room.Watchers) {
        $who=if ($watcher.Me) { $watcher.Me } else { '?' }
        Write-PFField "PID $($watcher.Pid)" "$who  $(Format-TeamRoomAge $watcher.Started)" Secondary $view
    }
    Write-Host ''
    if ($Room.Live) {
        Write-PFInstruction 'Live. This room can wake an agent.' $view Command
        Write-PFInstruction "To stop watchers, use team-room stop $($Room.Name)" $view Example
    } else {
        Write-PFInstruction 'Inert. A watcher or an armed, active connector is needed to wake an agent.' $view Secondary
        if (!$Room.HasTask) { Write-PFInstruction 'No scheduled connector is registered.' $view Warning }
        elseif ($Room.RepoRoot) {
            $option=if ($Room.TaskState -eq 'Disabled') { ' -All' }
            Write-PFInstruction "To re-arm, use team-room start $($Room.Name)$option" $view Example
        }
    }
}

function Invoke-TeamRoomAction {
    param([Parameter(Mandatory)]$Room, [Parameter(Mandatory)][ValidateSet('start', 'stop')][string]$Action, [switch]$All)

    $view=Get-PFView
    Write-PFHeading "PowerFlow / Team rooms / $($Room.Name)" $view
    if ($Action -eq 'start') {
        if (!$Room.RepoRoot) { Write-PFInstruction 'No repository path. There is nothing to arm.' $view Danger; return }
        if (!(Set-TeamRoomArm -RepoRoot $Room.RepoRoot -On $true -By 'powerflow-team-room')) {
            Write-PFInstruction 'Could not arm the room.' $view Danger
            return
        }
        Write-PFInstruction 'Armed for this boot.' $view Command
        if (!$Room.HasTask) { Write-PFInstruction 'No scheduled connector is registered.' $view Warning }
        elseif ($Room.TaskState -eq 'Disabled') {
            if (!$All) { Write-PFInstruction "Connector disabled. Enable with team-room start $($Room.Name) -All" $view Warning }
            elseif (Set-TeamRoomTask -TaskName $Room.TaskName -Enabled $true) { Write-PFInstruction 'Connector task enabled.' $view Command }
            else { Write-PFInstruction 'Could not enable the scheduled connector. Check the room before relying on it.' $view Danger }
        }
        return
    }

    $attempted=$false
    $failed=$false
    if ($Room.Armed) {
        $attempted=$true
        if (Set-TeamRoomArm -RepoRoot $Room.RepoRoot -On $false) { Write-PFInstruction 'Disarmed for this boot.' $view Command }
        else { $failed=$true; Write-PFInstruction 'Could not disarm the room.' $view Danger }
    }
    foreach ($watcher in $Room.Watchers) {
        $attempted=$true
        if (Stop-TeamRoomWatcher -ProcessId $watcher.Pid) { Write-PFInstruction "Stopped watcher PID $($watcher.Pid)." $view Command }
        else { $failed=$true; Write-PFInstruction "Could not stop watcher PID $($watcher.Pid). It may have exited." $view Warning }
    }
    if ($Room.HasTask -and $Room.TaskState -ne 'Disabled') {
        if ($All) {
            $attempted=$true
            if (Set-TeamRoomTask -TaskName $Room.TaskName -Enabled $false) { Write-PFInstruction "Disabled connector task $($Room.TaskName)." $view Command }
            else { $failed=$true; Write-PFInstruction 'Could not disable the scheduled connector.' $view Danger }
        } else { Write-PFInstruction "Scheduled connector unchanged. To disable it, use team-room stop $($Room.Name) -All" $view Secondary }
    }
    if ($failed) { Write-PFInstruction "Stop incomplete. Check team-room $($Room.Name) before retrying." $view Warning }
    elseif (!$attempted) { Write-PFInstruction 'No active watchers or arm stamp to stop.' $view Secondary }
}

<#
.SYNOPSIS
    team-room — see which agent watchers are live, stop them, and re-arm a room.
.DESCRIPTION
    team-room                 every room on this machine, with its three live states
    team-room <name>          one room in detail
    team-room start <name>    re-arm a room that is already set up (-All also enables its task)
    team-room stop <name>     disarm it and stop its watchers (-All also disables its task)

    Disarming is the reversible off switch: the connector keeps ticking but does nothing,
    which is team-room's own dormancy path.
#>
function Invoke-PFTeamRoom {
    param(
        [Parameter(Position = 0)][string]$Command,
        [Parameter(Position = 1)][string]$Name,
        [switch]$All
    )

    # `team-room <name>` with no verb is a detail view, so a room called "stop" cannot be
    # reached by accident — verbs are checked first and explicitly.
    $verb = $Command.ToLower()
    if ($verb -notin @('', 'start', 'stop', 'list', 'help', '-h', '--help')) {
        $Name = $Command; $verb = ''
    }

    if ($verb -in @('help', '-h', '--help')) {
        $view=Get-PFView
        Write-PFHeading 'PowerFlow / Team rooms' $view
        Write-PFPair 'team-room list' 'List rooms, arm state, tasks and watchers. Bare team-room also lists rooms.' 22 $view
        Write-PFPair 'team-room <name>' 'Inspect one room.' 22 $view
        Write-PFPair 'team-room start <name>' 'Re-arm an existing room for this boot.' 22 $view
        Write-PFPair 'team-room stop <name>' 'Disarm and stop its watchers.' 22 $view
        Write-PFPair '--all  (-All)' 'Also enable or disable its scheduled connector.' 22 $view Command Warning
        return
    }

    $rooms = @(Get-TeamRoomState)
    if ($verb -in @('start', 'stop')) {
        if (-not $Name) {
            Write-Host "❌ Which room? e.g. team-room $verb $(if ($rooms.Count) { $rooms[0].Name } else { '<name>' })" -ForegroundColor Red
            return
        }
        $hits = @($rooms | Where-Object { $_.Name -ieq $Name })
        if ($hits.Count -ne 1) {
            if ($hits.Count -eq 0) { Write-Host "❌ No team room called '$Name'." -ForegroundColor Red }
            else { Write-Host "❌ '$Name' matches $($hits.Count) rooms." -ForegroundColor Red }
            Show-TeamRoomList $rooms
            return
        }
        Invoke-TeamRoomAction -Room $hits[0] -Action $verb -All:$All
        return
    }

    if ($Name) {
        $hits = @($rooms | Where-Object { $_.Name -ieq $Name })
        if ($hits.Count -eq 1) { Show-TeamRoomDetail $hits[0]; return }
        Write-Host "❌ No team room called '$Name'." -ForegroundColor Red
    }

    Show-TeamRoomList $rooms
}

# ── team-room ──────────────────────────────────────────────────────────
# The user-facing name is a shim so that --long flags bind at all: a param() block
# cannot bind them, and worse, misbinds them into the next value parameter. The shim
# must not declare param() of its own, or $args would not hold the whole line.
# See docs/plan/ethos/ETHOS.md.
function team-room { Invoke-PFParamCommand -Target 'Invoke-PFTeamRoom' -Command 'team-room' -Argv $args }

Register-PFCommand -Name 'team-room' -Section '🖥️ MACHINE HEALTH' `
    -Synopsis 'see which agent watchers are live; stop or re-arm a room' `
    -Example 'team-room · team-room stop zavoya · team-room start zavoya'

function Get-PFRoomHelpActions {
    New-PFHelpAction 'team-room list' 'List agent rooms'
    New-PFHelpAction 'team-room <name>' 'Inspect a room'
    New-PFHelpAction 'team-room start' 'Re-arm a room' 'team-room start <name> [--all]'
    New-PFHelpAction 'team-room stop' 'Disarm a room and stop its watchers' 'team-room stop <name> [--all]'
    New-PFHelpAction 'team-room help' 'Read room management options'
}

function Invoke-PFRoom {
    if (!(Test-PFTaskInvocation $MyInvocation.InvocationName)) { return }
    if (!$args.Count -or ($args.Count -eq 1 -and $args[0] -in 'help','-h','--help')) {
        Show-PFHelpMenu -Topic room -Focused; return
    }
    if ($args.Count -eq 1 -and $args[0] -in 'list','ls') { team-room list; return }
    if ($args[1] -is [string] -and $args[1].Trim() -and $args[1] -notmatch '^-') {
        if ($args.Count -eq 2 -and $args[0] -eq 'show') {
            Invoke-PFTeamRoom -Command '' -Name $args[1]; return
        }
        if ($args[0] -in 'start','stop' -and ($args.Count -eq 2 -or ($args.Count -eq 3 -and $args[2] -ceq '--all'))) {
            team-room @args; return
        }
    }
    Write-PFFailure 'Use room list, show <name>, start <name> or stop <name>.'
}
if (Get-Command Register-PFTaskName -ErrorAction SilentlyContinue) {
    Register-PFTaskName room Invoke-PFRoom '🖥️ MACHINE HEALTH' 'List and manage agent rooms'
}
