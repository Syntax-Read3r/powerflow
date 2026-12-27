# Use synthetic records and inert adapters in a separate scope.
$ErrorActionPreference='Stop'
$repo=(Resolve-Path "$PSScriptRoot/../..").Path
$lab=[IO.Directory]::CreateTempSubdirectory('pf-output-').FullName
try {
    function Get-HomePath { $lab }
    function Get-PFTerminalCapabilities { @{Width=40;Color=$false;Unicode=$false} }
    function Register-PFCommand {}
    function Register-PFEducation {}
    function Assert-Output([bool]$Ok,[string]$Name) { if (!$Ok) { throw "Output contract failed for $Name" } }
    function Get-OutputText([scriptblock]$Action) { ((& $Action 6>&1) -join "`n") -replace '\s+',' ' }
    foreach ($part in 'shared/terminal','shared/flags','system/storage','system/team-room','system/shutdown','system/health') {
        . "$repo/components/$part.ps1"
    }
    $calls=[Collections.Generic.List[string]]::new()
    function Invoke-Shutdown { param($Minutes) $calls.Add("schedule $Minutes"); $false }
    function Stop-Shutdown { $calls.Add('cancel'); $true }
    shutdown 9m 6>$null
    shutdown 361m 6>$null
    Assert-Output ((Get-OutputText { shutdown 10m }) -match 'Failed to schedule') 'failed schedule'
    Assert-Output ((Get-OutputText { s c }) -match 'cancelled') 'cancel shortcut'
    Assert-Output (($calls -join ',') -eq 'schedule 10,cancel') 'scheduler boundaries'
    $calls.Clear()

    function Get-TeamRoomState { throw 'Unexpected scan' }
    function Set-TeamRoomArm { param($RepoRoot,$On,$By) $calls.Add("arm $On"); $On }
    function Set-TeamRoomTask { param($TaskName,$Enabled) $calls.Add("schedule $Enabled"); $false }
    function Stop-TeamRoomWatcher { param($ProcessId) $calls.Add("stop $ProcessId"); $ProcessId -eq 42 }
    $room=[pscustomobject]@{Name='demo';RepoRoot='fixture';Armed=$true;Live=$true;HasTask=$true;TaskName='demo'
        TaskState='Ready';Watchers=@(@{Pid=41},@{Pid=42})}
    $result=Get-OutputText { Invoke-TeamRoomAction $room stop -All }
    Assert-Output ($result -match 'Stop incomplete' -and $result -match 'Stopped watcher PID 42' -and $result -match 'Could not disable' -and $result -notmatch 'already inert') 'partial room stop'
    Assert-Output (($calls -join ',') -eq 'arm False,stop 41,stop 42,schedule False') 'room stop order'
    $calls.Clear()
    $room.Watchers=@()
    $result=Get-OutputText { Invoke-TeamRoomAction $room stop }
    Assert-Output ($calls.Count -eq 1 -and $result -match 'Could not disarm' -and $result -notmatch 'already inert|harmlessly') 'failed disarm'
    $room.TaskState='Disabled'
    $result=Get-OutputText { Invoke-TeamRoomAction $room start -All }
    Assert-Output ($result -match 'Armed for this boot' -and $result -match 'Could not enable' -and $result -notmatch 'task enabled') 'partial room start'
    foreach ($line in @(Show-TeamRoomList @($room) 6>&1)) {
        Assert-Output ((Get-PFCells "$line") -le 40) 'narrow room list'
    }

    $usage=Get-StorageUsage @{SizeBytes=100GB;FreeBytes=20GB}
    Assert-Output ($usage.Used -eq 80GB -and $usage.Percent -eq '80.0%' -and (Format-StorageBar $usage.Fraction 10) -eq '########..') 'measured utilisation'
    Assert-Output ($null -eq (Get-StorageUsage @{SizeBytes=100GB}).Fraction) 'unknown utilisation'
    Assert-Output ((Get-StorageColour 0.90 24GB) -eq 'Red' -and (Get-StorageColour 0.90 25GB) -eq 'Yellow' -and (Get-StorageColour 0.90 50GB) -eq 'Green') 'headroom thresholds'
    Assert-Output ($script:PF_RamLevels.Count -eq 5 -and (Get-RamLevel large).Min -eq 250MB) 'memory bands'
    function Get-CpuCapRecord { @{acMax=100;planName='test';planId='fixture'} }
    function Assert-Admin { $true }
    function Set-CpuMaxState { $calls.Add('cap'); $false }
    $calls.Clear()
    pc-cap 4 6>$null
    pc-cap 101 6>$null
    Assert-Output (!$calls.Count -and (Get-OutputText { pc-cap restore }) -match 'record is KEPT') 'restore failure and cap range'
    $calls.Clear()
    function Get-Process { param($Id,$ErrorAction) @{ProcessName='demo';StartTime=[datetime]'2000-01-02'} }
    function Stop-Process { param($Id,[switch]$Force,$ErrorAction) $calls.Add("stop $Id") }
    function Read-Host { $reply }
    $reply='41'
    $stale=[pscustomobject]@{Name='demo';Pid=41;Started=[datetime]'2000-01-01';Bytes=10MB;CommandLine='demo'}
    $result=Get-OutputText { Stop-RamProcess $stale }
    Assert-Output (!$calls.Count -and $result -match 'Nothing closed') 'recycled PID'
    $stale.Started=$null
    $reply='demo'
    $current=[pscustomobject]@{Name='demo';Pid=42;Started=[datetime]'2000-01-02';Bytes=10MB}
    $result=Get-OutputText { Stop-RamGroup demo @($stale,$current) }
    Assert-Output (($calls -join ',') -eq 'stop 42' -and $result -match 'Closed 1 of 2') 'partial group with unknown start time'
    & {
        . "$repo/components/system/apps.ps1"
        function fzf { throw 'Unexpected picker' }
        $result=Get-OutputText { Show-PFDiskBig -Range '2gb-4gb' -Path "$lab/missing" }
        Assert-Output ($result -match 'Incomplete scan' -and $result -notmatch 'No matching items') 'missing disk scan root'
        function Get-StabilityEvents { @{Supported=$true;Notes=@();HardwareErrors=@();Bugchecks=@();Dumps=@()} }
        function Export-StabilityReport { @() }
        $result=Get-OutputText { Show-CrashDetail -Export }
        Assert-Output ($result -match 'No evidence' -and $result -notmatch 'bundle written') 'empty crash export'
        function Get-PFTerminalCapabilities { @{Width=80;Color=$false;Unicode=$false} }
        function Write-Progress { param($Activity,$Status,$PercentComplete,[switch]$Completed) if ($Completed) { $calls.Add('completed') } }
        function Get-ChildItem { param($LiteralPath,[switch]$Force,$ErrorAction) [pscustomobject]@{Name='sample';FullName='sample';PSIsContainer=$true} }
        function Get-StorageBoundary { @{Mounts=[Collections.Generic.HashSet[string]]::new()} }
        function Measure-FolderSize { @{Bytes=20GB;Complete=$true;Skipped=0} }
        $calls.Clear()
        $volume=@{Name='demo';Label='';Root='fixture';SizeBytes=100GB;FreeBytes=20GB}
        $result=Get-OutputText { Show-StorageVolumeDetail -Volume $volume }
        Assert-Output ($result -match '###\.{9} dir sample' -and $calls.Count -eq 1) 'child bar and progress cleanup'
        function Measure-FolderSize { throw 'simulated interruption' }
        try { Show-StorageVolumeDetail -Volume $volume 6>$null } catch { if ($_.Exception.Message -ne 'simulated interruption') { throw } }
        Assert-Output ($calls.Count -eq 2) 'progress cleanup on interrupted sizing'
    }
    Write-Host 'Verified storage, scheduler, power, room and process outcomes.'
} finally {
    Remove-Item -LiteralPath $lab -Recurse -Force
}
