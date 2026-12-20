. (Join-Path $PSScriptRoot 'test-helpers.ps1')
$operations = (Get-Content (Join-Path $PSScriptRoot 'fixtures/resource-pools/scenarios.json') -Raw | ConvertFrom-Json).operations

function Test-PoolAdapter {
    param($Platform,$Transport)
    . (Join-Path $PSScriptRoot "../../platform/$Platform/adapters/proxmox-management.ps1")
    $connection=[pscustomobject]@{Transport=$Transport;Label='lab';Target='private-target'}
    function Resolve-PmxManagementAdapterConnection { param($Connection) [pscustomobject]@{Success=$true;Data=$Connection} }
    function Invoke-PmxManagementNative {
        param($Connection,$Tokens)
        Assert-PmxEqual $expected $Tokens 'Unexpected native tokens'
        [pscustomobject]@{Success=$true;ExitCode=0;StdOut=@($raw);StdErr=@();NativeCommand=(Format-PmxManagementNativeCommand $Connection $Tokens)}
    }
    foreach ($op in 'resource-pool-list','resource-pool-get','resource-pool-vms','cluster-status') {
        $parameters=@{}
        $expected = switch ($op) {
            'resource-pool-list' { 'pvesh','get','/pools','--output-format','json' }
            'resource-pool-get' { $parameters.PoolId='Web/Demo'; 'pvesh','get','/pools','--poolid','Web/Demo','--output-format','json' }
            'resource-pool-vms' { 'pvesh','get','/cluster/resources','--type','vm','--output-format','json' }
            'cluster-status' { 'pvesh','get','/cluster/status','--output-format','json' }
        }
        $n=0
        foreach ($raw in '[]','[{"poolid":"One"}]','[{},{}]') {
            $reply=Invoke-ProxmoxManagementQuery $op $connection $parameters
            Assert-PmxTest ($reply.Success -and $reply.Data -is [array] -and $reply.Data.Count -eq $n -and $reply.NativeCommand -notmatch 'private-target') "$Platform $Transport $op array $n"
            $n++
        }
        foreach ($raw in '','null','{}','[{}','{"data":[]}','banner []','[null]','[1]','[{},]','[] []') {
            Assert-PmxTest (!(Invoke-ProxmoxManagementQuery $op $connection $parameters).Success) "$op accepted $raw"
        }
    }
    $cases = @(
        @('resource-pool-create',@{PoolId='Web/Reports'}),
        @('resource-pool-assign',@{PoolId='Web/Demo';Vmid=205}),
        @('resource-pool-transfer',@{PoolId='Development';Vmid=204;SourcePoolId='Web/Demo'})
    )
    foreach ($i in 0..2) {
        $op,$parameters=$cases[$i]
        $expected=$operations[$i].expectTokens
        $raw='null'
        $reply=Invoke-ProxmoxManagementChange $op $connection $parameters
        Assert-PmxTest ($reply.Success -and $reply.NativeCommand -notmatch 'private-target') 'Mock change invocation failed'
        foreach ($bad in @(@{Command='id'},@{Storage='test'},@{Delete=1},@{Force=$true},@{'allow-move'=1},@{Vms='1,2'})) {
            Assert-PmxTest (!(New-PmxManagementChangeTokens $op ($parameters+$bad)).Success) 'Option smuggling'
        }
        Assert-PmxTest (!(New-PmxManagementQueryTokens $op $parameters).Success) 'Write accepted as a query'
    }
    foreach ($bad in @('A//B','A/b/c/d','web%2fpool','Web/..','Web/;id','--delete',"Web$([char]10)",@('A','B'))) {
        Assert-PmxTest (!(New-PmxManagementQueryTokens resource-pool-get @{PoolId=$bad}).Success) 'Bad read ID'
        Assert-PmxTest (!(New-PmxManagementChangeTokens resource-pool-create @{PoolId=$bad}).Success) 'Bad write ID'
    }
    foreach ($bad in @(@{PoolId='Web';Vmid=204},@{PoolId='Web';Vmid=204;SourcePoolId='Web'},@{PoolId='Web';Vmid=@(204,205);SourcePoolId='Media'})) {
        Assert-PmxTest (!(New-PmxManagementChangeTokens resource-pool-transfer $bad).Success) 'Missing, identical or invalid source'
    }
    foreach ($bad in @('204,205','204 205',@('204'),"204$([char]10)")) {
        Assert-PmxTest (!(New-PmxManagementChangeTokens resource-pool-assign @{PoolId='Web';Vmid=$bad}).Success) 'Invalid or bulk VMID'
    }
}
Test-PoolAdapter linux local
Test-PoolAdapter linux ssh
Test-PoolAdapter windows ssh
Write-PmxTestPass 'PF54-031..033,035 exact tokens, strict documents, failure shapes and hostile inputs for both adapters'
