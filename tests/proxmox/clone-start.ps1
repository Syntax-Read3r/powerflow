param([string]$EvidencePath)
. (Join-Path $PSScriptRoot 'setup-fixture.ps1')
. (Join-Path $root 'platform/linux/adapters/proxmox-management.ps1')
. (Join-Path $root 'platform/linux/first-boot/jobs.ps1')
$HookVolume='local:snippets/powerflow-first-boot'
$uuid='10000000-2222-3333-4444-555555555555'
$key='SHA256:'+('A'*43)
function Get-PmxManagementSession { @{Success=$true;Node='lab-node';Connection=@{Label='lab'};Config=@{Output='table'}} }
$Session=Get-PmxManagementSession
$records=[Collections.Generic.List[string]]::new()
$temp=Join-Path ([IO.Path]::GetTempPath()) ('pmx-jobs-'+[guid]::NewGuid().ToString('N'))
$null=New-Item -ItemType Directory -Path $temp
function Reset-DeploymentFixture {
    param($Case='normal')
    Reset-SetupFixture
    $script:Store=Join-Path $temp ([guid]::NewGuid().ToString('N'))
    $null=New-Item -ItemType Directory -Path $script:Store
    $script:case=$Case
    $script:cfg | Add-Member -NotePropertyName smbios1 -NotePropertyValue "uuid=$uuid"
    $script:cfg | Add-Member -NotePropertyName onboot -NotePropertyValue 0
    $script:cfg | Add-Member -NotePropertyName startup -NotePropertyValue 'order=3'
    $script:sourceCfg=[pscustomobject]@{
        name='lab-base'; digest='b'*40; template=1; scsi0='local-zfs:base-900-disk-0,size=32G'
        smbios1='uuid=20000000-2222-3333-4444-555555555555';agent=1
    }
    if ($Case -eq 'hook') { $script:sourceCfg | Add-Member -NotePropertyName hookscript -NotePropertyValue 'existing' }
    if ($Case -eq 'no-agent') { $script:sourceCfg.agent=$script:cfg.agent=0 }
    $script:prompts=$script:starts=$script:workers=$script:reads=$script:registrations=$script:shows=$script:guestWrites=0
    $script:log=@()
    $script:time=200
    $script:boot='e'*64
    $script:old='lab-base'
    $script:body="127.0.0.1 localhost`n127.0.1.1 lab-base.demo.test lab-base`talias # lab-base`n"
    $script:desired=$script:body.Replace('lab-base.demo.test lab-base','lab-web.demo.test lab-web')
    $script:workerId=$script:approval=$null
}
function Start-Sleep { param($Seconds,$Milliseconds); $script:time+=$Seconds }
function Get-JobTime { $script:time }
function Get-BootIdentity { $script:boot }
function Show-PmxManagedVm { param($Arguments); $script:shows++ }
function Confirm-PmxAmberPlan {
    param($Title,$Fields,$NativeCommand,$Warnings,[switch]$DryRun)
    $script:approval=$Fields
    if ($Title -eq 'CLONE VM' -and $script:approval['First boot'] -and !$Fields['Guest setup']) { throw 'Missing guest review' }
    if ($DryRun) { return $false }
    $script:prompts++
    return $script:case -notin 'declined','unavailable'
}
function Start-JobService {
    param($Record)
    $script:workers++
    $script:workerId=$Record.JobId
    $script:log+='dispatch'
}
function Set-JobHook {
    param($Record,[switch]$Remove)
    if ($Remove) { $script:cfg.PSObject.Properties.Remove('hookscript') }
    else { $script:cfg | Add-Member -NotePropertyName hookscript -NotePropertyValue $HookVolume }
    $script:cfg.digest='c'*40
}
function New-AgentOutput {
    param($Text)
    @{Success=$true;Data=[pscustomobject]@{exited=1;exitcode=0;'out-data'=$Text}}
}
function Invoke-ProxmoxManagementQuery {
    param($Operation,$Connection,$Parameters)
    $data=switch ($Operation) {
        vm-list {
            [pscustomobject]@{type='qemu';vmid=900;name='lab-base';status='stopped';node='lab-node';template=1}
            if ($script:writes -or $script:case -eq 'occupied') { $script:vm }
        }
        vm-config { if ($Parameters.Vmid -eq 900) { $script:sourceCfg } else { $script:cfg } }
        vm-status {
            if ($script:starts -and $script:case -eq 'unknown') { return @{Success=$false} }
            $script:status
        }
        next-id { 4102 }
        storage-list {
            $available=if ($script:case -eq 'capacity' -and $script:prompts) { 39GB }
                elseif ($script:case -eq 'growth-space' -and $script:writes) { 7GB } else { 41GB-$script:prompts }
            [pscustomobject]@{storage='local-zfs';enabled=1;active=1;avail=$available}
        }
        cluster-status { [pscustomobject]@{type='node';local=1;name='lab-node';nodeid=1} }
        resource-pool-list { [pscustomobject]@{poolid='Web/Demo'} }
        first-boot-check {
            if ($script:case -eq 'missing') { return @{Success=$false} }
            @{Version='1';Node='lab-node';Hook=$HookVolume;Available=$true}
        }
        first-boot-status {
            $script:reads++
            if ($script:starts -and $script:case -eq 'disconnect') { throw 'Disconnected' }
            if ($script:starts -and $script:case -eq 'delayed' -and $script:reads -gt 3) { Invoke-FirstBootWorker 4102 $script:workerId }
            $record=Get-FirstBootStatus 4102
            if ($script:reads -eq 2) {
                switch ($script:case) {
                    drift { $script:cfg.memory=2048 }
                    reuse { $script:cfg.smbios1='uuid=30000000-2222-3333-4444-555555555555' }
                    lock { $script:cfg | Add-Member -NotePropertyName lock -NotePropertyValue 'backup' }
                    external { $script:status.status='running'; Start-FirstBootEvent 4102 }
                    wrongjob { $record.JobId='f'*32 }
                }
            }
            $record
        }
        vm-guest-hostname-state {
            if (!$script:workerId -or !$script:starts) { throw 'Guest contacted before first boot' }
            if ($script:case -eq 'timeout' -or ($script:case -eq 'delayed' -and $script:time -lt 206)) { return @{Success=$false;FailureKind='agent-unavailable'} }
            $encodedName=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("$script:old`n"))
            $encodedHosts=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($script:body))
            return New-AgentOutput "Uuid=$uuid`nStatic=$script:old`nRunning=$script:old`nSeal=$('a'*64)`nHostname=$encodedName`nHosts=$encodedHosts`nResolved=1`n"
        }
        vm-guest-fingerprint {
            $fp=if ($script:case -eq 'changed' -and $script:guestWrites) { 'SHA256:'+('B'*43) } else { $key }
            if ($script:case -eq 'missing-key') { return @{Success=$false} }
            return New-AgentOutput "256 $fp demo (ED25519)"
        }
        default { throw "Unexpected query $Operation" }
    }
    @{Success=$true;Data=$data}
}
function Invoke-ProxmoxManagementChange {
    param($Operation,$Connection,$Parameters,[switch]$Preview)
    $tokens=New-PmxManagementChangeTokens $Operation $Parameters
    Assert-PmxTest $tokens.Success "Invalid $Operation arguments"
    if ($Preview) { return @{Success=$true;NativeCommand=($tokens.Tokens -join ' ')} }
    $script:log+=$Operation
    if ($Operation -ne 'vm-clone') { Assert-PmxTest ($Parameters.Vmid -eq 4102) "Unapproved ID $Operation" }
    switch ($Operation) {
        vm-clone {
            Assert-PmxTest ($Parameters.NewVmid -eq 4102 -and $Parameters.SourceVmid -eq 900 -and $Parameters.Full) 'Clone drift'
            $script:writes++
            $script:native=$tokens.Tokens -join ' '
            if ($script:case -eq 'pool') { $script:vm.pool='Web' }
        }
        vm-set-cpu { $script:cfg.cores=$Parameters.Cores }
        vm-set-memory { if ($script:case -ne 'hardware') { $script:cfg.memory=$Parameters.MemoryMiB } }
        vm-disk-grow {
            Assert-PmxTest ($Parameters.Size -ceq '+8G' -and $Parameters.Digest -ceq $script:cfg.digest) 'Growth argument or digest'
            $script:cfg.scsi0=$script:cfg.scsi0.Replace('32G','40G')
        }
        first-boot-register {
            $script:registrations++
            if ($script:case -eq 'registration') { return @{Success=$false} }
            Register-FirstBootJob $Parameters
        }
        first-boot-cancel { Cancel-FirstBootJob $Parameters }
        vm-start {
            $script:starts++
            if ($script:case -eq 'rejected') { return @{Success=$false} }
            $script:status.status='running' # inventory deliberately remains stopped
            if ($script:registrations) {
                Start-FirstBootEvent 4102
                if ($script:case -notin 'delayed','disconnect') {
                    try { Invoke-FirstBootWorker 4102 $script:workerId }
                    catch { [Console]::Error.WriteLine("$_ $($_.ScriptStackTrace)"); throw }
                }
            }
            if ($script:case -eq 'lost') { throw 'Lost response' }
        }
        vm-guest-hostname-sync {
            Assert-PmxTest ($Parameters.Reviewed -ceq (Get-PmxGuestHash $script:desired)) 'Suffix or aliases changed'
            $script:guestWrites++
            $script:old='lab-web'
            $script:body=$script:desired
            return New-AgentOutput "Saved=/var/backups/powerflow-hostname-$($Parameters.Nonce)"
        }
        default { throw "Unexpected write $Operation" }
    }
    @{Success=$true}
}
function Invoke-CloneFixture {
    param($Line)
    $tokens=$Line.Split(' ')
    $raw=Get-FixtureText {pmx vm clone @tokens --json}
    $doc=ConvertFrom-Json -InputObject $raw -ErrorAction Stop
    $calls=if ($script:log.Count) { $script:log -join ' > ' } else { 'none' }
    $records.Add("$script:case | $Line | $($doc.workflow_state) | prompts=$script:prompts clones=$script:writes registrations=$script:registrations starts=$script:starts workers=$script:workers guest-writes=$script:guestWrites | $calls")
    if ($script:cfg.onboot -ne 0 -or $script:cfg.startup -cne 'order=3') { throw 'Autostart changed' }
    $doc
}

$both='900 lab-web --pool Web/Demo --start --first-boot-setup'
$settings="$both --cores 4 --memory 8GiB --grow-by 8G"
try {
    Reset-DeploymentFixture
    $doc=Invoke-CloneFixture '900 lab-web'
    Assert-PmxEqual @('vm-clone') $script:log 'S01 stopped'
    Reset-DeploymentFixture
    $doc=Invoke-CloneFixture '900 lab-web --first-boot-setup'
    Assert-PmxTest ($doc.setup_registered -and $doc.setup_state -eq 'pending' -and !$script:starts) "S02 $($doc.reason)"
    $preview=Get-FixtureText {pmx vm first-boot cancel 4102 --dry-run}
    Assert-PmxTest ((Read-JobRecord 4102).State -eq 'pending') 'Cancel preview wrote state'
    $cancel=Get-FixtureText {pmx vm first-boot cancel 4102 --json} | ConvertFrom-Json
    Assert-PmxTest ($cancel.result.State -eq 'cancelled' -and !$script:cfg.hookscript) 'Guarded cancel'
    Reset-DeploymentFixture no-agent
    $doc=Invoke-CloneFixture '900 lab-web --start'
    Assert-PmxTest ($doc.start_verified -and !$script:registrations -and $script:starts -eq 1) 'S03 start only'
    foreach ($form in $both,'lab-base 4102 lab-web --first-boot-setup --start','--source 900 --new-vmid auto --name lab-web --start --first-boot-setup',
        '--source-vmid 900 --name lab-web --vmid 4102 --first-boot-setup --start',$settings) {
        Reset-DeploymentFixture
        $doc=Invoke-CloneFixture $form
        Assert-PmxTest ($doc.workflow_state -ceq 'success' -and $doc.hostname -ceq 'lab-web' -and $doc.fingerprint -ceq $key -and
            $script:prompts -eq 1 -and $script:workers -eq 1 -and $script:guestWrites -eq 1) "S04/05 $form $($doc.reason) $($doc.diagnostic.reason) $($script:log)"
        if ($form -eq $both) { Assert-PmxEqual 'qm clone 900 4102 --name lab-web --full 1 --pool Web/Demo' $script:native 'Native clone' }
    }
    Assert-PmxEqual @('vm-clone','vm-set-cpu','vm-set-memory','vm-disk-grow','first-boot-register','vm-start','dispatch','vm-guest-hostname-sync') $script:log 'S07 order'
    $script:boot='d'*64
    Start-FirstBootEvent 4102
    Invoke-FirstBootWorker 4102 $script:workerId
    $again=Get-FixtureText {pmx vm first-boot status 4102 --json} | ConvertFrom-Json
    Assert-PmxTest (!$again.result.Current -and $script:workers -eq 1 -and $script:guestWrites -eq 1) 'S12 replay'
    foreach ($form in "$both --start","$both --first-boot-setup","$both false",'900 lab-web --start=1','900 4102 lab-web --vmid 5000 --start',
        '900 --start false','900 lab-web --vmid 4102 --new-vmid 5000 --start') {
        Reset-DeploymentFixture
        $doc=Invoke-CloneFixture $form
        Assert-PmxTest ($doc.workflow_state -eq 'refused' -and !$script:log -and !$script:prompts) "S06 $form"
    }
    Reset-DeploymentFixture
    $doc=Invoke-CloneFixture "$settings --dry-run --explain --show-native"
    Assert-PmxTest (!$doc.result -and $doc.workflow_state -eq 'preview' -and !$script:log -and $doc.plan.actions.Count -eq 8 -and
        $doc.plan.native[0] -match '^qm clone 900 4102' -and $doc.plan.native[1] -ceq 'qm start 4102') 'Preview'
    foreach ($scenario in 'occupied','declined','unavailable','no-agent','missing','capacity','hook') {
        Reset-DeploymentFixture $scenario
        $doc=Invoke-CloneFixture $settings
        Assert-PmxTest (!$script:log -and $doc.workflow_state -in 'cancelled','refused') "S06/08 $scenario"
    }
    foreach ($scenario in 'hardware','growth-space','pool','registration','reuse','drift','lock','external','wrongjob') {
        Reset-DeploymentFixture $scenario
        $doc=Invoke-CloneFixture $settings
        Assert-PmxTest (!$script:starts -and $script:writes -eq 1 -and $doc.workflow_state -ne 'success' -and $doc.recovery.Count -ge 2) "S07-09 $scenario"
        if ($scenario -in 'hardware','growth-space') { Assert-PmxTest (!$script:registrations -and 'vm-disk-grow' -notin $script:log) 'Growth or registration after hardware failure' }
    }
    foreach ($scenario in 'delayed','disconnect','lost','rejected','unknown','timeout','changed','missing-key','duplicate','matching') {
        Reset-DeploymentFixture $scenario
        if ($scenario -eq 'matching') { $script:old='lab-web'; $script:body=$script:desired }
        if ($scenario -eq 'duplicate') { Save-JobRecord @{Vmid=4000;JobId='f'*32;Fingerprint=$key} }
        $doc=Invoke-CloneFixture $both
        Assert-PmxTest ($script:starts -eq 1 -and $script:workers -le 1 -and $script:guestWrites -le 1) "S10/11 repeated mutation $scenario"
        Assert-PmxTest (($doc.workflow_state -eq 'success') -eq ($scenario -in 'delayed','matching')) "S10/11 $scenario $($doc.reason)"
        switch ($scenario) {
            disconnect {
                Invoke-FirstBootWorker 4102 $script:workerId
                $script:case='reconnect'
                $read=Get-FixtureText {pmx vm first-boot status 4102 --json} | ConvertFrom-Json
                Assert-PmxTest ($read.result.State -eq 'complete' -and $script:guestWrites -eq 1) 'Worker did not survive disconnect'
            }
            timeout { Assert-PmxTest ($doc.setup_state -ceq 'timeout' -and !$script:guestWrites) 'Agent timeout' }
            changed { Assert-PmxTest ($doc.fingerprint_state -ceq 'changed' -and $doc.hostname_state -eq 'verified') 'Changed key' }
            matching { Assert-PmxTest (!$script:guestWrites -and $doc.fingerprint_state -eq 'verified') 'Already matching name' }
            duplicate { Assert-PmxTest (!$script:guestWrites -and $doc.fingerprint_state -eq 'duplicate') 'Duplicate key' }
            rejected { Assert-PmxTest ($doc.power_state -eq 'stopped' -and $doc.recovery.Count -eq 3) 'Pending recovery' }
            lost { Assert-PmxTest ($doc.start_verified -and $doc.power_state -eq 'running') 'Lost start reply' }
        }
    }
    Reset-DeploymentFixture
    $screen=Get-FixtureText {pmx vm clone 900 lab-web --pool Web/Demo --start --first-boot-setup --show}
    Assert-PmxTest ($screen.Contains($key) -and $screen -match 'Complete' -and $script:shows -eq 1) 'Stage output'
    Reset-DeploymentFixture
    $doc=Invoke-CloneFixture '900 lab-web --grow-by 8G'
    Assert-PmxTest ($doc.workflow_verified -and !$script:starts -and !$script:registrations) 'Stopped disk growth'
    Reset-DeploymentFixture
    . (Join-Path $pmx 'shared.ps1')
    $review=Get-FixtureText {pmx vm clone lab-base lab-web --pool Web/Demo --start --first-boot-setup --cores 4 --memory 8G --grow-by 8G --dry-run --show-native --explain}
    Assert-PmxTest ($review -match 'qm start 4102' -and $review -match 'qm clone 900 4102' -and $review -match '180-second' -and !$script:log) 'Real preview missing stages'
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) {
        $doc=Invoke-CloneFixture $both
        Assert-PmxTest ($doc.workflow_state -eq 'cancelled' -and !$script:log) 'Unavailable approval must emit one clean document and write nothing'
    }
    if ($EvidencePath) {
        $records | Set-Content -LiteralPath (Join-Path $EvidencePath 'verification-clone-start.txt')
        @('Dry run with optional hardware edits',$review,'','Combined mock run with default hardware and simulated approval',
            ($screen -replace 'powerflow-hostname-[a-f0-9]{32}','powerflow-hostname-<job-id>')) | Set-Content -LiteralPath (Join-Path $EvidencePath 'verification-preview.txt')
    }
    Write-PmxTestPass 'S01-S12 clone, configure, one-shot worker, status, cancellation, recovery and replay'
} finally {
    if ((Resolve-Path -LiteralPath $temp).Path -eq $temp -and (Split-Path $temp -Leaf) -match '^pmx-jobs-[a-f0-9]{32}$') {
        Remove-Item -LiteralPath $temp -Force -Recurse
    }
}
