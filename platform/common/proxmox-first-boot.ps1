# The node's hook and worker entry points are deliberately absent from this interface.
function New-PmxFirstBootTokens {
    param([string]$Operation,[hashtable]$Parameters,[switch]$Change)
    $bad=New-PmxManagementTokenResult $false @() 'Invalid first-boot operation or arguments.'
    $fields=[ordered]@{ Vmid='\A[1-9][0-9]{2,8}\z'; Node='\A[A-Za-z0-9][A-Za-z0-9.-]{0,62}\z' }
    if ($Change) {
        if ($Operation -cnotin 'first-boot-register','first-boot-cancel') { return $bad }
        $fields.JobId='\A[a-f0-9]{32}\z'
        $fields.Uuid='\A[a-f0-9]{8}(?:-[a-f0-9]{4}){3}-[a-f0-9]{12}\z'
        $fields.Digest='\A[a-f0-9]{40}\z'
        if ($Operation -ceq 'first-boot-register') { $fields.Name='\A[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\z' }
    } elseif ($Operation -cnotin 'first-boot-check','first-boot-status') { return $bad }
    $tokens=@('/usr/local/lib/powerflow-first-boot/control',$Operation.Substring(11))
    foreach ($key in $fields.Keys) {
        $value=$Parameters[$key]
        if ($key -eq 'Vmid' -and ($value -is [int] -or $value -is [long])) { $value="$value" }
        if ($value -isnot [string] -or $value -cnotmatch $fields[$key]) { return $bad }
        $tokens+=$value
    }
    if ($Operation -ceq 'first-boot-register' -and $Parameters.ContainsKey('Pool')) {
        if (!(New-PmxPoolManagementTokens resource-pool-get @{PoolId=$Parameters.Pool}).Success) { return $bad }
        $tokens+=$Parameters.Pool
        $fields.Pool=$null
    }
    if ($Parameters.Count -ne $fields.Count) { return $bad }
    New-PmxManagementTokenResult $true $tokens ''
}

function ConvertFrom-PmxFirstBootReply {
    param($Run)
    if (!$Run.Success) {
        return New-PmxManagementResult $false $null 'First-boot helper unavailable or request refused. Check installation, permissions and the current job.' $Run.ExitCode $Run.NativeCommand 'unconfirmed'
    }
    ConvertFrom-PmxManagementDocument $Run -ObjectOnly
}
