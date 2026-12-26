param([string]$EvidencePath)
. (Join-Path $PSScriptRoot 'resource-pool-fixture.ps1')
. (Join-Path $root 'components/proxmox/resource-pool-change.ps1')
$script:auditDir=Join-Path ([IO.Path]::GetTempPath()) ('pf-pools-'+[guid]::NewGuid().ToString('N'))
$script:auditPath=Join-Path $script:auditDir 'events.jsonl'
function Get-PmxAuditFile { $script:auditPath }

function Start-PoolCase {
    param([string]$Case)
    Reset-PoolFixture $Case
    $script:allowSimulatedChanges=$true
    $script:accept=$true
}
function Assert-NoWrite {
    param([string]$Text,[string]$Expected)
    Assert-PmxTest (!$script:writes.Count -and $Text -match $Expected) "Expected no write and $Expected. Got $Text"
}
function Assert-OneWrite {
    param([string]$Text,[string]$Expected)
    Assert-PmxTest ($script:writes.Count -eq 1 -and $Text -match $Expected -and $Text -notmatch 'private-|11111111-|aaaaaaa') "Expected one write and $Expected. Got $Text"
}
try {
    Start-PoolCase
    $create=Get-PoolText {pmx pool create Web/Reports --dry-run --show-native}
    $assign=Get-PoolText {pmx pool move 205 Web/Demo --dry-run}
    $transfer=Get-PoolText {pmx pool move demo-stage Development --dry-run --show-native}
    $template=Get-PoolText {pmx pool move 200 Development --dry-run}
    Assert-NoWrite $create 'Parent\s+Web'
    Assert-NoWrite $assign 'Unassigned'
    Assert-NoWrite $transfer 'Web/Demo'
    Assert-NoWrite $template 'QEMU template'
    foreach ($preview in $create,$assign,$transfer,$template) {
        Assert-PmxTest (!@($preview -split '\r?\n' | Where-Object { $_ -match '^  ⚠' -and $_.Length -gt 76 }).Count) 'Warning wraps in an 80-column terminal'
    }
    Assert-PmxTest ($create -match 'Web/Reports' -and $assign -match 'permissions' -and $assign -match 'backup' -and $assign -match '205' -and $assign -notmatch 'pvesh' -and $transfer -match 'allow-move 1') 'Missing or noisy preview'
    if ($EvidencePath) { Add-Content -LiteralPath $EvidencePath -Value @('','SIMULATED CHANGES','pmx pool create Web/Reports --dry-run --show-native',$create,'','pmx pool move 205 Web/Demo --dry-run',$assign,'','pmx pool move demo-stage Development --dry-run --show-native',$transfer) }
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) {
        Assert-NoWrite (Get-PoolText {pmx pool create Web/Reports}) 'interactive terminal'
        Assert-NoWrite (Get-PoolText {pmx pool move 204 Development}) 'interactive terminal'
    }
    Write-PmxTestPass 'PF54-045,051,055,058 actual previews, template and non-interactive refusal'

    function Confirm-PmxAmberPlan {
        param($Title,$Fields,$Warnings,$NativeCommand,[switch]$DryRun)
        if ($DryRun) { throw 'Dry run must use actual preview earlier' }
        $script:approvals++
        & $script:onConfirm
        return $script:accept
    }
    Start-PoolCase duplicate-name
    Assert-NoWrite (Get-PoolText {pmx pool move demo-stage Media}) 'VMID'
    Start-PoolCase duplicate-id
    Assert-NoWrite (Get-PoolText {pmx pool move 204 Media}) 'uncertain'
    Start-PoolCase
    Assert-NoWrite (Get-PoolText {pmx pool move 207 Media}) 'LXC'
    Assert-NoWrite (Get-PoolText {pmx pool move 299 Media}) 'not found'
    Assert-NoWrite (Get-PoolText {pmx pool move 204 Other/Absent}) 'parent'
    Assert-NoWrite (Get-PoolText {pmx pool create Web/Demo}) 'already exists'
    Assert-NoWrite (Get-PoolText {pmx pool create Other/Demo}) 'parent'
    Assert-NoWrite (Get-PoolText {pmx pool create web}) 'already exists'
    Assert-NoWrite (Get-PoolText {pmx pool move 204 Web/Demo}) 'already a member'
    $script:allowMove=$false
    Assert-NoWrite (Get-PoolText {pmx pool move 204 Development}) 'support'
    $script:connection.Transport='ssh'; $script:connection.Target='viewer@private-target'
    Assert-NoWrite (Get-PoolText {pmx pool move 205 Media}) 'uncertain'
    Assert-PmxTest (!$script:approvals) 'Refusal or repeat requested consent'
    foreach ($failure in 'Host key verification failed','Permission denied') {
        $script:replyOverrides['pvesh get /pools --output-format json']=@{code=255;error="$failure private-host"}
        $text=Get-PoolText {pmx pool create Web/New}
        Assert-NoWrite $text 'unavailable'
        Assert-PmxTest ($text -notmatch 'private-') 'Raw SSH error'
    }
    Write-PmxTestPass 'PF54-023,036..037,041..044,048..049,054,057 no-op, ambiguous, unsupported and invisible targets'

    Start-PoolCase
    $script:replyOverrides['pvesh get /cluster/status --output-format json']='[{"type":"node","local":1,"name":"lab-a"}]'
    Assert-OneWrite (Get-PoolText {pmx pool create NewRoot}) '^Verified'
    Start-PoolCase
    $script:replyOverrides['pvesh get /pools --poolid Web/Demo --output-format json']='[{"poolid":"Web/Demo","members":[{"type":"qemu","vmid":204,"template":[0]}]}]'
    Assert-NoWrite (Get-PoolText {pmx pool move 204 Development}) 'source membership'

    foreach ($case in @(
        @{Command='create NewRoot';Native='pvesh create /pools --poolid NewRoot'},
        @{Command='create Web/Reports';Native=($kit.operations[0].expectTokens -join ' ')},
        @{Command='move 205 Web/Demo';Native=($kit.operations[1].expectTokens -join ' ')},
        @{Command='move demo-stage Development';Native=($kit.operations[2].expectTokens -join ' ')},
        @{Command='move 202 Development';Native='pvesh set /pools --poolid Development --vms 202 --allow-move 1'},
        @{Command='move 200 Development';Native='pvesh set /pools --poolid Development --vms 200 --allow-move 1'}
    )) {
        Start-PoolCase
        $tokens=$case.Command.Split(' ')
        $text=Get-PoolText {pmx pool @tokens}
        Assert-OneWrite $text '^Verified'
        Assert-PmxTest ($script:writes[0] -ceq $case.Native -and $script:sessions -eq 3 -and $script:approvals -eq 1) "Wrong mutation $tokens"
        $steps=@($script:calls | Select-Object -Skip ($script:calls.IndexOf($case.Native)+1))
        Assert-PmxTest (($steps -match 'get /pools --poolid').Count -ge $(if ($case.Native -match 'allow-move') { 2 } else { 1 })) 'Readback missed source or destination'
        Assert-OneWrite (Get-PoolText {pmx pool @tokens}) 'already'
        Assert-PmxTest ($script:approvals -eq 1) 'Repeated prompt'
    }
    Write-PmxTestPass 'PF54-046..047,052..053,056,063 create root/child, first assignment, running guest, transfer and repeat'

    Start-PoolCase
    Assert-OneWrite (Get-PoolText {pmx pool mv 205 d_e.mo}) 'Verified'
    Assert-PmxTest ($script:writes[0] -cmatch 'Web/Demo') 'Lost stored path'
    Start-PoolCase
    $script:onConfirm={ $script:sample.poolList += [pscustomobject]@{poolid='Demo'} }
    Assert-NoWrite (Get-PoolText {pmx pool mv 205 demo}) 'revalidation'
    Start-PoolCase
    $result=Get-PoolText {pmx pool mv 205 web/Reports}
    Assert-PmxTest ($result -match 'Verified' -and $script:approvals -eq 1 -and $script:writes.Count -eq 2 -and $script:writes[0] -cmatch 'create .*Web/Reports') "Combined plan $result"
    Start-PoolCase
    $script:afterWrite={ $script:digest='b'*40 }
    Assert-OneWrite (Get-PoolText {pmx pool mv 205 web/Reports}) 'left it in place'
    Start-PoolCase
    $script:afterWrite={ $script:applyFake=$false }
    Assert-PmxTest ((Get-PoolText {pmx pool mv 205 web/Reports}) -match 'membership is unverified' -and $script:writes.Count -eq 2) 'Partial result'
    foreach ($command in 'create Web/Reports','move 204 Development') {
        $tokens=$command.Split(' ')
        foreach ($decline in @($false,$null,'escape')) {
            Start-PoolCase
            $script:accept=$decline
            Assert-NoWrite (Get-PoolText {pmx pool @tokens}) 'Cancelled'
        }
        foreach ($hook in @(
            { $script:connection.Label='other' },
            { $script:clusterName='other' },
            { $script:connection.Transport='ssh'; $script:connection.Target='viewer@private.invalid' }
        )) {
            Start-PoolCase
            $script:onConfirm=$hook
            Assert-NoWrite (Get-PoolText {pmx pool @tokens}) 'revalidation'
        }
        foreach ($lost in @($true,$false)) {
            Start-PoolCase
            $script:writeExit=255
            $script:errorText='timed out private-target'
            if (!$lost) { $script:afterWrite={ $script:replyOverrides['pvesh get /pools --output-format json']='broken' } }
            $text=Get-PoolText {pmx pool @tokens}
            Assert-OneWrite $text $(if ($lost) { 'observed.*uncertain' } else { 'Unverified.*pmx pool status' })
            Assert-PmxTest ($text -notmatch '^Verified') 'Falsely attributed lost reply'
        }
        Start-PoolCase
        $script:applyFake=$false
        Assert-OneWrite (Get-PoolText {pmx pool @tokens}) '^Unverified'
        Start-PoolCase
        $script:applyFake=$false
        $script:writeExit=1
        $script:errorText='permission denied private-target'
        Assert-OneWrite (Get-PoolText {pmx pool @tokens}) 'refused.*permissions'
    }
    Write-PmxTestPass 'PF54-058..059,064..067 cancellation, session drift, lost replies, contradictory verification and denial'

    foreach ($hook in @(
        { $script:sample.poolList=@($script:sample.poolList | Where-Object poolid -CNE 'Web') },
        { $script:sample.poolList += [pscustomobject]@{poolid='Web/Reports'} }
    )) {
        Start-PoolCase
        $script:onConfirm=$hook
        Assert-NoWrite (Get-PoolText {pmx pool create Web/Reports}) 'revalidation'
    }
    foreach ($hook in @(
        { $script:sample.vmList=@($script:sample.vmList | Where-Object vmid -ne 204) },
        { $script:uuid='22222222-2222-2222-2222-222222222222' },
        { $script:digest='b'*40 },
        { $script:sample.vmList[4].template=1 },
        { $script:sample.vmList[4].node='lab-b' },
        { $script:sample.vmList[4].name='other' },
        { $script:sample.vmList[4].pool='Media' },
        { $script:sample.poolList=@($script:sample.poolList | Where-Object poolid -CNE 'Development') },
        { $script:allowMove=$false }
    )) {
        Start-PoolCase
        $script:onConfirm=$hook
        Assert-NoWrite (Get-PoolText {pmx pool move 204 Development}) 'revalidation'
    }
    Start-PoolCase
    $script:onConfirm={ $script:sample.vmList[5] | Add-Member NoteProperty pool Media }
    $stale=Get-PoolText {pmx pool move 205 Web/Demo}
    Assert-NoWrite $stale 'revalidation'
    if ($EvidencePath) {Add-Content -LiteralPath $EvidencePath -Value @('','SIMULATED SOURCE CHANGE DURING CONFIRMATION','pmx pool move 205 Web/Demo',$stale)}
    Start-PoolCase
    $script:afterWrite={ $script:replyOverrides['pvesh get /pools --poolid Web/Demo --output-format json']='[{"poolid":"Web/Demo","members":[{"type":"qemu","vmid":204}]}]' }
    Assert-OneWrite (Get-PoolText {pmx pool move 204 Development}) 'Unverified'
    Start-PoolCase
    $script:afterWrite={ $script:sample.vmList[4].pool='Web/Reports' }
    Assert-OneWrite (Get-PoolText {pmx pool create Web/Reports}) 'Unverified'
    Write-PmxTestPass 'PF54-050,060..062,066 changed identity, parent, source, configuration, destination and verification races'

    Start-PoolCase
    Assert-OneWrite (Get-PoolText {pmx pool mv 204 dev}) 'direct member of Development\.'
    # Exercise selectors with controlled terminal responses. No real processes or prompts.
    & {
        $pools=@{ 'North'=1; 'South'=1; 'North/Dev-Ops'=1; 'South/Dev_Ops'=1; 'Media'=1 }
        $model=@{Pools=$pools; OrderedIds=@($pools.Keys | Sort-Object)}
        $choices=@('North/Dev-Ops','South/Dev_Ops')
        $options=@{DryRun=$true}
        Assert-PmxTest ((Find-PmxPoolPath $model devops $options).Paths.Count -eq 2) 'Ambiguous dry run'
        Assert-PmxTest ((Find-PmxPoolPath $model north/dop $options).Path -ceq $choices[0]) 'Scoped subsequence'
        Assert-PmxTest ((Find-PmxPoolPath $model south/Media $options).Tier -eq 'missing') 'No cross-branch match'
        Assert-PmxTest ((Find-PmxPoolPath $model Medai $options).Error -match 'Media') 'Typo must not create'
        function Test-PmxPoolInteractive { $true }
        function Test-PmxCanPick { $true }
        function fzf {
            $lines=@($input)
            Assert-PmxTest ('--query' -in $args) 'Missing search query'
            $global:LASTEXITCODE=$pickerCode
            if ($forged) { 'forged' } else { $lines[-1] }
        }
        $pickerCode=0
        Assert-PmxTest ((Find-PmxPoolPath $model devops @{}).Path -ceq $choices[1]) 'Picker choice'
        Assert-PmxTest ((Find-PmxPoolPath $model Medai @{}).Tier -eq 'suggestion') 'Explicit typo selection'
        foreach ($pickerCode in 1,2,130) {
            Assert-PmxTest (!!(Find-PmxPoolPath $model devops @{}).Error) 'No fallback after picker failure'
        }
        $pickerCode=0
        $forged=$true
        Assert-PmxTest (!!(Find-PmxPoolPath $model devops @{}).Error) 'Forged picker row'
        function Test-PmxCanPick { $false }
        function Read-Host { $answerFromTest }
        foreach ($answerFromTest in '','0','3','garbage') {
            Assert-PmxTest (!!(Select-PmxPoolPath $choices devops $false 6>$null).Error) 'Invalid number'
        }
        $answerFromTest='2'
        Assert-PmxTest ((Select-PmxPoolPath $choices devops $false 6>$null).Path -ceq $choices[1]) 'Numbered picker'
    }
    Write-PmxTestPass 'Scoped search, typos, picker cancellation and forged selections'

    $audit=Get-Content -LiteralPath $script:auditPath -Raw
    Assert-PmxTest ($audit -notmatch 'private-|Web|Development|target@|11111111|aaaaaaa' -and $audit -match '"dryRun":true' -and $audit -match 'observed-unconfirmed' -and $audit -match 'verified') 'Unsafe audit or missing result'
    Start-PoolCase
    $script:config.AuditLog=$false
    Assert-OneWrite (Get-PoolText {pmx pool create NewRoot}) 'Verified'
    Assert-PmxEqual $audit (Get-Content -LiteralPath $script:auditPath -Raw) 'Audit enabled against policy'
    Start-PoolCase
    $script:auditPath=$script:auditDir
    Assert-OneWrite (Get-PoolText {pmx pool move 204 Development 3>&1}) 'Verified'
    Write-PmxTestPass 'PF54-068..069 sanitised, disabled and unwritable audit'
} finally {
    [IO.File]::Delete((Join-Path $script:auditDir 'events.jsonl'))
    if ([IO.Directory]::Exists($script:auditDir)) { [IO.Directory]::Delete($script:auditDir) }
}
