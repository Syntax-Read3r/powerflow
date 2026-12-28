$ErrorActionPreference='Stop'
$root=(Resolve-Path "$PSScriptRoot/../..").Path
function Register-PFCommand {}
function Assert-Route([bool]$Value,[string]$Message) { if (!$Value) { throw "Routing failed $Message" } }
foreach ($part in 'shared/outcome','terminal/tabs','system/login','system/shutdown','system/config-files','shell/brothers') {
    . "$root/components/$part.ps1"
}
$calls=[Collections.Generic.List[string]]::new()
function New-TerminalTab { param($Shell,$Path) $calls.Add("new $Shell $Path"); $true }
function Switch-TerminalTab { param($Direction,$Index) $calls.Add("go $Direction$Index"); $true }
function Close-TerminalTabAt { param($Index) $calls.Add("close $Index"); $true }
function Send-TerminalKeys { param($Keys) $calls.Add("keys $Keys") }
function Invoke-Shutdown { param($Minutes) $calls.Add("schedule $Minutes"); $true }
function Stop-Shutdown { $calls.Add('cancel'); $true }
& {
    open-nt
    next-t
    prev-t
    foreach ($i in -1,0,1,9,10) { open-t $i; close-t $i }
    send-keys 'explicit only'
    shutdown cancel
    s c
    s 10m
    shutdown 6h
    foreach ($invalid in '9m','361m','2days','cancel now','999999999999h') { shutdown $invalid }
} 6>$null
Assert-Route (($calls -join ',') -ceq "new pwsh $((Get-Location).Path),go Next,go Prev,go 1,close 1,go 9,close 9,keys explicit only,cancel,cancel,schedule 10,schedule 360") "tab and schedule boundaries $calls"
& {
    . "$root/platform/linux/adapters/terminal.ps1"
    function Test-TmuxInstalled { $true }
    function Test-InTmuxSession { $false }
    function tmux { throw 'No session' }
    Assert-Route (((open-t 3 6>&1) -join ' ') -match 'Not inside a tmux session') 'tmux guidance'
    function Test-InTmuxSession { $true }
    function tmux {
        $calls.Add($args -join ' ')
        $global:LASTEXITCODE=0
        if ($args[0] -eq 'display-message') { return $answer }
        if ($args[0] -eq 'kill-window') { $global:LASTEXITCODE=$outcome }
    }
    foreach ($answer in '2 @22','3 @12 extra','3 @bad','') {
        $calls.Clear()
        $ok=Close-TerminalTabAt 3 6>$null
        Assert-Route (!$ok -and $calls.Count -eq 1) 'no close on missing or mismatched tmux target'
    }
    $answer='3 @47'
    foreach ($outcome in 0,1) {
        $calls.Clear()
        $ok=Close-TerminalTabAt 3
        Assert-Route ($ok -eq ($outcome -eq 0) -and $calls.Count -eq 2 -and $calls[0].Contains('-t :3 ') -and $calls[1] -ceq 'kill-window -t @47') 'close by immutable ID once, including disappeared window'
    }
}
if ($IsWindows) { & {
    . "$root/platform/windows/adapters/terminal.ps1"
    function Test-PFTaskInvocation { $true }
    function Send-TerminalKeys { param($Keys) $calls.Add("keys $Keys") }
    function Get-Command {
        param($Name,$CommandType,$ErrorAction)
        if ($present -and $Name -eq 'wt.exe' -and $CommandType -eq 'Application') {
            [pscustomobject]@{ Source='Invoke-TestWindowsTerminal' }
        }
    }
    function Invoke-TestWindowsTerminal {
        $calls.Add("wt $args")
        if ($failLaunch) { throw 'Launch failed' }
        $global:LASTEXITCODE=$code
        'native output'
    }
    $savedSession=$env:WT_SESSION
    $savedExit=$global:LASTEXITCODE
    try {
        $env:WT_SESSION='test-session'
        $present=$true
        $failLaunch=$false
        $code=0
        $calls.Clear()
        $reply=(Invoke-PFTab go 2 6>&1) -join ' '
        Assert-Route ($reply -match 'Requested switch to tab 2' -and $calls.Count -eq 1 -and $calls[0] -ceq 'wt -w 0 focus-tab -t 1') 'Windows tab go 2 targets the second tab without keystrokes'
        $calls.Clear()
        Invoke-PFTab go 1 6>$null
        open-t 9 6>$null
        Invoke-PFTab next 6>$null
        Invoke-PFTab prev 6>$null
        Assert-Route (($calls -join '|') -ceq 'wt -w 0 focus-tab -t 0|wt -w 0 focus-tab -t 8|keys ^{TAB}|keys ^+{TAB}') 'one-based boundaries, legacy route and adjacent navigation'
        foreach ($failLaunch in $false,$true) {
            $calls.Clear()
            $code=1
            $reply=(Invoke-PFTab go 2 6>&1) -join ' '
            Assert-Route ($reply -notmatch 'Requested switch' -and $reply -match 'Windows Terminal' -and $calls.Count -eq 1) 'failed launch or nonzero result never reports a switch request'
        }
        $calls.Clear()
        $present=$false
        $reply=(open-t 2 6>&1) -join ' '
        Assert-Route ($reply -match 'wt.exe' -and $reply -notmatch 'Requested switch') 'missing launcher guidance'
        $present=$true
        $env:WT_SESSION=$null
        $reply=(Invoke-PFTab go 2 6>&1) -join ' '
        Assert-Route ($reply -match 'Windows Terminal' -and $reply -notmatch 'Requested switch' -and !$calls.Count) 'outside Windows Terminal never opens another window'
    } finally {
        $env:WT_SESSION=$savedSession
        $global:LASTEXITCODE=$savedExit
    }
} }
if ($IsWindows) { & {
    . "$root/platform/windows/adapters/terminal.ps1"
    function Send-TerminalKeys { throw 'Blind keypress' }
    function Switch-TerminalTab { throw 'No switch before close' }
    $message=(close-t 3 6>&1) -join ' '
    Assert-Route ($message -match 'No tab closed' -and $message -match 'manually') 'Windows close declines with manual recovery'
} }
& {
    . "$root/platform/linux/adapters/power.ps1"
    function Get-Command { param($Name,$CommandType,$ErrorAction) if ($CommandType -eq 'Application') { @{Source='Invoke-FakePower'} } }
    function Test-Admin { $true }
    function Invoke-FakePower { $calls.Add("native $args"); $global:LASTEXITCODE=0 }
    $calls.Clear()
    shutdown 20m 6>$null
    s c 6>$null
    Assert-Route (($calls -join ',') -ceq 'native -h +20,native -c') 'root resolves native shutdown'
}
& {
    $PROFILE="$root/README.md"
    function Get-StarshipConfigPath { "$root/README.md" }
    function Get-TerminalSettingsPath { $null }
    function Open-Editor { param($Path) $calls.Add($Path) }
    $calls.Clear()
    pwsh-profile 6>$null
    pwsh-starship 6>$null
    pwsh-settings 6>$null
    Assert-Route ($calls.Count -eq 2) 'unavailable terminal settings'
    function Open-Editor { throw 'failed' }
    Assert-Route (((pwsh-profile 6>&1) -join ' ') -notmatch 'Opened') 'editor failure'
    $PROFILE="$root/absent-test-profile"
    Assert-Route (((pwsh-profile 6>&1) -join ' ') -match 'Could not find') 'missing file'
}
if ($IsWindows) {
    & {
        . "$root/platform/windows/adapters/terminal.ps1"
        . "$root/windows-only/wsl.ps1"
        function Get-TerminalSettingsPath { "$root/README.md" }
        function ConvertFrom-Json { @{profiles=@{list=$profiles}} }
        function wt { $calls.Add("launch $($args[-1])"); $global:LASTEXITCODE=$launchCode }
        function Copy-ToClipboard { param($Text) $calls.Add($Text) }
        $profiles=@(@{name='Ubuntu One'},@{name='Ubuntu Two'},@{name='Demo Linux'})
        $calls.Clear()
        $launchCode=0
        open-ubuntu 6>$null
        open-wsl-simple Absent 6>$null
        $null=Open-PFWslTerminal 'Demo Linux' '\\network\share' 6>$null
        Assert-Route (!$calls.Count) 'ambiguous, missing and unsupported WSL choices'
        $null=Open-PFWslTerminal 'Demo Linux' "D:\One's Folder" 6>$null
        Assert-Route ($calls.Count -eq 2 -and $calls[0] -eq 'launch Demo Linux' -and $calls[1] -ceq "cd '/mnt/d/One'\''s Folder'") 'quoted WSL path'
        $launchCode=1
        open-wsl-simple -ProfileName 'Demo Linux' 6>$null
        Assert-Route ($calls.Count -eq 3) 'failed launch never copies'
    }
}
& {
    function Show-Lesson { param($Command) $calls.Add("lesson $Command") }
    function Get-Umask { throw 'Lesson touched umask' }
    function ls { throw 'Lesson listed files' }
    function Get-LessonMode { 'off' }
    function Get-Command { param($Name,$CommandType,$ErrorAction) if ($Name -ne 'missing') { @{Source='Invoke-FakeTool'} } }
    function Invoke-FakeTool { $calls.Add("tool $($args -join '|')"); $global:LASTEXITCODE=19; 'payload' }
    $cases=Get-Content "$root/tests/core/fixtures/command-compatibility.json" -Raw | ConvertFrom-Json
    foreach ($case in $cases | Where-Object topic) {
        $name=$case.names[0]
        $calls.Clear()
        & $name 022 --lesson
        Assert-Route ($calls.Count -eq 1 -and $calls[0] -ceq "lesson $($case.topic)") "$name lesson"
        if ($name -in 'listfiles','defaultmode') { continue }
        $out=& $name '-a' '--' 'two words' '-file'
        Assert-Route ($out -ceq 'payload' -and $LASTEXITCODE -eq 19 -and $calls[1] -ceq 'tool -a|--|two words|-file') "$name argv"
    }
    Assert-Route (((Invoke-Brother missing 6>&1) -join ' ') -match 'not available') 'missing application'
}
# Only the child can exit. Bash and all terminal input are simulated.
$global:LASTEXITCODE=0
foreach ($route in 'close-ct','pwsh-exit') {
    $program=@'
function Register-PFCommand {}
. './components/terminal/tabs.ps1'
. './components/system/login.ps1'
$script:PowerFlowOS='linux'
function Get-Command { @{CommandType='Application'} }
function bash { 'fake-bash' }
'@ + "`n$route`nthrow 'did not exit'"
    Push-Location $root
    try { $out=& (Get-Process -Id $PID).Path -NoProfile -NonInteractive -EncodedCommand ([Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($program))) 2>$null }
    finally { Pop-Location }
    Assert-Route ($LASTEXITCODE -eq 0 -and (($route -eq 'pwsh-exit') -eq ($out -contains 'fake-bash'))) "$route child exit"
}
$previous=$global:LASTEXITCODE
try {
    $global:LASTEXITCODE=91
    $result=@(Invoke-PFNativeStep { 'payload' } test -Quiet)
    Assert-Route ($result.Count -eq 2 -and $result[0] -ceq 'payload' -and $result[-1] -eq $true -and $global:LASTEXITCODE -eq 91) 'stale exit'
    $exe=(Get-Process -Id $PID).Path
    foreach ($code in 1,0) {
        $result=@(Invoke-PFNativeStep { & $exe -NoProfile -Command "Write-Output ok; [Console]::Error.WriteLine('diagnostic'); exit $code" 2>&1 } test -Quiet)
        Assert-Route ($result.Count -eq 3 -and $result[-1] -eq ($code -eq 0)) 'payloads and verdict'
    }
    $payload=$null
    $success=Invoke-PFNativeStep { & $exe -NoProfile -Command 'Write-Output retained; exit 2' } test -Quiet -Output ([ref]$payload)
    Assert-Route ($success -is [bool] -and !$success -and $payload[0] -ceq 'retained') 'separate failure and payload'
    Assert-Route (!(Invoke-PFNativeStep { throw 'launch failure' } test -Quiet)) 'launch error'
    Assert-Route (Invoke-PFNativeStep {} test -Quiet) 'no native command'
} finally { $global:LASTEXITCODE=$previous }
Write-Host 'Terminal, editor, lesson, native outcome and shutdown routing passed.'
