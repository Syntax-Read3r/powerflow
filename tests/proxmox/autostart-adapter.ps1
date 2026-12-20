# Exercise both adapters without contacting a node or running systemctl.
. (Join-Path $PSScriptRoot 'test-helpers.ps1')

function Test-AutostartAdapter {
    param([string]$Platform, [string]$Transport)
    . (Join-Path $PSScriptRoot "../../platform/$Platform/adapters/proxmox-management.ps1")

    $connection = [pscustomobject]@{ Transport = $Transport; Label = 'lab'; Target = 'private-target' }
    function Resolve-PmxManagementAdapterConnection {
        param($Connection)
        [pscustomobject]@{ Success = $true; Data = $Connection }
    }
    function Invoke-PmxManagementNative {
        param($Connection, $Tokens)
        Assert-PmxEqual $expectedTokens $Tokens 'Autostart check ran an unexpected command.'
        [pscustomobject]@{
            Success = ($code -eq 0)
            ExitCode = $code
            NativeCommand = Format-PmxManagementNativeCommand $Connection $Tokens
            StdOut = @($reply)
            StdErr = @('private-message')
            Error = 'private-message'
        }
    }

    foreach ($operation in @('cluster-status', 'guests-service')) {
        $invalid = New-PmxManagementQueryTokens $operation @{ Unit = 'arbitrary.service' }
        Assert-PmxTest (-not $invalid.Success) "$operation must refuse parameters."
        Assert-PmxTest (-not (New-PmxManagementChangeTokens $operation @{}).Success) "$operation must be read-only."
    }

    $expectedTokens = @('pvesh', 'get', '/cluster/status', '--output-format', 'json')
    $reply = '[{"type":"node","local":1,"name":"lab"}]'
    $code = 0
    $cluster = Invoke-ProxmoxManagementQuery cluster-status $connection
    Assert-PmxTest ($cluster.Success -and $cluster.Data.name -ceq 'lab') 'Cluster status should return parsed JSON.'

    $expectedTokens = @('systemctl', 'is-enabled', 'pve-guests.service')
    foreach ($case in @(
        @(0, 'enabled'), @(0, 'enabled-runtime'), @(0, 'static'), @(0, 'indirect'),
        @(1, 'masked'), @(1, 'masked-runtime'), @(1, 'disabled'), @(1, 'linked'),
        @(4, 'not-found'), @(1, 'not-found')
    )) {
        $code, $reply = $case
        $result = Invoke-ProxmoxManagementQuery guests-service $connection
        Assert-PmxTest ($result.Success -and $result.Data -ceq $reply -and $result.ExitCode -eq $code) "Lost state $reply."
        Assert-PmxTest (($result | ConvertTo-Json) -notmatch 'private-') 'Service result leaked a target or raw warning.'
    }
    foreach ($case in @(
        @(0, ''), @(0, 'unknown'), @(0, 'disabled'), @(1, 'enabled'), @(255, 'disabled'),
        @(0, @('private-message', 'enabled')), @(127, 'private-message'), @($null, 'enabled')
    )) {
        $code, $reply = $case
        $result = Invoke-ProxmoxManagementQuery guests-service $connection
        Assert-PmxTest (-not $result.Success -and $null -eq $result.Data) "Accepted invalid service response for exit $code."
        Assert-PmxTest (($result | ConvertTo-Json) -notmatch 'private-') 'Failure leaked a target or raw output.'
    }
}

Test-AutostartAdapter linux local
Test-AutostartAdapter linux ssh
Test-AutostartAdapter windows ssh
Write-PmxTestPass 'fixed node and service queries, systemd states and unavailable results on both adapters'
