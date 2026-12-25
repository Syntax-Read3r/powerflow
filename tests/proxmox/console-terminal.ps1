. (Join-Path $PSScriptRoot console-fixture.ps1)
foreach ($selector in '102','LAB-web') {
    Reset-ConsoleFixture
    $script:pick='absent'
    $text=Get-PoolText { pmx console $selector }
    Assert-PmxEqual @('Node','Guests','Ports','VM 102','Node','Guests','Current') $reads.ToArray() 'Exact local revalidation'
    Assert-PmxEqual '102 serial0' $opened.ToArray() 'A single exact handoff'
    foreach ($word in 'lab-a','VM 102','serial0','guest handles login','Ctrl+O','type exit','someone already signed in',
        'Back on host','Login and logout are unverified') { Assert-PmxTest $text.Contains($word) "Missing $word" }
}
Reset-ConsoleFixture
$script:configs['102'][-1]=@{key='serial0';pending='socket'}
Assert-ConsoleClosed 'Pending.*shutdown and start.*no active serial console'
$script:configs['102'][-1]=@{key='serial1';value='/dev/ttyS0';pending='socket'}
Assert-ConsoleClosed 'replaces a device.*no active serial console'
$script:configs['102'][-1]=@{key='serial1';value='/dev/ttyS0'}
Assert-ConsoleClosed 'private Proxmox web interface'
$script:failure='Ports'
Assert-ConsoleClosed 'Cannot verify the current configuration'
Assert-PmxTest (!$reads.Contains('Current')) 'No attach recheck for missing, failed or pending'
Reset-ConsoleFixture
$script:configs['102']+=@(@{key='serial2';value='socket'},@{key='serial3';pending='socket'})
$script:current | Add-Member -NotePropertyName serial2 -NotePropertyValue 'socket'
foreach ($choice in 'q','','serial3','3','serial2 --bad') {
    $script:answer=$choice
    $expected=if (!$choice -or $choice -eq 'q') { 'Cancelled' } else { 'unavailable' }
    Assert-ConsoleClosed $expected
}
foreach ($choice in '2','serial2') {
    $script:answer=$choice
    pmx console 102 6>$null
}
Assert-PmxEqual @('102 serial2','102 serial2') $opened.ToArray() 'Select among active sockets only'
Write-PmxTestPass 'Exact ID and name, active-only port selection, pending changes, recovery and cancellation'

foreach ($case in 'paused','suspended','prelaunch','unknown','locked','template','noPid','stopped') {
    Reset-ConsoleFixture
    switch ($case) {
        locked { $guests[0] | Add-Member lock backup }
        template { $guests[0] | Add-Member template 1 }
        noPid { $guests[0].pid=$null }
        stopped { $guests[0].status='stopped' }
        default { $guests[0].qmpstatus=$case }
    }
    Assert-ConsoleClosed 'unavailable'
    Assert-PmxTest (!$reads.Contains('Ports')) 'Never inspect a blocked target for attachment'
}
foreach ($change in @(
    { $script:owner='lab-b' },{ $script:guests=@() },{ $script:guests[0].pid++ },
    { $script:guests[0].name='renamed' },{ $script:guests[0].qmpstatus='paused' },
    { $script:guests[0].status='stopped' },{ $script:guests[0] | Add-Member lock migrate },
    { $script:guests[0] | Add-Member template 1 },{ $script:current.digest='b'*40 },
    { $script:current.name='other' },{ $script:current.digest=$null },
    { $script:current.smbios1='uuid=22222222-2222-2222-2222-222222222222' },
    { $script:current.serial0='/dev/ttyS0' },{ $script:current | Add-Member lock backup },
    { $script:current.serial0=$null },{ $script:failure='Current' },
    { $script:guests+=[pscustomobject]@{vmid=202;name='lab-web';status='stopped'} }
)) {
    Reset-ConsoleFixture
    $script:beforeRefresh=$change
    Assert-ConsoleClosed 'Refresh' { pmx console lab-web }
}
Reset-ConsoleFixture
$script:configs['102']+=@{key='serial1';value='socket'}
$script:answer='2'
Assert-ConsoleClosed 'serial1 changed'
Write-PmxTestPass 'Blocked and changed targets, fresh ownership, digest, UUID, process, uniqueness and port checks'

foreach ($kind in 'Unavailable','RestoreFailed','Interrupted','Returned') {
    Reset-ConsoleFixture
    $script:terminal=@{Kind=$kind;ExitCode=17}
    $text=Get-PoolText { pmx console 102 }
    Assert-PmxTest ($text -match 'Back on host' -and $text -match 'exit 17' -and $text -match 'busy' -and $opened.Count -eq 1) 'Failed session guidance without retry'
}
. (Join-Path $root 'platform/windows/adapters/proxmox-console.ps1')
Assert-PmxTest ((Get-PmxConsoleBlocker -Check) -match 'own[s]? the VM') 'Windows hosts receive guidance'
. (Join-Path $root 'platform/linux/adapters/proxmox-console.ps1')
function Test-ProxmoxSupport { $script:supported }
function Test-PmxManagementRoot { $script:rootOk }
function Test-PmxConsoleTool { param($Path) $Path -eq '/usr/bin/pvesh' }
$script:supported=$false
Assert-PmxTest ((Get-PmxConsoleBlocker -Check) -match 'Sign in') 'Unsupported host'
$script:supported=$true
$script:rootOk=$false
Assert-PmxTest ((Get-PmxConsoleBlocker -Check) -match 'root') 'Non-root host'
$script:rootOk=$true
Assert-PmxTest (!(Get-PmxConsoleBlocker -Check -Piped) -and (Get-PmxConsoleBlocker -Piped) -match 'interactive') 'Read-only needs no qm or terminal'
foreach ($unsafe in 'serial4','SERIAL0','serial1 --bad',"serial0`n") {
    Invoke-PmxConsoleTerminal 102 $unsafe
    Assert-PmxTest ((Get-PmxConsoleTerminalResult).Kind -eq 'Unavailable') 'Reject unsafe port'
}
foreach ($unsafe in '12','102;echo','--bad',"102`n") {
    Invoke-PmxConsoleTerminal $unsafe serial0
    Assert-PmxTest ((Get-PmxConsoleTerminalResult).Kind -eq 'Unavailable') 'Reject unsafe ID'
}
Write-PmxTestPass 'Session failure, native boundary, platform and privilege gates'
