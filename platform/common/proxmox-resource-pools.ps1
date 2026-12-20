# Shared allow-list for the Linux and Windows Proxmox management adapters.
# Inputs are independently validated here even when bypassing the PMX router.
function New-PmxFullCloneTokens {
    param($SourceVmid,$NewVmid,$Name,[hashtable]$Parameters)
    $tokens=@('qm','clone',"$SourceVmid","$NewVmid",'--name',$Name,'--full','1')
    if ($Parameters.ContainsKey('Pool')) {
        $check=New-PmxPoolManagementTokens 'resource-pool-get' @{PoolId=$Parameters.Pool}
        if (!$check.Success) { return $check }
        $tokens+=@('--pool',$Parameters.Pool)
    }
    New-PmxManagementTokenResult $true $tokens ''
}

function New-PmxPoolManagementTokens {
    param([string]$Operation, [hashtable]$Parameters, [switch]$Change)
    $invalid = New-PmxManagementTokenResult $false @() 'Invalid resource pool operation or parameters.'
    if ($Change) {
        $keys = switch ($Operation) {
            'resource-pool-create' { 'PoolId' }
            'resource-pool-assign' { 'PoolId','Vmid' }
            'resource-pool-transfer' { 'PoolId','Vmid','SourcePoolId' }
            default { return $invalid }
        }
    } else {
        $keys = switch ($Operation) {
            'resource-pool-list' { @() }
            'resource-pool-get' { 'PoolId' }
            'resource-pool-vms' { @() }
            'resource-pool-capability' { @() }
            default { return $invalid }
        }
    }
    if ($Parameters.Count -ne $keys.Count) { return $invalid }
    foreach ($key in $keys) {
        if (!$Parameters.ContainsKey($key)) { return $invalid }
        $value = $Parameters[$key]
        if ($key -eq 'Vmid') {
            if ($value -isnot [int] -and $value -isnot [long] -and $value -isnot [string]) { return $invalid }
            if ("$value" -cnotmatch '\A[1-9][0-9]{2,8}\z') { return $invalid }
        } else {
            $segment = if ($Operation -eq 'resource-pool-create') { '[A-Za-z][A-Za-z0-9._-]*' } else { '(?!\.{1,2}(?:/|\z))[A-Za-z0-9._][A-Za-z0-9._-]*' }
            if ($value -isnot [string] -or $value -cnotmatch "\A$segment(?:/$segment){0,2}\z") { return $invalid }
        }
    }
    $pool = $Parameters.PoolId
    $tokens = switch ($Operation) {
        'resource-pool-list' { 'pvesh','get','/pools','--output-format','json' }
        'resource-pool-get' { 'pvesh','get','/pools','--poolid',$pool,'--output-format','json' }
        'resource-pool-vms' { 'pvesh','get','/cluster/resources','--type','vm','--output-format','json' }
        'resource-pool-capability' { 'pvesh','usage','/pools','--command','set','--verbose','1' }
        'resource-pool-create' { 'pvesh','create','/pools','--poolid',$pool }
        'resource-pool-assign' { 'pvesh','set','/pools','--poolid',$pool,'--vms',"$($Parameters.Vmid)" }
        'resource-pool-transfer' {
            if ($Parameters.SourcePoolId -ceq $pool) { return $invalid }
            'pvesh','set','/pools','--poolid',$pool,'--vms',"$($Parameters.Vmid)",'--allow-move','1'
        }
    }
    return New-PmxManagementTokenResult $true $tokens ''
}

function ConvertFrom-PmxManagementDocument {
    param($Run,[switch]$ObjectOnly)
    # Preserve [] and [one]. Reject banners, wrong roots and incomplete documents.
    $json = $Run.StdOut -join [Environment]::NewLine
    $document = $null
    try {
        $document = [System.Text.Json.JsonDocument]::Parse([string]$json,[System.Text.Json.JsonDocumentOptions]::new())
        $expected = if ($ObjectOnly) { 'Object' } else { 'Array' }
        if ("$($document.RootElement.ValueKind)" -ne $expected) { throw 'Invalid root' }
        $data = ConvertFrom-Json -InputObject $json -NoEnumerate -ErrorAction Stop
        foreach ($item in $data) { if ($item -isnot [pscustomobject]) { throw 'Invalid row' } }
        return New-PmxManagementResult $true $data '' $Run.ExitCode $Run.NativeCommand
    } catch {
        return New-PmxManagementResult $false $null 'Invalid Proxmox document.' $Run.ExitCode $Run.NativeCommand 'invalid-document'
    } finally { if ($document) { $document.Dispose() } }
}

function Get-PmxPoolCapability {
    param($Run)
    $text = $Run.StdOut -join [Environment]::NewLine
    $supported = $text -cmatch '\bpvesh\s+set\s+/pools(?:/)?(?:\s|$)'
    foreach ($option in 'poolid','vms','allow-move') {
        if ($text -cnotmatch "(?m)(?:^|\s|\[)-{1,2}$option(?=\s|=|\])") { $supported = $false }
    }
    return New-PmxManagementResult $true $supported '' $Run.ExitCode $Run.NativeCommand
}
