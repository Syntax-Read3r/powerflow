param([string]$EvidencePath)
. (Join-Path $PSScriptRoot 'setup-fixture.ps1')
$evidence=@()
$expected=@('qm','clone','900','4102','--name','lab-web','--full','1')
foreach ($os in 'windows','linux') {
    . (Join-Path $root "platform/$os/adapters/proxmox-management.ps1")
    $settings=@{SourceVmid=900;NewVmid=4102;Name='lab-web';Full=$true}
    Assert-PmxEqual $expected (New-PmxManagementChangeTokens vm-clone $settings).Tokens "$os original clone"
    $tokens=New-PmxManagementChangeTokens vm-clone ($settings+@{Pool='Web/Demo'})
    Assert-PmxEqual ($expected+@('--pool','Web/Demo')) $tokens.Tokens "$os clone with pool"
    $evidence+="$os  "+($tokens.Tokens | ConvertTo-Json -Compress)
    foreach ($bad in '','/Web','Web/','Web//Demo','Web/..','A/B/C/D','Web;id','Web$(id)',"Web$([char]10)",@('Web','Demo')) {
        Assert-PmxTest (!(New-PmxManagementChangeTokens vm-clone ($settings+@{Pool=$bad})).Success) "$os accepted an invalid pool"
    }
}
function Invoke-ProxmoxManagementQuery {
    param($Operation,$Connection,$Parameters)
    $data=switch ($Operation) {
        vm-list {
            [pscustomobject]@{type='qemu';vmid=900;name='lab-template';status='stopped';node='lab-node';pool='Templates';template=1}
            if ($script:scenario -eq 'taken-name') { [pscustomobject]@{type='qemu';vmid=500;name='LAB-WEB';node='lab-node'} }
            if ($script:scenario -eq 'occupied' -or ($script:writes -and $script:scenario -ne 'stale')) { $script:vm }
        }
        vm-config {
            if ($Parameters.Vmid -eq 900) {
                [pscustomobject]@{digest=$script:digest;scsi0='local-zfs:base-900-disk-0,size=32G';cores=1;memory=1024}
            } else { $script:cfg }
        }
        vm-status { $script:status }
        next-id { 4102 }
        storage-list { [pscustomobject]@{storage='local-zfs';enabled=1;active=1;avail=40GB-$script:confirmed} }
        resource-pool-list {
            $script:lookups++
            if ($script:scenario -eq 'denied') { return @{Success=$false} }
            if (!$script:confirmed -or $script:scenario -ne 'gone') { [pscustomobject]@{poolid=$script:pool} }
            if ($script:scenario -eq 'duplicate') { [pscustomobject]@{poolid=$script:pool} }
        }
        cluster-status {
            [pscustomobject]@{type='node';local=1;name='lab-node';nodeid=1}
            [pscustomobject]@{type='cluster';name=$(if ($script:confirmed -and $script:scenario -eq 'cluster') {'other'} else {'lab'})}
        }
        resource-pool-get {
            Assert-PmxTest ($Parameters.PoolId -ceq $script:pool) 'Wrong pool queried'
            [pscustomobject]@{poolid=$script:pool;members=@(if ($script:scenario -eq 'fallback') { $script:vm })}
        }
        default { throw "Unexpected query $Operation" }
    }
    @{Success=$true; Data=$data}
}
function Invoke-ProxmoxManagementChange {
    param($Operation,$Connection,$Parameters,[switch]$Preview)
    if ($Operation -eq 'vm-clone') {
        $tokens=New-PmxManagementChangeTokens vm-clone $Parameters
        Assert-PmxTest $tokens.Success 'Invalid native plan'
        if ($Preview) { $script:preview=$tokens.Tokens; return @{Success=$true;NativeCommand=($script:preview -join ' ')} }
        Assert-PmxEqual $script:preview $tokens.Tokens 'Execution differs from preview'
        $script:writes++
        if ($script:scenario -eq 'wrong') { $script:vm.pool='Web' }
        if ($script:scenario -eq 'moving') { $script:vm.node='other' }
        if ($script:scenario -eq 'running') { $script:vm.status='running' }
        if ($script:scenario -in 'missing','fallback') { $script:vm.PSObject.Properties.Remove('pool') }
        if ($script:scenario -eq 'lost') { return @{Success=$false;Error='lost reply'} }
        if ($script:scenario -eq 'interrupted') { throw 'Interrupted transport' }
    } elseif ($Operation -eq 'vm-set-cpu') { $script:cfg.cores=$Parameters.Cores }
    elseif ($Operation -eq 'vm-set-memory') {
        if ($script:scenario -eq 'partial') { $script:steps+=$Operation;return @{Success=$false;Error='fixture failed'} }
        $script:cfg.memory=$Parameters.MemoryMiB
    } else { throw "Unexpected mutation $Operation" }
    $script:steps+=$Operation
    @{Success=$true}
}
function Confirm-PmxAmberPlan {
    param($Title,$Fields,$NativeCommand,$Warnings,[switch]$DryRun)
    $script:confirmation=@{Fields=$Fields;Native=$NativeCommand;Warnings=$Warnings}
    if ($DryRun -or $script:scenario -eq 'decline') { return $false }
    $script:confirmed=1
    if ($script:scenario -eq 'changed') { $script:digest='c'*40 }
    return $true
}
function Reset-PoolClone {
    param($Case='ok',$PoolId='Web/Demo')
    Reset-SetupFixture
    $script:vm.pool=$script:pool=$PoolId
    $script:scenario=$Case
    $script:steps=@()
    $script:lookups=$script:confirmed=0
    $script:digest='b'*40
    $script:preview=$script:confirmation=$null
}
foreach ($form in 'lab-template lab-web','900 4102 lab-web','--source 900 --name lab-web --new-vmid auto','--source-vmid 900 --name lab-web --vmid 4102') {
    Reset-PoolClone
    $parts=$form.Split(' ')
    $text=Get-FixtureText {pmx vm clone @parts --pool Web/Demo --dry-run --explain --show-native}
    Assert-PmxEqual ($expected+@('--pool','Web/Demo')) $script:preview "Preview $form"
    Assert-PmxTest (!$script:writes -and $script:confirmation.Fields['Resource pool'] -ceq 'Web/Demo' -and
        $script:confirmation.Native -match '--full 1 --pool Web/Demo' -and $script:confirmation.Warnings -match 'inherited') 'Preview incomplete'
}
$previewJson=(Get-FixtureText {pmx vm clone 900 lab-web --pool Web/Demo --dry-run --json})|ConvertFrom-Json
Assert-PmxTest (!$previewJson.result -and $previewJson.plan.target.pool -ceq 'Web/Demo' -and $previewJson.plan.disks[0].target_storage -ceq 'local-zfs') 'Preview JSON'
foreach ($poolId in 'Demo','Web/Mixed-Case','Web/Apps/Empty') {
    Reset-PoolClone ok $poolId
    $doc=pmx vm clone 900 lab-web --pool $poolId --json 6>$null | ConvertFrom-Json
    Assert-PmxTest ($script:writes -eq 1 -and $script:lookups -eq 2 -and $doc.verified -and $doc.result.pool -ceq $poolId -and
        $doc.result.membership -eq 'verified' -and $script:steps.Count -eq 1) "Membership $poolId"
}
foreach ($bad in 'web/Demo','Web/Missing','Web//Demo','Web/../Demo','Web;id','Web/Demo --pool Web/Demo','') {
    Reset-PoolClone
    $parts=$bad.Split(' ')
    $text=Get-FixtureText {pmx vm clone 900 lab-web --pool @parts}
    Assert-PmxTest (!$script:writes -and !$script:confirmation -and !!$text) 'Invalid destination reached confirmation'
}
foreach ($case in 'duplicate','denied','occupied','taken-name','decline','gone','cluster','changed') {
    Reset-PoolClone $case
    $text=Get-FixtureText {pmx vm clone 900 lab-web --pool Web/Demo}
    Assert-PmxTest (!$script:writes -and !!$text) "Unexpected clone $case"
}
$evidence+='Preview, rejection, cancellation, changed source or pool, changed cluster and collisions each submitted zero writes.'
foreach ($case in 'missing','wrong','running','moving','stale','lost','interrupted','fallback','partial','ok') {
    Reset-PoolClone $case
    $doc=pmx vm clone 900 lab-web --pool Web/Demo --cores 4 --memory 8GiB --json 6>$null | ConvertFrom-Json
    Assert-PmxTest ($script:writes -eq 1) "Expected exactly one clone for $case"
    $success=$case -in 'ok','fallback'
    if ($success -or $case -eq 'partial') {
        Assert-PmxEqual @('vm-clone','vm-set-cpu','vm-set-memory') $script:steps "Configure order $case"
    } else { Assert-PmxTest ($script:steps.Count -le 1) "Follow-up after $case" }
    Assert-PmxTest ($doc.verified -eq $success -and [bool]$doc.result -eq $success) "Incorrect outcome $case"
    if ($case -eq 'partial') { Assert-PmxTest ($doc.diagnostic.completed[0] -eq 'cpu' -and $doc.diagnostic.failed[0] -eq 'memory') 'Partial configuration' }
    if ($case -eq 'wrong') { Assert-PmxTest ($doc.diagnostic.observed_pool -ceq 'Web') 'Missing observed parent' }
    $evidence+="$case  clones=$script:writes  pool writes=0  verified=$($doc.verified)  $($doc.diagnostic.state)  follow-ups=$(@($script:steps|Where-Object {$_ -ne 'vm-clone'}).Count)"
}
Reset-PoolClone denied
$null=Get-FixtureText {pmx vm clone 900 lab-web}
Assert-PmxTest (!$script:lookups -and $script:writes -eq 1) 'No-pool clone gained a pool dependency'
Assert-PmxEqual $expected $script:preview 'No-pool native tokens changed'
if ($EvidencePath) { $evidence | Set-Content (Join-Path $EvidencePath 'verification-clone.txt') }
Write-PmxTestPass 'P1-P7 all clone forms, direct pool membership, drift, lost replies, partial configuration and unchanged no-pool path'
