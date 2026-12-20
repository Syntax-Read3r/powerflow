param([string]$EvidencePath)
. (Join-Path $PSScriptRoot 'setup-fixture.ps1')
$evidence=@()
$fingerprint='SHA256:'+('A'*43)
$uuid='10000000-2222-3333-4444-555555555555'
$writeArgs=@{Vmid=4102;Node='lab-node';Old='lab-base';Next='lab-web';Seal=('a'*64);Reviewed=('b'*64);Nonce=('d'*32);Fingerprint=$fingerprint}
function Invoke-PmxGuestProcess {
    param($Executable,$Arguments,$TimeoutSeconds)
    $script:captured=$Arguments
    @{Success=$true;Output='{"exitcode":0,"exited":1,"out-data":"fixture"}';ExitCode=0}
}
foreach ($os in 'linux','windows') {
    . (Join-Path $root "platform/$os/adapters/proxmox-management.ps1")
    $readArgs=@{Vmid=4102;Node='lab-node'}
    $keyTokens=(New-PmxManagementQueryTokens vm-guest-fingerprint $readArgs).Tokens
    Assert-PmxEqual @('qm','guest','exec','4102','--timeout','15','--','/usr/bin/ssh-keygen','-l','-E','sha256','-f','/etc/ssh/ssh_host_ed25519_key.pub') $keyTokens "Fixed key tokens $os"
    $evidence+="$os  "+($keyTokens|ConvertTo-Json -Compress)
    $tokens=New-PmxManagementChangeTokens vm-guest-hostname-sync $writeArgs
    Assert-PmxTest ($tokens.Success -and $tokens.Tokens.Count -eq 19 -and $tokens.Tokens[14] -ceq 'lab-web') 'Invalid write boundary'
    foreach ($k in $writeArgs.Keys) {
        $bad=$writeArgs.Clone()
        $bad[$k]="$($bad[$k]);id"
        Assert-PmxTest (!(New-PmxManagementChangeTokens vm-guest-hostname-sync $bad).Success) "Injection $k"
    }
    Assert-PmxTest (!(New-PmxManagementQueryTokens vm-guest-fingerprint ($readArgs+@{Path='/tmp/key'})).Success -and
        !(New-PmxManagementQueryTokens vm-guest-hostname-sync $writeArgs).Success -and
        !(New-PmxManagementChangeTokens vm-guest-hostname-sync ($writeArgs+@{Script='id'})).Success) 'Arbitrary setup command'
    foreach ($transport in 'local','ssh') {
        $connection=@{Transport=$transport;Target='lab';Label='lab';Port=22;SshPath='fake';QmPath='fake'}
        foreach ($operation in $tokens,(New-PmxManagementQueryTokens vm-guest-hostname-state $readArgs)) {
            $run=Invoke-PmxManagementNative $connection $operation.Tokens
            Assert-PmxTest ($run.Success -and $run.NativeCommand -notmatch 'bash|set -e|sha256sum|ssh-keygen' -and $run.NativeCommand -match 'hostname') 'Script leaked'
            $program=$operation.Tokens[11]
            $index=[array]::IndexOf($script:captured,'-c')+1
            Assert-PmxEqual $(if ($transport -eq 'ssh') { "'$program'" } else { $program }) $script:captured[$index] 'Script must remain one argument'
            Assert-PmxTest ((ConvertFrom-PmxGuestAgentExec (ConvertFrom-PmxAgentSetupReply $run)).Success) 'Completed guest response'
        }
    }
    foreach ($outer in '[]','not-json','banner {"exited":1}','{"exited":1} extra') {
        Assert-PmxTest (!(ConvertFrom-PmxAgentSetupReply @{Success=$true;StdOut=$outer}).Success) 'Malformed response accepted'
    }
}
function Reset-AgentCase {
    param([string]$Case='normal')
    Reset-SetupFixture
    $script:case=$Case
    $script:vm.status=$script:status.status='running'
    $script:cfg | Add-Member -NotePropertyName smbios1 -NotePropertyValue "uuid=$uuid"
    $script:old='lab-base'
    $script:body="127.0.0.1 localhost`n  127.0.1.1`tlab-base  alias # lab-base PRIVATE-MARKER`n::1 localhost`n"
    $script:desired=$script:body.Replace("`tlab-base ","`tlab-web ")
    $script:prompts=$script:stateReads=$script:keyReads=0
}
function Get-PmxGuestLinkStore { throw 'Unexpected guest link access' }
function Invoke-PmxGuestSsh { throw 'Unexpected SSH' }
function New-AgentReply {
    param([string]$Text,[int]$Code=0)
    @{Success=$true;Data=[pscustomobject]@{exited=1;exitcode=$Code;'out-data'=$Text}}
}
function Invoke-ProxmoxManagementQuery {
    param($Operation,$Connection,$Parameters)
    switch ($Operation) {
        vm-list {
            if ($script:case -eq 'ambiguous') { return @{Success=$true;Data=@($script:vm,$script:vm)} }
            return @{Success=$true;Data=$script:vm}
        }
        vm-config { return @{Success=$true;Data=$script:cfg} }
        vm-status { return @{Success=$true;Data=$script:status} }
        vm-guest-static-hostname { return New-AgentReply $script:old }
        vm-guest-hostname { return New-AgentReply $script:old }
        vm-guest-fingerprint {
            $script:keyReads++
            if ($script:case -eq 'missing' -or ($script:writes -and $script:case -eq 'missing-after')) { return New-AgentReply 'PRIVATE-MARKER' 1 }
            if ($script:case -eq 'malformed') { return New-AgentReply "256 $fingerprint x (ED25519)`nPRIVATE-MARKER" }
            $fp=if (($script:prompts -and $script:case -eq 'key-drift') -or ($script:writes -and $script:case -eq 'key-changed')) { 'SHA256:'+('B'*43) } else { $fingerprint }
            return New-AgentReply "256 $fp PRIVATE-MARKER-$script:keyReads (ED25519)`n"
        }
        vm-guest-hostname-state {
            $script:stateReads++
            if ($script:case -eq 'cloud') { return New-AgentReply '' 42 }
            if ($script:case -eq 'symlink') { return New-AgentReply '' 43 }
            if ($script:case -eq 'permission') { return @{Success=$false;FailureKind='permission-denied';Error='PRIVATE-MARKER'} }
            if ($script:case -eq 'agent-down') { return @{Success=$false;FailureKind='agent-unavailable'} }
            $name=$script:old
            $seal=if ($script:case -eq 'file-drift' -and $script:prompts) { 'b'*64 } else { 'a'*64 }
            $id=if ($script:case -eq 'wrong-uuid') { 'different' } else { $uuid }
            $resolved=if ($script:case -eq 'dns' -and $script:writes) {0} else {1}
            $encodedName=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("$name`n"))
            $encodedHosts=[Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($script:body))
            return New-AgentReply "Uuid=$id`nStatic=$name`nRunning=$name`nSeal=$seal`nHostname=$encodedName`nHosts=$encodedHosts`nResolved=$resolved`n"
        }
        default { throw "Unexpected operation $Operation" }
    }
}
function Invoke-ProxmoxManagementChange {
    param($Operation,$Connection,$Parameters)
    $script:writes++
    $script:submitted=$Parameters
    if ($script:case -notin 'failed','pending') { $script:old='lab-web';$script:body=$script:desired }
    switch ($script:case) {
        failed {return New-AgentReply 'PRIVATE-MARKER' 1}
        pending {return @{Success=$true;Data=[pscustomobject]@{pid=12}}}
        signal {return @{Success=$true;Data=[pscustomobject]@{exited=1;signal=9;exitcode=0}}}
        truncated {return @{Success=$true;Data=[pscustomobject]@{exited=1;exitcode=0;'out-truncated'=1}}}
        timeout {return @{Success=$false;FailureKind='timeout'}}
        lost {throw 'PRIVATE-MARKER'}
        default {return New-AgentReply "Saved=/var/backups/powerflow-hostname-$($Parameters.Nonce)`n"}
    }
}

Reset-AgentCase
$mismatch=Get-FixtureText {pmx guest 4102 hostname check --via agent}
Assert-PmxTest ($mismatch -match 'mismatch' -and $mismatch -match 'lab-base') 'Pre-SSH name comparison'
$read=pmx guest lab-web ssh fingerprint --via agent --json | ConvertFrom-Json
$keyTable=Get-FixtureText {pmx guest 4102 ssh fingerprint --via agent --show-native}
Assert-PmxTest ($read.state -eq 'read' -and $read.data.KeyType -ceq 'ED25519' -and $read.data.Bits -eq 256 -and $read.data.Node -eq 'lab-node' -and
    $read.data.Fingerprint -ceq $fingerprint -and $keyTable.Contains($fingerprint) -and $keyTable -notmatch 'PRIVATE-MARKER') 'Public fingerprint'
foreach ($bad in 'missing','malformed') {
    Reset-AgentCase $bad
    $text=Get-FixtureText {pmx guest 4102 ssh fingerprint --via agent --json}
    Assert-PmxTest (($text|ConvertFrom-Json).state -eq 'unavailable' -and $text -notmatch 'PRIVATE-MARKER') "Fingerprint $bad"
}
Reset-AgentCase
$preview=Get-FixtureText {pmx guest 4102 hostname sync --via agent --dry-run --show-native}
Assert-PmxTest ($preview -match '127.0.1.1 lab-base' -and $preview -match '127.0.1.1 lab-web' -and $preview -match 'privileged' -and
    $preview -notmatch 'PRIVATE-MARKER|sha256sum' -and !$script:writes) 'Dry run'
function Confirm-PmxAmberPlan {
    $script:prompts++
    switch ($script:case) {
        decline {return $false}
        owner {$script:vm.node='other'}
        digest {$script:cfg=$script:cfg.PSObject.Copy();$script:cfg.digest='c'*40}
        changed-name {$script:vm.name='other'}
    }
    return $true
}
foreach ($bad in 'decline','stopped','locked','disabled','template','permission','cloud','symlink','agent-down','ambiguous','wrong-uuid','malformed-file','managed',
    'duplicate','matches-but-invalid','owner','digest','changed-name','file-drift','key-drift','wrong-node') {
    Reset-AgentCase $bad
    switch ($bad) {
        stopped {$script:status.status='stopped'}
        locked {$script:cfg|Add-Member -NotePropertyName lock -NotePropertyValue backup}
        disabled {$script:cfg.agent='enabled=0'}
        template {$script:vm|Add-Member -NotePropertyName template -NotePropertyValue 1}
        wrong-node {$script:vm.node='other'}
        managed {$script:body+="# managed by cloud-init`n"}
        malformed-file {$script:body+=[char]0}
        duplicate {$script:body+="127.0.1.1 another`n"}
        matches-but-invalid {$script:old='lab-web'}
    }
    $text=Get-FixtureText {pmx guest lab-web hostname sync --via agent}
    Assert-PmxTest (!$script:writes -and $text -match 'refused|cancelled' -and $text -notmatch 'PRIVATE-MARKER') "Unsafe $bad $text"
}
Reset-AgentCase
$applied=Get-FixtureText {pmx guest 4102 hostname sync --via agent}
Assert-PmxTest ($script:writes -eq 1 -and $script:audit -eq 'verified' -and $script:stateReads -eq 3 -and $script:keyReads -eq 3 -and
    $script:submitted.Reviewed -ceq (Get-PmxGuestHash $script:desired) -and $applied -match '/var/backups/powerflow-hostname-' -and
    $applied -notmatch 'PRIVATE-MARKER' -and (New-PmxManagementChangeTokens vm-guest-hostname-sync $script:submitted).Success) "Confirmed operation $applied"
$repeat=Get-FixtureText {pmx guest 4102 hostname sync --via agent}
Assert-PmxTest ($script:writes -eq 1 -and $script:prompts -eq 1 -and $repeat -match 'unchanged') 'Repeated write'
$reopened=Get-FixtureText {pmx guest lab-web hostname check --via agent}
Assert-PmxTest ($reopened -match 'Assessment\s+match' -and $reopened -notmatch 'lab-base') 'Reopened name comparison'
$evidence+=@('',$mismatch,'',$keyTable,'',$preview,'',$applied,'',$reopened,'',$repeat,'','Preview and 20 refusal or cancellation cases each made zero writes.',
    'Verified sync made one write, three state reads and three key reads. Repeating it made zero additional writes.')
foreach ($bad in 'failed','pending','timeout','signal','truncated','lost','dns','key-changed','missing-after','missing') {
    Reset-AgentCase $bad
    $text=Get-FixtureText {pmx guest 4102 hostname sync --via agent}
    $state=if ($bad -in 'key-changed','missing-after','missing') {'warning'} else {'uncertain'}
    Assert-PmxTest ($script:writes -eq 1 -and $script:stateReads -eq 3 -and $script:audit -eq $state -and
        $text -match '/var/backups/' -and $text -notmatch 'PRIVATE-MARKER') "Unverified $bad $text"
    if ($bad -eq 'key-changed') { Assert-PmxTest ($text -match 'HOST KEY CHANGED' -and $text -match 'lab-web verified') 'Separate key warning' }
    $evidence+="$bad  writes=$script:writes  outcome=$script:audit  verification reads=$($script:stateReads-2)"
}
foreach ($bad in '4102 ssh fingerprint','4102 ssh fingerprint --via ssh','4102 hostname set lab --via agent','--all hostname sync --via agent',
    '4102 hostname sync --via agent --command id','4102 user add test --via agent','4102 ssh fingerprint --via agent /tmp/key') {
    Assert-PmxTest (!(Get-PmxGuestInvocation $bad.Split(' ')).Success) "Unexpected route $bad"
}
Assert-PmxTest ((Get-PmxGuestInvocation @('4102','hostname','sync')).Via -ceq 'ssh') 'Bare sync switched transport'
if ($EvidencePath) { $evidence | Set-Content (Join-Path $EvidencePath 'verification-agent.txt') }
Write-PmxTestPass 'G1-G8 fixed read and sync, transport boundaries, mapping preservation, independent checks, no retries or trust changes'
