param([string]$EvidencePath)
. (Join-Path $PSScriptRoot console-fixture.ps1)
$script:checkOnly=$true
$single=Get-PoolText { pmx console --check }
Assert-PmxTest ($single.Contains('1 guest ') -and $single.Contains('● Configured  serial0')) 'Single guest'
$script:guests=@()
$script:configs=@{}
foreach ($id in 1001,408,307,206,205,204,203,202,101) {
    $template=[int]($id -eq 1001)
    $state=if ($id -in 1001,307) { 'stopped' } else { 'running' }
    $script:guests+=[pscustomobject]@{vmid=$id;name="demo-$id";status=$state;qmpstatus=$state;pid=($id+5000);template=$template}
    $ports=if ($id -le 205) { @{key='serial0';value='socket'} } else { @{key='serial0';pending='socket'} }
    $script:configs["$id"]=@(@{key='name';value="demo-$id"},@{key='template';value=$template},$ports)
}
$script:reads.Clear()
$five=Get-PoolText { pmx console --check }
Assert-PmxEqual @('Node','Guests','Ports','VM 101','VM 202','VM 203','VM 204','VM 205','VM 206','VM 307','VM 408','VM 1001') $reads.ToArray() 'One ordered read per VM'
Assert-PmxTest ($five -match 'Serial sockets.*5 configured.*4 awaiting activation' -and $five -match '1001.*template.*◷ Pending' -and
    $five -match '307.*stopped.*◷ Pending' -and $five.Contains('Guest logins were not tested.')) 'Five configured and four pending activation'
$script:configs['101']+=@(@{key='serial3';value='socket';delete=2},@{key='serial2';pending='socket'},
    @{key='serial1';value='socket';pending='/dev/ttyS0'})
$script:configs['202'][-1].delete=1
$script:configs['203'][-1].pending='socket'
$script:configs['204'][-1].value='/dev/ttyS1'
$script:configs['204']+=@(@{key='vga';value='serial0'},@{key='description';value='private-text serial0: socket'})
$script:configs['205']=@()
$script:configs['206'][-1].value='/dev/ttyS0'
$script:configs.Remove('307')
$script:configs['408']+=@{key='serial0';value='socket'}
$wide=Get-PoolText { pmx console --check }
foreach ($match in '● Configured  serial0, serial1, serial3','serial1 replacement by a device','serial2 addition','serial3 removal',
    'serial0 removal','serial0 replaces a device','204.*○ Missing','205.*\? Unknown','307.*\? Unknown','408.*\? Unknown',
    '3 configured.*2 pending only.*1 missing.*3 unknown','Incomplete inventory','1001.*template','full VM shutdown and start') {
    Assert-PmxTest ($wide -match $match) "Missing $match`n$wide"
}
Assert-PmxTest ($wide -notmatch '/dev|private-text|\x1b') 'No raw guest configuration or escape codes'
$script:width=36
$narrow=Get-PoolText { pmx console --check }
Assert-PmxTest $narrow.Contains('? Unknown') 'Keep the unknown marker and label together'
foreach ($line in ($narrow -split '\r?\n')) { Assert-PmxTest ((Get-PmxCells $line) -le 36) "Line too wide $line" }
foreach ($vm in $guests) { Assert-PmxTest $narrow.Contains($vm.name) 'Missing name on narrow screen' }
if ($EvidencePath) {
    foreach ($view in 'five','wide','narrow') {
        Set-Content -LiteralPath (Join-Path $EvidencePath "console-$view.txt") -Value (Get-Variable $view -ValueOnly)
    }
}
& {
    $script:width=108
    function Get-PmxTreeStyle { @{Icons=$true;Box=$true;Color=$true;More='├── ';Last='└── ';Guide='│   '} }
    $styled=@(pmx console --check 6>&1)
    $colors=@($styled | ForEach-Object { "$($_.MessageData.ForegroundColor)" })
    foreach ($color in 'Green','Yellow','Red','DarkGray','Cyan') { Assert-PmxTest ($colors -contains $color) "Tree palette $color" }
    $plain=$styled -join ''
    Assert-PmxTest ($plain.Contains([char]0xf108) -and $plain.Contains([char]0xf5fd)) 'Tree VM and template icons'
    function Get-PmxTreeStyle { @{Icons=$false;Box=$false;Color=$false;More='|-- ';Last='\-- ';Guide='|   '} }
    $ascii=Get-PoolText { pmx console --check }
    Assert-PmxTest ($ascii -notmatch '[^\x00-\x7f]' -and $ascii.Contains('Pending') -and $ascii.Contains('Configured')) 'ASCII fallback'
}
Assert-PmxTest (!$opened.Count -and !$script:writes.Count -and !$script:sessions) 'Inventory must stay read-only'
Write-PmxTestPass 'Current and pending sockets, changes, removals, sparse hosts, templates, sorted and narrow views'
Reset-ConsoleFixture
foreach ($bad in @(
    @{key='serial3';value='Socket'},@{key='serial0';pending='socket';delete=1},@{key='serial1';value=@('socket')},
    @{key='serial4';value='socket'},@{key='serial0'},@{key='serial2';value='socket';delete=3},@{key='name';value='changed'},@{bad='key'}
)) {
    $script:configs['102']=@($bad)
    Assert-ConsoleClosed '\? Unknown' { pmx console --check }
}
$script:guests+=@($guests[0])
Assert-ConsoleClosed 'conflicting' { pmx console --check }
$script:guests=@()
Assert-ConsoleClosed 'No local QEMU' { pmx console --check }
$script:failure='Guests'
Assert-ConsoleClosed 'Cannot list' { pmx console --check }
$script:failure='Node'
Assert-ConsoleClosed 'Cannot identify' { pmx console --check }
Write-PmxTestPass 'Empty, failed and conflicting inventory, malformed and unreadable configurations'

& {
    $inventory=@{Node='demo-node';Vms=@(
        @{VmId=100;Name='first';Status='running';Template=$false}
        @{VmId=101;Name='second';Status='stopped';Template=$false}
    )}
    $event=@{Reads=0;Drawn=$false}
    $draw=(Get-Command Write-PmxConsoleRow).ScriptBlock
    function Write-PmxConsoleRow {
        $event.Drawn=$true
        & $draw @args
    }
    $output=Get-PoolText {
        Show-PmxConsoleCheck $inventory {
            param($Name,$Ids)
            $event.Reads++
            @{Success=$true;VmId=100;Data=@(@{key='serial0';pending='socket'})}
            if (!$event.Drawn) { throw 'Buffered the inventory before first display' }
            # Simulate a reader ending early. Second guest must remain visible.
        }
    }
    Assert-PmxTest ($event.Reads -eq 1 -and $output -match 'first.*Pending' -and $output -match 'second.*Unknown' -and
        $output -match '1 unknown' -and $output -match 'Guest logins were not tested') 'Incomplete streamed inventory'
    $extraResults=Get-PoolText { Show-PmxConsoleCheck $inventory { 1,2,3 } }
    Assert-PmxTest ($extraResults -match 'extra results ignored' -and $extraResults -match '2 unknown') 'Extra result changed guest count'
}
