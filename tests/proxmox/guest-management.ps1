param([string]$EvidencePath)
. (Join-Path $PSScriptRoot 'test-helpers.ps1')
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
function Register-PFCommand { }
. (Join-Path $root 'components/proxmox/id-catalog.ps1')
. (Join-Path $root 'components/proxmox/resource-pool-catalog.ps1')
foreach ($file in @('shared','vm-read','guest-catalog','guest-operations','guest-connection','guest-change','guest-agent','guest','help','command','vm-change')) {
    . (Join-Path $root "components/proxmox/$file.ps1")
}
. (Join-Path $root 'components/proxmox/network-config-model.ps1')
. (Join-Path $root 'components/proxmox/guest-network-model.ps1')
$guestFixtures = Join-Path $PSScriptRoot 'fixtures/guest'
$forms = @(Import-Csv (Join-Path $guestFixtures 'expected-help.csv'))
$cases = Get-Content (Join-Path $guestFixtures 'guest-cases.json') -Raw | ConvertFrom-Json
Assert-PmxTest ($forms.Count -eq 44 -and @(Get-PmxGuestCatalog).Count -eq 42) 'Expected independent 44-form inventory.'
function Get-PmxManagementSession { throw 'Unexpected connection during offline help/validation.' }
$overview = (pmx help 6>&1) -join "`n"
$flatHelp=$overview -replace '\s+',' '
# Exercise every inline dispatch without rendering the full reference 132 times.
function Show-PmxHelp { 'complete reference' }
foreach ($form in $forms) {
    Assert-PmxTest ($flatHelp.Contains($form.Syntax)) "Overview missing $($form.Syntax)"
    $inlineWords = @($form.InlineHelp.Split(' ') | Select-Object -Skip 1)
    foreach ($flag in @('--help','-h','/?')) {
        $inlineWords[-1] = $flag
        $inlineHelp = (pmx @inlineWords 6>&1) -join "`n"
        Assert-PmxTest ($inlineHelp -ceq 'complete reference') "Inline help differs for $($form.Syntax) ($flag)"
    }
    if ($inlineWords[0] -eq 'guest') {
        $invocation = Get-PmxGuestInvocation @($inlineWords[1..($inlineWords.Count-2)])
        Assert-PmxTest ($invocation.Success -and $form.Action -ceq "guest $($invocation.Route.Id)") "No executable route for $($form.Syntax)"
    }
}
foreach ($bad in @(
    @('102','user','password','operator','SECRET_MARKER'), @('102','user','password','--password','SECRET_MARKER'),
    @('102','service','restart','ssh;id'), @('102','docker','start','--via','agent','example'),
    @('--all','service','restart','docker'), @('102','docker','logs','example','--lines','501'),
    @('102','hostname','check','--dry-run'), @('102','hostname','check','--via','agent','--via','ssh')
)) {
    $message = (pmx guest @bad 6>&1) -join "`n"
    Assert-PmxTest ($message -match 'Invalid guest arguments' -and $message -notmatch 'SECRET_MARKER') 'Invalid dispatch did not fail privately before a connection.'
}
function Test-PmxReady { return $true }
function Show-PmxGuests { param($Selector) $script:legacySelector = $Selector }
pmx guest service
Assert-PmxTest ($script:legacySelector -ceq 'service') 'Single target that looks like an action lost its legacy meaning.'
pmx guest
Assert-PmxTest (-not $script:legacySelector) 'Bare guest no longer lists local inventory.'
pmx guests
Assert-PmxTest (-not $script:legacySelector) 'Legacy guests no longer lists inventory.'
Write-PmxTestPass 'all 44 forms, canonical and inline help, private malformed-input rejection, and legacy inventory'

foreach ($case in $cases.qmCases) {
    $decoded = ConvertFrom-PmxGuestAgentExec ([pscustomobject]@{ Success = $true; Data = $case.input })
    Assert-PmxTest ($decoded.Kind -ceq $case.expected) "Agent evidence mismatch: $($case.id)"
    if ($case.id -eq 'string-looks-encoded') { Assert-PmxTest ($decoded.Output -ceq 'YWJj') 'qm text was decoded twice.' }
}
foreach ($case in $cases.hostsCases) {
    $planned = Get-PmxGuestHostnamePlan -Old $case.old -Next $case.next -Hosts $case.before
    Assert-PmxTest ($planned.State -ceq $case.expected) "Hosts case mismatch: $($case.id)"
    if ($planned.State -eq 'plan') { Assert-PmxTest ($planned.Hosts -ceq $case.after) 'Hosts mapping changed unrelated tokens or comments.' }
}
$observed = $cases.observed
$diagnosis = Get-PmxGuestDockerDiagnosis @{ Running='true'; Status='running'; Health='healthy'; NetworkMode=$observed.networkMode; Configured=($observed.configured | ConvertTo-Json -Compress -Depth 8); Active='{}'; Networks='null' }
Assert-PmxTest ($diagnosis.State -eq $observed.expected -and $null -eq $diagnosis.NetworkAttachments -and $null -eq $diagnosis.RootCause -and $diagnosis.Summary -match 'cause remains unconfirmed') 'Healthy container with inactive publication diagnosed incorrectly.'
Write-PmxTestPass 'agent completion, exact hosts edits, and Jellyfin evidence'

$script:uuid = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'
$script:currentName = 'docker-host'
$script:expectedHostname = 'media-server'
$script:hostsText = "127.0.0.1 localhost`n127.0.1.1 docker-host alias # preserve`n"
$script:config = @{ Output='table'; AuditLog=$true }
$script:store = ''
$script:confirmed = $true
$script:writes = 0
$script:linkWrites = 0
$script:drift = $false
$script:transportResult = 'success'
$script:realGuestConfirm = (Get-Command Confirm-PmxAmberPlan).ScriptBlock
function ConvertTo-GuestFixtureTerminalText {
    param([object[]]$Records)
    $rendered = [Text.StringBuilder]::new()
    foreach ($record in $Records) {
        if ($record -is [Management.Automation.InformationRecord] -and $record.MessageData -is [Management.Automation.HostInformationMessage]) {
            [void]$rendered.Append($record.MessageData.Message)
            if (-not $record.MessageData.NoNewLine) { [void]$rendered.AppendLine() }
        } else { [void]$rendered.AppendLine("$record") }
    }
    return $rendered.ToString()
}
function Get-PmxManagementSession { [pscustomobject]@{ Success=$true; Node='fixture-node'; Connection=@{ Transport='local'; Label='fixture'; Target=''; Port=0 }; Config=$script:config } }
function Resolve-PmxManagedVm {
    param($Session,$Selector)
    [pscustomobject]@{ Success=$true; Vm=[pscustomobject]@{ VmId=102; Node='fixture-node'; Name='media-server'; Template=$false; Status='running' } }
}
function Get-PmxManagedVmDetails {
    param($Session,$Vm)
    [pscustomobject]@{ Success=$true; Config=[pscustomobject]@{ smbios1="uuid=$($script:uuid)"; digest=('a'*40); agent='1' }; Status=[pscustomobject]@{ status='running' } }
}
function Get-PFServers { @{ 'fixture-guest' = @{ user='operator'; host='192.0.2.106'; port=22 } } }
function Get-PmxGuestSshTrust { param($Alias) "$Alias ssh-ed25519 AAAA" }
function Get-PmxGuestLinkStore { [pscustomobject]@{ Success=$true; Raw=$script:store; Records=$(if ($script:store) { $script:store | ConvertFrom-Json -AsHashtable } else { @{} }) } }
function Save-PmxGuestLinksAtomic {
    param($Expected,$Content)
    if ($Expected -cne $script:store) { return $false }
    $script:store=$Content; $script:linkWrites++; return $true
}
function Confirm-PmxAmberPlan {
    param($Title,$Fields,$NativeCommand,$Warnings,[switch]$DryRun)
    $script:previewFields = $Fields
    if ($DryRun) { $null = & $script:realGuestConfirm -Title $Title -Fields $Fields -NativeCommand "$NativeCommand" -Warnings $Warnings -DryRun }
    if ($script:drift) { $script:uuid='bbbbbbbb-cccc-dddd-eeee-ffffffffffff' }
    return $script:confirmed
}
function Confirm-PmxGuestStrongTarget { return $true }
function Write-PmxAuditRecord { param($Operation,$Target,$Outcome,$VmId,[switch]$DryRun,$Config) $script:auditOutcome=$Outcome }
function Invoke-PmxGuestSsh {
    param($Alias,$Server,$Trust,$Operation,$Operand,$Lines,$Uuid,$Plan,[switch]$Apply,[switch]$AllowPrompt)
    if ($Alias -ne 'fixture-guest' -or $Server.host -ne '192.0.2.106') { throw 'Wrong guest endpoint.' }
    if ($Operation -eq 'identity') { return @{ Success=$true; Output="Uuid=$($script:uuid)`nLogin=operator`nUid=1000`nHostname=$($script:currentName)`nOs=debian`nVersion=13`nInit=systemd`n" } }
    if ($Operation -like 'hostname*') {
        if ($Apply) {
            $script:writes++
            Assert-PmxTest ($Plan.Next -eq $script:expectedHostname) 'Wrong hostname planned.'
            if ($script:transportResult -ne 'success') { return @{ Success=$false; Kind='timeout' } }
            $script:currentName=$Plan.Next; $script:hostsText=$Plan.Hosts
        }
        return @{ Success=$true; Output="Static=$($script:currentName)`nRuntime=$($script:currentName)`nManaged=no`nLocalResolved=127.0.1.1`nHostsHash=$(Get-PmxGuestHash $script:hostsText)`nHosts=$(Get-PmxGuestBase64 $script:hostsText)`n" }
    }
    throw "Unexpected mocked guest operation: $Operation"
}
$unlinkedAccess = pmx guest 102 access --json | ConvertFrom-Json
Assert-PmxTest ($unlinkedAccess.state -eq 'read' -and $unlinkedAccess.data.Link -eq 'missing or stale' -and $unlinkedAccess.data.Login -eq 'untested') 'Access inferred login or trust before link.'
$linkPreview = (pmx guest 102 link fixture-guest --dry-run 6>&1) -join "`n"
Assert-PmxTest ($script:linkWrites -eq 0 -and $linkPreview -match 'preview') 'Link preview wrote a mapping.'
pmx guest 102 link fixture-guest 6>$null
Assert-PmxTest ($script:linkWrites -eq 1 -and $script:auditOutcome -eq 'verified') 'Link did not persist verified identity.'
$linkedAccess = pmx guest 102 access --json | ConvertFrom-Json
Assert-PmxTest ($linkedAccess.data.Login -eq 'operator' -and $linkedAccess.data.HostTrust -eq 'verified saved key') 'Access did not report the verified guest connection.'
$hostnameRead = pmx guest 102 hostname --json | ConvertFrom-Json
Assert-PmxTest ($hostnameRead.data.Static -eq 'docker-host') 'Bare hostname read lost the guest name.'
$read = pmx guest 102 hostname check --json | ConvertFrom-Json
Assert-PmxTest ($read.data.Assessment -eq 'mismatch' -and $read.data.Static -eq 'docker-host') 'Hostname mismatch not reported through public command.'
$hostnamePreviewEvidence = ConvertTo-GuestFixtureTerminalText @(pmx guest 102 hostname sync --dry-run --show-native 6>&1)
Assert-PmxTest ($script:writes -eq 0 -and $script:previewFields.Before -eq 'docker-host' -and $script:previewFields.After -eq 'media-server') 'Hostname preview incorrect or mutating.'
$script:confirmed=$false
pmx guest 102 hostname sync 6>$null
Assert-PmxTest ($script:writes -eq 0 -and $script:auditOutcome -eq 'cancelled') 'Cancelled change executed.'
$script:confirmed=$true; $script:drift=$true
pmx guest 102 hostname sync 6>$null
Assert-PmxTest ($script:writes -eq 0 -and $script:auditOutcome -eq 'refused') 'UUID drift caused a write.'
$script:uuid='aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'; $script:drift=$false
$script:transportResult='timeout'
pmx guest 102 hostname sync 6>$null
Assert-PmxTest ($script:writes -eq 1 -and $script:auditOutcome -eq 'unverified') 'Uncertain write was retried or called successful.'
$script:transportResult='success'
pmx guest 102 hostname sync 6>$null
Assert-PmxTest ($script:writes -eq 2 -and $script:auditOutcome -eq 'verified' -and $script:hostsText -match 'media-server alias # preserve') 'Confirmed hostname change was not independently verified.'
pmx guest 102 hostname sync 6>$null
Assert-PmxTest ($script:writes -eq 2 -and $script:auditOutcome -eq 'unchanged') 'Repeated sync should be a no-op.'
$script:expectedHostname='new-lab'
pmx guest 102 hostname set new-lab --dry-run 6>$null
Assert-PmxTest ($script:writes -eq 2 -and $script:previewFields.After -eq 'new-lab') 'Explicit hostname preview wrote state or used the Proxmox label.'
pmx guest 102 hostname set new-lab 6>$null
Assert-PmxTest ($script:writes -eq 3 -and $script:currentName -eq 'new-lab' -and $script:auditOutcome -eq 'verified') 'Explicit hostname set was not verified independently.'
pmx guest 102 unlink 6>$null
Assert-PmxTest ($script:linkWrites -eq 2 -and $script:auditOutcome -eq 'verified' -and $script:store -eq '{}') 'Unlink did not remove only the association.'
Write-PmxTestPass 'public hostname mismatch, link and unlink, preview, decline, identity drift, uncertain result, apply and repeat'

# Model every additional mutation's before/after evidence, pass it through the
# production argument parser, planner, guarded executor and verification path.
$script:confirmed=$true
pmx guest 102 link fixture-guest 6>$null
$serviceBefore = "Id=docker.service`nLoadState=loaded`nActiveState=active`nSubState=running`nUnitFileState=disabled`nResult=success`nCanReload=yes`nInvocationID=before`n"
$stoppedService = $serviceBefore.Replace('ActiveState=active','ActiveState=inactive').Replace('SubState=running','SubState=dead')
$dockerBefore = "Id=$('a'*64)`nRunning=true`nStatus=running`nHealth=healthy`nRestartCount=0`nStartedAt=before`nNetworkMode=bridge`nNetworks={}`nConfigured={}`nActive={}`n"
$dockerStopped = $dockerBefore.Replace('Running=true','Running=false').Replace('Status=running','Status=exited')
$userBefore = "Exists=yes`nAccount=testuser:1100:1100:/home/testuser:/bin/bash`nGroups=testuser`nHomeOwner=1100`nPasswordStatus=P`nAdmin=no`n"
$packagePrefix = "CacheTime=$([DateTimeOffset]::UtcNow.ToUnixTimeSeconds())`nHeld=`nPackageAudit=clean`nRebootPending=no`n"
$packageBefore = $packagePrefix + "Inst example [1.0] (1.1 Debian:stable [amd64])`n1 upgraded, 0 newly installed, 0 to remove and 0 not upgraded.`n"
$packageAfter = $packagePrefix + "0 upgraded, 0 newly installed, 0 to remove and 0 not upgraded.`n"
$mutationCases = @(
    @{ Route='service start'; Operand='docker'; Before=$stoppedService; After=$serviceBefore; Expected='verified' },
    @{ Route='service stop'; Operand='docker'; Before=$serviceBefore; After=$stoppedService; Expected='verified' },
    @{ Route='service restart'; Operand='docker'; Before=$serviceBefore; After=$serviceBefore.Replace('InvocationID=before','InvocationID=after'); Expected='verified' },
    @{ Route='service reload'; Operand='docker'; Before=$serviceBefore; After=$serviceBefore; Expected='accepted' },
    @{ Route='service enable'; Operand='docker'; Before=$serviceBefore; After=$serviceBefore.Replace('disabled','enabled'); Expected='verified' },
    @{ Route='service disable'; Operand='docker'; Before=$serviceBefore.Replace('disabled','enabled'); After=$serviceBefore; Expected='verified' },
    @{ Route='user add'; Operand='testuser'; Before="Exists=no`n"; After=$userBefore.Replace('PasswordStatus=P','PasswordStatus=L'); Expected='verified' },
    @{ Route='user password'; Operand='operator'; Before=$userBefore.Replace('testuser','operator'); After=$userBefore; Expected='accepted' },
    @{ Route='user reset-password'; Operand='testuser'; Before=$userBefore; After=$userBefore; Expected='accepted' },
    @{ Route='user lock'; Operand='testuser'; Before=$userBefore; After=$userBefore.Replace('PasswordStatus=P','PasswordStatus=L'); Expected='verified' },
    @{ Route='user unlock'; Operand='testuser'; Before=$userBefore.Replace('PasswordStatus=P','PasswordStatus=L'); After=$userBefore; Expected='verified' },
    @{ Route='docker start'; Operand='example'; Before=$dockerStopped; After=$dockerBefore; Expected='verified' },
    @{ Route='docker stop'; Operand='example'; Before=$dockerBefore; After=$dockerStopped; Expected='verified' },
    @{ Route='docker restart'; Operand='example'; Before=$dockerBefore; After=$dockerBefore.Replace('StartedAt=before','StartedAt=after'); Expected='verified' },
    @{ Route='upgrade'; Operand=''; Before=$packageBefore; After=$packageAfter; Expected='verified' }
)
function Invoke-PmxGuestSsh {
    param($Alias,$Server,$Trust,$Operation,$Operand,$Lines,$Uuid,$Plan,[switch]$Apply,[switch]$AllowPrompt)
    if ($Operation -eq 'identity') { return @{ Success=$true; Output="Uuid=$($script:uuid)`nLogin=operator`nUid=1000`nHostname=media-server`nOs=debian`nVersion=13`nInit=systemd`n" } }
    if ($Operation -eq 'upgrade verify') { return @{ Success=$true; Output="example=1.1`n" } }
    Assert-PmxTest ($Operation -eq $script:activeCase.Route -and $Operand -eq $script:activeCase.Operand -and $Alias -eq 'fixture-guest') 'Wrong typed guest operation.'
    $native = New-PmxGuestRemoteScript -Operation $Operation -Operand $Operand -Lines $Lines -Uuid $Uuid -Plan $Plan -Apply:$Apply
    Assert-PmxTest ($native.Success -and $native.Script) "Native template missing for $Operation"
    if ($IsLinux) {
        $native.Script | & /bin/sh -n
        Assert-PmxTest ($LASTEXITCODE -eq 0) "Invalid Debian shell syntax for $Operation"
    }
    if ($Apply) { $script:writes++; $script:currentState=$script:activeCase.After }
    return @{ Success=$true; Output=$script:currentState }
}
foreach ($case in $mutationCases) {
    $script:activeCase=$case; $script:currentState=$case.Before; $script:writes=0
    $tokens=@('102') + @($case.Route.Split(' '))
    if ($case.Operand) { $tokens += $case.Operand }
    pmx guest @tokens --dry-run 6>$null
    Assert-PmxTest ($script:writes -eq 0 -and $script:auditOutcome -eq 'preview') "Preview failed for $($case.Route)"
    $script:confirmed=$false
    pmx guest @tokens 6>$null
    Assert-PmxTest ($script:writes -eq 0 -and $script:auditOutcome -eq 'cancelled') "Cancel failed for $($case.Route)"
    $script:confirmed=$true
    $script:drift=$true
    pmx guest @tokens 6>$null
    Assert-PmxTest ($script:writes -eq 0 -and $script:auditOutcome -eq 'refused') "Identity drift reached write for $($case.Route)"
    $script:uuid='aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'; $script:drift=$false
    pmx guest @tokens 6>$null
    Assert-PmxTest ($script:writes -eq 1 -and $script:auditOutcome -eq $case.Expected) "Verification failed for $($case.Route): $($script:auditOutcome)"
}
Write-PmxTestPass '15 additional guest mutations through preview, cancellation, execution and action-specific verification'

$readRoutes = @(Get-PmxGuestCatalog | Where-Object { $_.Effect -eq 'Read' -and 'ssh' -in $_.Methods -and $_.Id -notin @('access','hostname','hostname check') })
foreach ($route in $readRoutes) {
    $operandValue = switch ($route.Operand) { unit { 'docker' } user { 'testuser' } container { 'example' } default { '' } }
    $fixtureState = switch -Regex ($route.Id) {
        '^service status$' { $serviceBefore; break }
        '^user show$' { $userBefore; break }
        '^docker (status|ports|diagnose)$' { $dockerBefore; break }
        '^updates$' { $packageBefore; break }
        '^network$' { 'Interfaces=[{"ifname":"br-example","address":"02:00:00:00:00:01","linkinfo":{"info_kind":"bridge"},"addr_info":[]}]' + "`nRoutes=[]`nRoutes6=[]`nDns=192.0.2.53`n"; break }
        default { "fixture output`n" }
    }
    $script:activeCase = @{ Route=$route.Id; Operand=$operandValue; Before=$fixtureState; After=$fixtureState }
    $script:currentState=$fixtureState; $script:writes=0
    $tokens=@('102') + @($route.Words)
    if ($operandValue) { $tokens += $operandValue }
    $readOutcome = pmx guest @tokens --json | ConvertFrom-Json
    Assert-PmxTest ($readOutcome.schema -eq 1 -and $readOutcome.state -eq 'read' -and $readOutcome.action -eq $route.Id -and $script:writes -eq 0) "Read route failed: $($route.Id)"
    if ($route.Id -eq 'network') { Assert-PmxTest ($readOutcome.data.Interfaces.BridgeOrContainerCandidates.Count -eq 1) 'Bridge evidence was not separated from other guest interfaces.' }
}
& {
    function Resolve-PmxManagedVm {
        param($Session,$Selector)
        Assert-PmxTest ($Selector -eq '202') 'Guest selector was lost'
        [pscustomobject]@{ Success=$true; Vm=[pscustomobject]@{ VmId=202; Node='fixture-node'; Name='demo-stage'; Template=$false; Status='running' } }
    }
    $savedStore=$script:store
    try {
        $script:store=''
        $script:activeCase=@{Route='docker diagnose';Operand='demo'}
        $script:currentState=$dockerBefore
        pmx guest 202 link fixture-guest 6>$null
        $diagnostic=pmx guest 202 docker diagnose demo --json | ConvertFrom-Json
        Assert-PmxTest ($diagnostic.action -eq 'docker diagnose' -and $diagnostic.state -eq 'read' -and !$script:writes) 'PF54-008 guest diagnosis'
        Write-PmxTestPass 'PF54-008 pmx guest 202 docker diagnose demo'
    } finally { $script:store=$savedStore }
}
function Invoke-ProxmoxManagementQuery {
    param($Operation,$Connection,$Parameters)
    Assert-PmxTest ($Parameters.Vmid -eq 102 -and $Parameters.Node -eq 'fixture-node') 'Agent read targeted the wrong VM.'
    if ($Operation -eq 'vm-guest-network') { return [pscustomobject]@{ Success=$true; Data=@() } }
    $outputText = if ($Operation -match 'hostname') { 'media-server' } else { 'fixture agent output' }
    return [pscustomobject]@{ Success=$true; Data=[pscustomobject]@{ exited=1; exitcode=0; 'out-data'=$outputText } }
}
foreach ($actionName in @('whoami','os','uptime','network','hostname','hostname check')) {
    $tokens=@('102') + @($actionName.Split(' '))
    $agentOutcome = pmx guest @tokens --via agent --json | ConvertFrom-Json
    Assert-PmxTest ($agentOutcome.state -eq 'read' -and $agentOutcome.via -eq 'agent') "Agent read not routed: $actionName"
}
function Get-PmxManagedVmRows { param($Session) [pscustomobject]@{ Success=$true; Vms=@([pscustomobject]@{ VmId=102; Node='fixture-node'; Name='media-server'; Template=$false; Status='running' }, [pscustomobject]@{ VmId=103; Node='fixture-node'; Name='stopped-guest'; Template=$false; Status='stopped' }) } }
function Invoke-PmxGuestSsh {
    param($Alias,$Server,$Trust,$Operation,$Operand,$Lines,$Uuid,$Plan,[switch]$Apply,[switch]$AllowPrompt)
    if ($Apply -or $AllowPrompt) { throw 'Fleet check attempted interaction or mutation.' }
    if ($Operation -eq 'identity') { return @{ Success=$true; Output="Uuid=$($script:uuid)`nLogin=operator`nUid=1000`nHostname=media-server`nOs=debian`nVersion=13`nInit=systemd`n" } }
    return @{ Success=$true; Output="Static=docker-host`nRuntime=docker-host`nManaged=no`n" }
}
$fleet = pmx guest --all hostname check --json | ConvertFrom-Json
Assert-PmxTest ($fleet.guests.Count -eq 2 -and $fleet.guests[0].Assessment -eq 'mismatch' -and $fleet.guests[1].State -eq 'skipped') 'Fleet check lost stopped guests or mismatch evidence.'
Write-PmxTestPass 'remaining guest reads, all six explicit agent reads, and non-interactive fleet comparison'

$script:renameName='media-server'; $script:renameWrites=0; $script:cloudInit=$false
function Resolve-PmxManagedVm {
    param($Session,$Selector)
    [pscustomobject]@{ Success=$true; Vm=[pscustomobject]@{ VmId=102; Node='fixture-node'; Name=$script:renameName; Template=$false; Status='stopped' } }
}
function Get-PmxManagedVmDetails {
    param($Session,$Vm)
    $vmConfig=[pscustomobject]@{ smbios1="uuid=$($script:uuid)"; digest=('a'*40); agent='1' }
    if ($script:cloudInit) { $vmConfig | Add-Member -NotePropertyName ide2 -NotePropertyValue 'fixture-pool:cloudinit' }
    [pscustomobject]@{ Success=$true; Config=$vmConfig; Status=[pscustomobject]@{ status='stopped' } }
}
function Invoke-ProxmoxManagementChange {
    param($Operation,$Connection,$Parameters,[switch]$Preview)
    Assert-PmxTest ($Operation -eq 'vm-rename' -and $Parameters.Vmid -eq 102 -and $Parameters.Digest -eq ('a'*40)) 'VM rename escaped its guarded adapter.'
    if ($Preview) { return [pscustomobject]@{ Success=$true; NativeCommand='qm set 102 --name new-lab --digest <digest>' } }
    $script:renameWrites++; $script:renameName=$Parameters.Name; return [pscustomobject]@{ Success=$true }
}
function Invoke-PmxGuestSsh { throw 'VM display rename attempted guest SSH.' }
pmx vm rename 102 new-lab --dry-run 6>$null
Assert-PmxTest ($script:renameWrites -eq 0) 'VM rename dry-run wrote state.'
$script:confirmed=$false
pmx vm rename 102 new-lab 6>$null
Assert-PmxTest ($script:renameWrites -eq 0) 'Declined VM rename wrote state.'
$script:confirmed=$true; $script:cloudInit=$true
pmx vm rename 102 new-lab 6>$null
Assert-PmxTest ($script:renameWrites -eq 0) 'Cloud-init rename required review.'
$script:cloudInit=$false
pmx vm rename 102 new-lab 6>$null
Assert-PmxTest ($script:renameWrites -eq 1 -and $script:renameName -eq 'new-lab' -and $script:auditOutcome -eq 'verified') 'VM display rename did not verify independently.'
Write-PmxTestPass 'separate guarded VM rename, stopped VM, cloud-init refusal and no guest SSH'

if ($EvidencePath) {
    $evidence = @('ACTUAL OFFLINE PMX HELP', $overview, 'ACTUAL MOCKED HOSTNAME MISMATCH', ($read | ConvertTo-Json -Depth 6), 'ACTUAL MOCKED HOSTNAME PREVIEW', $hostnamePreviewEvidence, 'DOCKER DIAGNOSIS FROM THE OBSERVED FIXTURE', ($diagnosis | ConvertTo-Json -Depth 6)) -join "`n`n"
    [IO.File]::WriteAllText($EvidencePath, $evidence + "`n", [Text.UTF8Encoding]::new($false))
}
