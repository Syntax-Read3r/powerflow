# Entrypoint for the explicitly installed node helper. Never import the user's profile.
$ErrorActionPreference='Stop'
$ProgressPreference='SilentlyContinue'
$lib='/usr/local/lib/powerflow-first-boot'
$Store='/var/lib/powerflow/first-boot'
$HookVolume='local:snippets/powerflow-first-boot'
$snippet='/var/lib/vz/snippets/powerflow-first-boot'
. "$lib/platform/common/guest-ssh.ps1"
. "$lib/platform/linux/adapters/proxmox-management.ps1"
foreach ($part in 'shared','disk-model','vm-read','guest-connection','guest-change','guest-agent','guest','resource-pool-catalog','clone-plan','clone-deployment') {
    . "$lib/components/proxmox/$part.ps1"
}
. "$PSScriptRoot/jobs.ps1"

function Get-PmxManagementSession { $Session }

function Set-JobHook {
    param($Record,[switch]$Remove)
    $options=if ($Remove) { '--delete','hookscript' } else { '--hookscript',$HookVolume }
    $qm=Get-Command qm -CommandType Application | Select-Object -First 1
    $run=Invoke-PmxGuestProcess -Executable $qm.Source -Arguments (
        @('set',"$($Record.Vmid)") + $options + @('--digest',$Record.Digest))
    if (!$run.Success) { throw 'Hook change unconfirmed.' }
}

function Start-JobService {
    param($Record)
    $run=Invoke-PmxGuestProcess -Executable '/usr/bin/systemd-run' -Arguments @(
        '--no-block','--collect','--quiet','--property=RuntimeMaxSec=240','--property=UMask=0077',
        "--unit=powerflow-first-boot-$($Record.JobId)","$lib/control",'worker',"$($Record.Vmid)",$Record.JobId)
    if (!$run.Success) { throw 'Service dispatch failed.' }
}

function Assert-Installation {
    if (!(Test-Path /run/systemd/system) -or !(Test-Path /usr/bin/systemd-run) -or
        !(Resolve-PmxManagementAdapterConnection $Session.Connection).Success) { throw 'Missing dependencies.' }
    foreach ($dir in '/var','/var/lib','/var/lib/vz','/var/lib/vz/snippets','/var/lib/powerflow','/usr','/usr/local','/usr/local/lib') {
        if ((Get-Item -LiteralPath $dir).LinkType -or (& stat -c '%u:%a' -- $dir) -cnotmatch '^0:[0-7][0145][0145]$') { throw 'Unsafe directory.' }
    }
    foreach ($item in $lib,"$lib/control",$Store,$snippet) {
        if ((Get-Item -LiteralPath $item).LinkType -or (& stat -c '%u:%a' -- $item) -cne '0:700') { throw 'Unsafe installation.' }
    }
    if ((Get-FileHash -LiteralPath $snippet).Hash -cne (Get-FileHash -LiteralPath "$lib/hook").Hash -or
        (& pvesm path $HookVolume) -cne $snippet -or $LASTEXITCODE -ne 0) { throw 'Wrong snippet.' }
    $storage=& pvesm status --storage local --content snippets
    if ($LASTEXITCODE -ne 0 -or !($storage -match '^\s*local\s+dir\s+active\s+')) { throw 'Snippets unavailable.' }
}

try {
    $verb,$id,$node,$jobId,$uuid,$digest,$name,$pool=$args
    if (!(Test-PmxManagementRoot) -or !(Test-PmxVmId $id) -or $args.Count -gt 8) { throw 'Invalid request.' }
    $owner=[Environment]::MachineName.Split('.')[0]
    $Session=@{Success=$true;Node=$owner;Connection=@{Transport='local';Label='owner'};Config=@{}}
    if ($verb -ceq 'hook' -and $args.Count -eq 2) { Start-FirstBootEvent $id; exit 0 }
    if ($verb -ceq 'worker' -and $args.Count -eq 3 -and $node -cmatch '\A[0-9a-f]{32}\z') {
        Invoke-FirstBootWorker $id $node
        exit 0
    }
    if ($node -cne $owner) { throw 'Wrong owner.' }
    $request=@{Vmid=$id;Node=$node}
    $change=$verb -cin 'register','cancel'
    if ($change) { $request+=@{JobId=$jobId;Uuid=$uuid;Digest=$digest} }
    if ($verb -ceq 'register') {
        $request.Name=$name
        if ($pool) { $request.Pool=$pool }
    }
    $tokens=New-PmxFirstBootTokens "first-boot-$verb" $request -Change:$change
    if (!$tokens.Success -or $args.Count -ne ($tokens.Tokens.Count-1)) { throw 'Invalid arguments.' }
    if ($verb -cin 'check','register') { Assert-Installation }
    $response=switch ($verb) {
        check { @{Version='1';Node=$owner;Hook=$HookVolume;Available=(Test-JobSlot $id)} }
        register { Register-FirstBootJob $request; @{Registered=$true} }
        cancel { Cancel-FirstBootJob $request; @{Cancelled=$true} }
        status { Get-FirstBootStatus $id }
    }
    $response | ConvertTo-Json -Compress
} catch {
    [Console]::Error.WriteLine('Unable to confirm first-boot operation. Inspect the owner and protected job.')
    exit 1
}
