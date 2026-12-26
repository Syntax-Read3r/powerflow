# Offline process boundary. No saved server, config directory, picker or real command.
. (Join-Path $PSScriptRoot 'test-helpers.ps1')
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$fixtureDir = Join-Path $PSScriptRoot 'fixtures/resource-pools'
$sourceJson = Get-Content (Join-Path $fixtureDir 'scenarios.json') -Raw
function Register-PFCommand {}
. "$root/components/navigation/nav.ps1"
. (Join-Path $root 'platform/linux/adapters/proxmox-management.ps1')
foreach ($module in 'shared','connection-state','config','vm-read','vm-change','guest-catalog','id-catalog','resource-pool-catalog','resource-pool-model','resource-pool-search','resource-readings','disk-model','resource-pool-metrics','resource-pool-read','resource-pool-tree','help','command') {
    . (Join-Path $root "components/proxmox/$module.ps1")
}
function Reset-PoolFixture {
    param([string]$Case)
    $script:kit = $sourceJson | ConvertFrom-Json
    $script:sample = $kit.base
    if ($Case) { $script:sample = $kit.additional | Where-Object id -eq $Case }
    $script:config = [pscustomobject]@{ Node='lab-a'; Output='table'; AuditLog=$true; ShowNative=$false }
    $script:connection = [pscustomobject]@{Transport='local';Label='fixture';Target='';Port=0;Node='lab-a'}
    if ($sample.coverage -eq 'partial') { $connection.Transport='ssh'; $connection.Target='viewer@private.invalid' }
    $script:calls = [Collections.Generic.List[string]]::new()
    $script:writes = [Collections.Generic.List[string]]::new()
    $script:sessions = 0
    $script:approvals = 0
    $script:forbid = $false
    $script:allowSimulatedChanges = $false
    $script:replyOverrides = @{}
    $script:onConfirm = {}
    $script:afterWrite = {}
    $script:writeExit = 0
    $script:errorText = ''
    $script:applyFake = $true
    $script:allowMove = $true
    $script:clusterName = 'lab'
    $script:digest = 'a'*40
    $script:uuid = '11111111-1111-1111-1111-111111111111'
}
function Resolve-PmxManagementConnection {
    if ($script:forbid) { throw 'Unexpected connection' }
    $script:sessions++
    [pscustomobject]@{ Success=$true; Connection=$script:connection; Config=$script:config }
}
function Resolve-PmxManagementAdapterConnection { param($Connection) [pscustomobject]@{Success=$true;Data=$Connection} }
function Get-PmxAuditFile { throw 'Unexpected audit file' }
function Read-Host { throw 'Unexpected terminal prompt' }
function fzf { throw 'Unexpected picker' }
function Invoke-PmxManagementNative {
    param($Connection,$Tokens)
    $line = $Tokens -join ' '
    $script:calls.Add($line)
    $code = 0
    $message = ''
    if ($script:replyOverrides.ContainsKey($line)) {
        $reply = $script:replyOverrides[$line]
        if ($reply -is [hashtable]) { $code=$reply.code; $message=$reply.error; $reply=$reply.text }
    } elseif ($line -ceq 'pvesh get /nodes --output-format json') {
        $reply = '[{"node":"lab-a","status":"online"},{"node":"lab-b","status":"online"}]'
    } elseif ($line -ceq 'pvesh get /cluster/status --output-format json') {
        $reply = '[{"type":"cluster","name":"' + $script:clusterName + '"},{"type":"node","name":"lab-a","local":1},{"type":"node","name":"lab-b"}]'
    } elseif ($line -ceq 'pvesh get /pools --output-format json') {
        $reply = ConvertTo-Json -InputObject $script:sample.poolList -Compress
    } elseif ($line -ceq 'pvesh get /cluster/resources --type vm --output-format json') {
        $reply = ConvertTo-Json -InputObject $script:sample.vmList -Compress
    } elseif ($line -cmatch '^pvesh get /pools --poolid (\S+) --output-format json$') {
        $pool = $Matches[1]
        if ($script:sample.poolList.poolid -cnotcontains $pool) { throw 'Hidden pool queried' }
        $members = @($script:sample.vmList | Where-Object pool -CEQ $pool)
        if ($pool -ceq 'Web/Demo') { $members += [pscustomobject]@{type='storage';storage='private-storage'} }
        $reply = ConvertTo-Json -InputObject @(@{poolid=$pool;members=$members;comment='private-comment'}) -Depth 6 -Compress
    } elseif ($line -cmatch '^pvesh get /nodes/([^/]+)/qemu/([0-9]+)/config --current 1 --output-format json$') {
        $owner,$number=$Matches[1],$Matches[2]
        $vm = $script:sample.vmList | Where-Object vmid -eq $number
        if (!$vm -or $vm.node -cne $owner) { throw 'Wrong config owner' }
        $reply = @{digest=$script:digest;name=$vm.name;template=$vm.template;smbios1="uuid=$script:uuid";description='private-config'} | ConvertTo-Json -Compress
    } elseif ($line -ceq 'pvesh usage /pools --command set --verbose 1') {
        $reply = 'USAGE: pvesh set /pools --poolid <string> [OPTIONS] --vms <string>'
        if ($script:allowMove) { $reply += ' --allow-move <boolean>' }
    } elseif ($line -cmatch '^pvesh (create|set) /pools ') {
        if (!$script:allowSimulatedChanges) { throw 'Unexpected write' }
        $script:writes.Add($line)
        if ($script:applyFake) {
            if ($Tokens[1] -eq 'create') { $script:sample.poolList += [pscustomobject]@{poolid=$Tokens[4]} }
            else {
                $vm = $script:sample.vmList | Where-Object vmid -eq $Tokens[6]
                $vm | Add-Member -NotePropertyName pool -NotePropertyValue $Tokens[4] -Force
            }
        }
        $code = $script:writeExit
        $message = $script:errorText
        $reply = if ($Tokens[1] -eq 'create') { 'null' } else { '' }
        & $script:afterWrite
    } else { throw "Unexpected native operation $line" }
    [pscustomobject]@{Success=($code -eq 0);ExitCode=$code;Error=$message;StdOut=@($reply);StdErr=@();NativeCommand=(Format-PmxManagementNativeCommand $Connection $Tokens)}
}
function Get-PoolText {
    param([scriptblock]$Action)
    $buffer = [Text.StringBuilder]::new()
    & $Action 6>&1 | ForEach-Object {
        if ($_.MessageData.NoNewLine) { [void]$buffer.Append("$_") } else { [void]$buffer.AppendLine("$_") }
    }
    return $buffer.ToString().TrimEnd()
}
Reset-PoolFixture
