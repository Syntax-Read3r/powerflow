. (Join-Path $PSScriptRoot console-fixture.ps1)
foreach ($bad in '',' ','99','0102','1000000000','-1','+101','-x','*','a?','x/y','a b','a;b','--check=1',"lab`n","a`u{200b}") {
    Assert-ConsoleClosed 'Usage' { pmx console $bad }
}
Assert-ConsoleClosed 'Usage' { pmx console 102 103 }
Assert-ConsoleClosed 'Usage' { pmx console 102 --check }
Assert-ConsoleClosed 'Usage' { pmx console --check 102 }
Assert-ConsoleClosed 'Usage' { pmx console --check --check }
$help=Get-PoolText { pmx help }
foreach ($form in 'console','console 102','console lab-web','console --check') {
    $tokens=$form.Split(' ')
    foreach ($switch in '--help','-h','/?') {
        Assert-PmxTest ((Get-PoolText { pmx @tokens $switch }) -ceq $help) "Inline help $form $switch"
    }
}
foreach ($word in 'SESSION','Configured','Pending','Missing','Unknown','Ctrl+O','type exit','guest handles authentication','qm terminal','--iface','--noproxy','pmx console lab-web') {
    Assert-PmxTest (($help -replace '\s+',' ').Contains($word)) "Missing $word"
}
$completions=[Management.Automation.CommandCompletion]::CompleteInput('pmx console --c',15,$null)
Assert-PmxTest ($completions.CompletionMatches.CompletionText -contains '--check') 'Offline console completion'
Assert-PmxTest (!$script:reads.Count -and !$script:preflight) 'Syntax, help and completion must be offline'
Write-PmxTestPass 'Console syntax, inline unified help and offline completion'

foreach ($mode in 'cancel','noMatch','absent','tamper','extra') {
    Reset-ConsoleFixture
    $script:pick=$mode
    $message=switch ($mode) { cancel {'Cancelled'} noMatch {'no VM matched'} absent {'pmx console 102'} default {'verify the picker'} }
    Assert-ConsoleClosed $message { pmx console }
    Assert-PmxTest (!$reads.Contains('Ports')) 'No config scan before picking'
}
Reset-ConsoleFixture
$script:guests+=@([pscustomobject]@{vmid=101;name='lab-web';status='stopped'},
    [pscustomobject]@{vmid=103;name='other';template=1;status='running';qmpstatus='running';pid=3})
Assert-ConsoleClosed '101, 102' { pmx console LAB-WEB }
Assert-ConsoleClosed 'stopped' { pmx console 101 }
Assert-ConsoleClosed 'template' { pmx console 103 }
Assert-ConsoleClosed 'exact VMID' { pmx console lab }
$script:resources+=@([pscustomobject]@{vmid=701;type='lxc';node='lab-a'},[pscustomobject]@{vmid=702;type='qemu';node='lab-b'})
Assert-ConsoleClosed 'container' { pmx console 701 }
Assert-ConsoleClosed 'another node' { pmx console 702 }
pmx console 6>$null
Assert-PmxEqual '102 serial0' $script:opened.ToArray() 'Picked eligible VM'
Assert-PmxTest ($script:shown.Count -eq 1 -and $script:shown[0] -match '102.*lab-web.*demo/web.*lab-a') 'Picker scope and metadata'
Reset-ConsoleFixture
$guests[0].status='stopped'
Assert-ConsoleClosed 'No eligible' { pmx console }
Assert-ConsoleClosed 'No interactive' { 102 | pmx console }
Assert-ConsoleClosed 'No interactive' { pmx console 102 | Out-String }
$script:checkOnly=$true
pmx console --check 6>$null | Out-String | Out-Null
Assert-PmxTest (!$script:sessions -and !$script:writes.Count) 'Console must not use management transport'
Write-PmxTestPass 'Console cancellation, eligible picker set, tampering, duplicates, host scope and redirection'
