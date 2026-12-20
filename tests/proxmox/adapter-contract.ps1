. (Join-Path $PSScriptRoot 'test-helpers.ps1')

function Get-PmxAdapterTokenFixture {
    param([Parameter(Mandatory)][string]$AdapterPath)

    . $AdapterPath
    $digest = 'a' * 40
    $fixture = [ordered]@{}
    $fixture['version'] = @(New-PmxManagementQueryTokens version @{}).Tokens
    $fixture['node-status'] = @(New-PmxManagementQueryTokens node-status @{ Node = 'pve1' }).Tokens
    $fixture['vm-config'] = @(New-PmxManagementQueryTokens vm-config @{ Vmid = 101; Node = 'pve1'; Current = $false }).Tokens
    $fixture['current'] = @(New-PmxManagementQueryTokens vm-config @{ Vmid = 101; Node = 'pve1'; Current = $true }).Tokens
    $fixture['internal-default'] = @(New-PmxManagementQueryTokens vm-config @{ Vmid = 101; Node = 'pve1' }).Tokens
    $fixture['fingerprint'] = @(New-PmxManagementQueryTokens vm-guest-fingerprint @{ Vmid = 101; Node = 'pve1' }).Tokens
    $fixture['project'] = @(New-PmxManagementChangeTokens vm-clone @{ SourceVmid = 9000; NewVmid = 101; Name = 'app-01'; Pool = 'Web/Demo' }).Tokens
    $fixture['vm-guest-network'] = @(New-PmxManagementQueryTokens vm-guest-network @{ Vmid = 101; Node = 'pve1' }).Tokens
    foreach ($guestOperation in @('vm-guest-whoami','vm-guest-os','vm-guest-uptime','vm-guest-hostname','vm-guest-static-hostname','vm-guest-kernel','vm-guest-routes','vm-guest-routes6','vm-guest-dns')) {
        $fixture[$guestOperation] = @(New-PmxManagementQueryTokens $guestOperation @{ Vmid = 101; Node = 'pve1' }).Tokens
    }
    $fixture['rename'] = @(New-PmxManagementChangeTokens vm-rename @{ Vmid = 101; Node = 'pve1'; Name = 'app-01'; Digest = 'a'*40 }).Tokens
    $fixture['snapshot-list'] = @(New-PmxManagementQueryTokens snapshot-list @{ Vmid = 101; Node = 'pve1' }).Tokens
    $fixture['clone'] = @(New-PmxManagementChangeTokens vm-clone @{ SourceVmid = 9000; NewVmid = 101; Name = 'app-01'; Full = $true }).Tokens
    $fixture['cpu'] = @(New-PmxManagementChangeTokens vm-set-cpu @{ Vmid = 101; Cores = 4; Digest = $digest }).Tokens
    $fixture['memory'] = @(New-PmxManagementChangeTokens vm-set-memory @{ Vmid = 101; MemoryMiB = 4096; Digest = $digest }).Tokens
    $fixture['disk'] = @(New-PmxManagementChangeTokens vm-disk-grow @{ Vmid = 101; Disk = 'scsi0'; Size = '+16G'; Digest = $digest }).Tokens
    $fixture['start'] = @(New-PmxManagementChangeTokens vm-start @{ Vmid = 101 }).Tokens
    $owner=@{Vmid=4102;Node='lab-node'}
    $job=$owner+@{JobId='b'*32;Uuid='10000000-2222-3333-4444-555555555555';Digest=$digest}
    $fixture.check=(New-PmxManagementQueryTokens first-boot-check $owner).Tokens
    $fixture.status=(New-PmxManagementQueryTokens first-boot-status $owner).Tokens
    $fixture.cancel=(New-PmxManagementChangeTokens first-boot-cancel $job).Tokens
    $fixture.register=(New-PmxManagementChangeTokens first-boot-register ($job+@{Name='lab-web';Pool='Web/Demo'})).Tokens
    Assert-PmxTest (!(New-PmxManagementChangeTokens first-boot-register ($job+@{Name='lab-web';Pool='A;id'})).Success) 'Unsafe job pool'
    Assert-PmxTest (!(New-PmxManagementQueryTokens first-boot-worker $owner).Success) 'Client dispatched worker'
    Assert-PmxTest (!(New-PmxManagementQueryTokens first-boot-cancel $job).Success) 'Read issued cancellation'
    Assert-PmxTest (!(New-PmxManagementChangeTokens vm-start @{Vmid=4102;Setup=$true}).Success) 'Setup reached qm start'
    $fixture['shutdown'] = @(New-PmxManagementChangeTokens vm-shutdown @{ Vmid = 101 }).Tokens
    $fixture['snapshot'] = @(New-PmxManagementChangeTokens snapshot-create @{ Vmid = 101; Name = 'before_upgrade' }).Tokens
    return $fixture
}

$windowsPath = (Resolve-Path (Join-Path $PSScriptRoot '..' '..' 'platform' 'windows' 'adapters' 'proxmox-management.ps1')).Path
$linuxPath = (Resolve-Path (Join-Path $PSScriptRoot '..' '..' 'platform' 'linux' 'adapters' 'proxmox-management.ps1')).Path
$windows = Get-PmxAdapterTokenFixture $windowsPath
$linux = Get-PmxAdapterTokenFixture $linuxPath

Assert-PmxEqual $windows $linux 'Windows and Linux Proxmox management adapters produce different allow-listed tokens.'
Assert-PmxEqual @('qm','start','101') $linux.start 'Start tokens'
Assert-PmxEqual @('/usr/local/lib/powerflow-first-boot/control','register','4102','lab-node',('b'*32),'10000000-2222-3333-4444-555555555555',('a'*40),'lab-web','Web/Demo') $linux.register 'Registration arguments'
Assert-PmxEqual @('qm', 'clone', '9000', '101', '--name', 'app-01', '--full', '1') $linux['clone'] `
    'Clone token sequence is incorrect.'
Assert-PmxEqual @('qm', 'disk', 'resize', '101', 'scsi0', '+16G', '--digest', ('a' * 40)) $linux['disk'] `
    'Disk-growth token sequence is incorrect.'
Assert-PmxEqual @('pvesh','get','/nodes/pve1/qemu/101/config','--current','1','--output-format','json') $linux.current 'Current mode'
Assert-PmxEqual $linux.current $linux['internal-default'] 'Internal change checks must use current config'
Assert-PmxEqual @('qm','clone','9000','101','--name','app-01','--full','1','--pool','Web/Demo') $linux.project 'Pool argument list'
Assert-PmxEqual '/etc/ssh/ssh_host_ed25519_key.pub' $linux.fingerprint[-1] 'Public key only'
Assert-PmxEqual @('pvesh', 'get', '/nodes/pve1/qemu/101/config', '--output-format', 'json') $linux['vm-config'] `
    'Desired VM config query should not include --current.'
Assert-PmxEqual @('qm', 'guest', 'cmd', '101', 'network-get-interfaces') $linux['vm-guest-network'] `
    'VM-agent network query token sequence is incorrect.'
Assert-PmxEqual @('qm','guest','exec','101','--timeout','15','--','/usr/bin/id') $linux['vm-guest-whoami'] 'Agent read tokens must be fixed.'
Assert-PmxEqual @('pvesh','set','/nodes/pve1/qemu/101/config','--name','app-01','--digest',('a'*40)) $linux['rename'] 'VM rename must target the node and include the digest.'

. $linuxPath
foreach ($bad in @(
    (New-PmxManagementQueryTokens node-status @{ Node = 'pve1;id' }),
    (New-PmxManagementQueryTokens vm-list @{ Command = 'id' }),
    (New-PmxManagementQueryTokens vm-guest-network @{ Vmid = '101;id'; Node = 'pve1' }),
    (New-PmxManagementQueryTokens vm-guest-whoami @{ Vmid = 101; Node = 'pve1'; Command = '/bin/sh' }),
    (New-PmxManagementChangeTokens vm-rename @{ Vmid = 101; Node = 'pve1'; Name = 'app' }),
    (New-PmxManagementChangeTokens vm-clone @{ SourceVmid = 9000; NewVmid = 101; Name = 'app;id'; Full = $true }),
    (New-PmxManagementChangeTokens vm-disk-grow @{ Vmid = 101; Disk = 'scsi0;id'; Size = '+1G' }),
    (New-PmxManagementChangeTokens snapshot-create @{ Vmid = 101; Name = "snap`nname" }),
    (New-PmxManagementChangeTokens exec @{ Command = 'id' })
)) {
    Assert-PmxTest (-not $bad.Success) 'Management adapter accepted an unexpected or hostile operation/value.'
}
$agentUnavailable = Get-PmxManagementVmAgentFailure ([pscustomobject]@{ Error = 'QEMU guest agent is not running' })
$agentTimeout = Get-PmxManagementVmAgentFailure ([pscustomobject]@{ Error = 'guest agent command timed out' })
Assert-PmxTest ($agentUnavailable.Kind -ceq 'agent-unavailable' -and $agentTimeout.Kind -ceq 'timeout') `
    'VM-agent adapter failures were not categorized safely.'
Write-PmxTestPass 'allow-listed local/SSH adapter token contract and hostile-input rejection'
