# Disposable records only. No real connection or guest transport.
. (Join-Path $PSScriptRoot 'test-helpers.ps1')
$root=(Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$pmx=Join-Path $root 'components/proxmox'
function Register-PFCommand {}
foreach ($part in 'shared','resource-readings','disk-model','vm-read','vm-config','network-config-model','id-catalog','resource-pool-catalog','clone-plan','vm-change','clone-deployment','first-boot',
    'guest-catalog','guest-connection','guest-change','guest-agent','guest','help','command') {
    . (Join-Path $pmx "$part.ps1")
}
function Get-PmxManagementSession {
    [pscustomobject]@{ Success=$true; Node='lab-node'; Config=@{Output=$script:mode}; Connection=@{Label='lab'} }
}
function Get-FixtureText {
    param([scriptblock]$Run)
    # Write-PmxField emits the label and value separately on the same line.
    $buffer=[Text.StringBuilder]::new()
    foreach ($record in (& $Run 6>&1)) {
        [void]$buffer.Append([string]$record)
        if (!$record.MessageData.NoNewLine) { [void]$buffer.AppendLine() }
    }
    $buffer.ToString().TrimEnd()
}
function Write-PmxAuditRecord { param($Outcome); $script:audit=$Outcome }
function Read-Host { throw 'Real prompt' }
function Invoke-ProxmoxManagementChange { throw 'Unexpected change' }
function Reset-SetupFixture {
    $script:mode='table'
    $script:vm=[pscustomobject]@{type='qemu';vmid=4102;name='lab-web';node='lab-node';status='stopped';pool='Web/Demo'}
    $script:cfg=[pscustomobject]@{
        name='lab-web'; agent=1; boot='order=scsi0;ide2;net0'; cores=2; cpu='x86-64-v2-AES'; sockets=1
        memory=4096; ide2='none,media=cdrom'; scsi0='local-zfs:vm-4102-disk-1,discard=on,iothread=1,size=32G'
        net0='virtio=02:00:00:00:00:01,bridge=vmbr0,firewall=1'; digest=('a'*40)
    }
    $script:status=[pscustomobject]@{status='stopped';uptime=0}
    $script:writes=0
    $script:audit=''
}
Reset-SetupFixture
