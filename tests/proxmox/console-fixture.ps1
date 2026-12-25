# Offline fixture. No saved connections, native programs, host reads or guest traffic.
. (Join-Path $PSScriptRoot resource-pool-fixture.ps1)
. (Join-Path $root 'platform/linux/adapters/proxmox-console.ps1')
foreach ($module in 'guest-connection','console-inventory','console') {
    . (Join-Path $root "components/proxmox/$module.ps1")
}
$script:forbid=$true
function Reset-ConsoleFixture {
    $script:reads=[Collections.Generic.List[string]]::new()
    $script:opened=[Collections.Generic.List[string]]::new()
    $script:owner='lab-a'
    $script:guests=@([pscustomobject]@{vmid=102;name='lab-web';status='running';qmpstatus='running';pid=4102})
    $script:resources=@([pscustomobject]@{vmid=102;name='lab-web';type='qemu';node='lab-a';pool='demo/web'})
    $script:configs=@{'102'=@(@{key='name';value='lab-web'},@{key='digest';value=$digest},
        @{key='smbios1';value="uuid=$uuid"},@{key='serial0';value='socket'})}
    $script:current=[pscustomobject]@{name='lab-web';digest=$digest;smbios1="uuid=$uuid";serial0='socket'}
    $script:failure=''
    $script:beforeRefresh={}
    $script:pick='first'
    $script:shown=@()
    $script:answer=$null
    $script:terminal=@{Kind='Returned';ExitCode=0}
    $script:checkOnly=$false
    $script:width=108
    $script:preflight=0
}
function Get-PmxConsoleBlocker {
    param([switch]$Check,[switch]$Piped)
    $script:preflight++
    if ($Piped -and !$Check) { return 'No interactive terminal' }
    if ($script:checkOnly -and !$Check) { throw 'Unexpected attach preflight' }
}
function Invoke-PmxConsoleQuery {
    param($Operation,$Node,[string[]]$Vmid)
    if ($script:checkOnly -and $Operation -notin 'Node','Guests','Ports') { throw "Unexpected $Operation" }
    if ($Operation -eq 'Node' -and $script:reads.Contains('Guests')) { & $script:beforeRefresh }
    if ($Operation -in 'Ports','Guests','Current' -and $Node -cne $script:owner) { throw 'Wrong owner' }
    $script:reads.Add($Operation)
    $ok=$Operation -ne $script:failure
    switch ($Operation) {
        Node { @{Success=$ok;Data=@([pscustomobject]@{type='node';local=1;name=$script:owner})} }
        Guests { @{Success=$ok;Data=$script:guests} }
        Resources { @{Success=$ok;Data=$script:resources} }
        Ports {
            foreach ($id in $Vmid) {
                $script:reads.Add("VM $id")
                @{Success=($ok -and $script:configs.ContainsKey($id));Data=$script:configs[$id];VmId=$id}
            }
        }
        Current { @{Success=$ok;Data=$script:current;VmId=$Vmid[0]} }
        default { throw "Unexpected read $Operation" }
    }
}
function Get-PmxTextWidth { $script:width }
function Test-PmxCanPick { if ($script:checkOnly) { throw 'Unexpected picker' }; $script:pick -ne 'absent' }
function fzf {
    $script:shown=@($input)
    $global:LASTEXITCODE=0
    switch ($script:pick) {
        first { $script:shown[0] }
        cancel { $global:LASTEXITCODE=130 }
        noMatch { $global:LASTEXITCODE=1 }
        tamper { "102`tother" }
        extra { $script:shown[0];$script:shown[0] }
        default { throw 'Unexpected picker' }
    }
}
function Read-Host {
    if ($null -eq $script:answer) { throw 'Unexpected port prompt' }
    $script:answer
}
function Invoke-PmxConsoleTerminal {
    param($Vmid,$Port)
    if ($script:checkOnly) { throw 'Unexpected terminal' }
    $script:opened.Add("$Vmid $Port")
}
function Get-PmxConsoleTerminalResult { $script:terminal }
function Assert-ConsoleClosed {
    param([string]$Pattern,[scriptblock]$Action={pmx console 102})
    $message=(Get-PoolText $Action) -replace '\s+',' '
    Assert-PmxTest ($script:opened.Count -eq 0 -and $message -match $Pattern) "Expected refusal '$Pattern', received '$message'"
}
Reset-ConsoleFixture
