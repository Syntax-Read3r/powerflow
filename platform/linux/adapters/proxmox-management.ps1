# ==============================================================================
# PowerFlow — Proxmox Management Adapter (Linux)
# ==============================================================================
# Domain   : Platform / Linux
# File     : platform/linux/adapters/proxmox-management.ps1
# Purpose  : Allow-listed local and SSH Proxmox VM-management operations
# Functions: Test-ProxmoxManagementTransport, Invoke-ProxmoxManagementQuery,
#            Invoke-ProxmoxManagementChange
# Depends  : platform/common/proxmox-resource-pools.ps1
# ==============================================================================

. (Join-Path $PSScriptRoot '../../common/proxmox-resource-pools.ps1')
. (Join-Path $PSScriptRoot '../../common/proxmox-agent.ps1')
. (Join-Path $PSScriptRoot '../../common/proxmox-first-boot.ps1')

. (Join-Path $PSScriptRoot '../../common/proxmox-management.ps1')
. (Join-Path $PSScriptRoot '../../common/proxmox-metrics.ps1')

function Test-PmxManagementRoot {
    if (-not (Test-Path -LiteralPath '/proc/self/status')) { return $false }
    $uid = @(Get-Content -LiteralPath '/proc/self/status' -ErrorAction SilentlyContinue |
        Where-Object { $_ -match '^Uid:\s+' } | Select-Object -First 1)
    return ($uid.Count -eq 1 -and "$($uid[0])" -match '^Uid:\s+0\s')
}

function Resolve-PmxManagementAdapterConnection {
    param($Connection)

    if ($null -eq $Connection) {
        return [pscustomobject]@{ Success = $false; Data = $null; Error = 'A Proxmox connection is required.' }
    }

    $transport = "$(Get-PmxManagementConnectionValue $Connection 'Transport')"
    if ([string]::IsNullOrWhiteSpace($transport)) {
        return [pscustomobject]@{ Success = $false; Data = $null; Error = 'Connection.Transport must be local or ssh.' }
    }
    $transport = $transport.ToLowerInvariant()

    $timeoutValue = Get-PmxManagementConnectionValue $Connection 'TimeoutSeconds'
    if ($null -eq $timeoutValue -or "$timeoutValue" -eq '') { $timeoutValue = 60 }
    $timeout = ConvertTo-PmxManagementBoundedInt $timeoutValue 1 600
    if ($null -eq $timeout) {
        return [pscustomobject]@{ Success = $false; Data = $null; Error = 'Connection.TimeoutSeconds must be from 1 through 600.' }
    }

    if ([string]::Equals($transport, 'local', [StringComparison]::Ordinal)) {
        if (-not (Test-Path -LiteralPath '/etc/pve')) {
            return [pscustomobject]@{ Success = $false; Data = $null; Error = 'Local transport requires a Proxmox VE node.' }
        }
        if (-not (Test-PmxManagementRoot)) {
            return [pscustomobject]@{ Success = $false; Data = $null; Error = 'Local Proxmox management requires root.' }
        }
        $pvesh = Get-Command 'pvesh' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        $qm = Get-Command 'qm' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $pvesh -or -not $qm) {
            return [pscustomobject]@{ Success = $false; Data = $null; Error = 'Local transport requires the pvesh and qm applications.' }
        }
        return [pscustomobject]@{
            Success = $true
            Error   = ''
            Data    = [pscustomobject]@{
                Transport      = 'local'
                Target         = ''
                Port           = 0
                TimeoutSeconds = $timeout
                SshPath        = ''
                PveshPath      = $pvesh.Source
                QmPath         = $qm.Source
            }
        }
    }

    if (-not [string]::Equals($transport, 'ssh', [StringComparison]::Ordinal)) {
        return [pscustomobject]@{ Success = $false; Data = $null; Error = 'Connection.Transport must be local or ssh.' }
    }

    $target = "$(Get-PmxManagementConnectionValue $Connection 'Target')"
    if (-not (Test-PmxManagementSshTarget $target)) {
        return [pscustomobject]@{ Success = $false; Data = $null; Error = 'Connection.Target is not a safe SSH alias or user@host target.' }
    }
    $portValue = Get-PmxManagementConnectionValue $Connection 'Port'
    if ($null -eq $portValue -or "$portValue" -eq '') { $portValue = 22 }
    $port = ConvertTo-PmxManagementBoundedInt $portValue 1 65535
    if ($null -eq $port) {
        return [pscustomobject]@{ Success = $false; Data = $null; Error = 'Connection.Port must be from 1 through 65535.' }
    }
    $ssh = Get-Command 'ssh' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $ssh) {
        return [pscustomobject]@{ Success = $false; Data = $null; Error = 'SSH transport requires the ssh application.' }
    }

    return [pscustomobject]@{
        Success = $true
        Error   = ''
        Data    = [pscustomobject]@{
            Transport      = 'ssh'
            Label          = "$(Get-PmxManagementConnectionValue $Connection 'Label')"
            Target         = $target
            Port           = $port
            TimeoutSeconds = $timeout
            SshPath        = $ssh.Source
            PveshPath      = ''
            QmPath         = ''
        }
    }
}

function Invoke-PmxManagementNative {
    param($Connection, [string[]]$Tokens)

    $nativeCommand = Format-PmxManagementNativeCommand $Connection $Tokens
    if ($Connection.Transport -eq 'local') {
        $executable = switch ($Tokens[0]) {
            'pvesh'     { $Connection.PveshPath }
            'systemctl' { '/usr/bin/systemctl' }
            '/usr/local/lib/powerflow-first-boot/control' { $Tokens[0] }
            default     { $Connection.QmPath }
        }
        $arguments = @($Tokens | Select-Object -Skip 1)
    } else {
        $executable = $Connection.SshPath
        $arguments = @(
            '-o', 'BatchMode=yes', '-o', "ConnectTimeout=$($Connection.TimeoutSeconds)",
            '-p', "$($Connection.Port)", $Connection.Target
        ) + @(Get-PmxAgentRemoteTokens $Tokens)
    }

    if ($Tokens[0] -ceq '/usr/local/lib/powerflow-first-boot/control' -or
        ($Tokens.Count -ge 3 -and ($Tokens[0..2] -join ' ') -eq 'qm guest exec')) {
        # The guest operation has a timeout, but the SSH process itself must also
        # finish within a bound. Use the shared platform process capture for this path.
        if (-not (Get-Command Invoke-PmxGuestProcess -ErrorAction SilentlyContinue)) {
            return [pscustomobject]@{ Success = $false; Output = @(); StdOut = @(); StdErr = @(); Error = 'Bounded guest transport unavailable.'; ExitCode = $null; NativeCommand = $nativeCommand }
        }
        $bounded = Invoke-PmxGuestProcess -Executable $executable -Arguments $arguments -TimeoutSeconds 40
        $failureText = switch ($bounded.Kind) {
            'authentication-denied' { 'Permission denied.' }
            'host-key-failed' { 'Host key verification failed.' }
            'agent-unavailable' { 'QEMU guest agent is not running.' }
            'timeout' { 'Guest agent request timed out.' }
            default { $bounded.Kind }
        }
        return [pscustomobject]@{ Success = $bounded.Success; Output = @($bounded.Output); StdOut = @($bounded.Output); StdErr = @(); Error = $failureText; ExitCode = $bounded.ExitCode; NativeCommand = $nativeCommand }
    }
    $oldPreference = $ErrorActionPreference
    $nativePreference = Get-Variable -Name PSNativeCommandUseErrorActionPreference -ErrorAction SilentlyContinue
    if ($nativePreference) { $oldNativePreference = $nativePreference.Value }
    try {
        $ErrorActionPreference = 'Continue'
        if ($nativePreference) { $PSNativeCommandUseErrorActionPreference = $false }
        $output = @(& $executable @arguments 2>&1)
        $code = $LASTEXITCODE
    } catch {
        return [pscustomobject]@{
            Success       = $false
            Output        = @()
            StdOut        = @()
            StdErr        = @()
            Error         = ConvertTo-PmxManagementSafeText $_.Exception.Message
            ExitCode      = $null
            NativeCommand = $nativeCommand
        }
    } finally {
        $ErrorActionPreference = $oldPreference
        if ($nativePreference) { $PSNativeCommandUseErrorActionPreference = $oldNativePreference }
    }

    # Native stderr redirected into the success stream remains an ErrorRecord. Keep it
    # separate: pvesh stdout is the JSON document and a warning must not corrupt it.
    # stdout carries the JSON document and must survive intact — see ConvertTo-PmxManagementSafeText.
    # stderr is only ever displayed, so it keeps the tight default cap.
    $stdout = @($output | Where-Object { $_ -isnot [System.Management.Automation.ErrorRecord] } |
        ForEach-Object { ConvertTo-PmxManagementSafeText $_ -MaxLength $script:PF_PmxPayloadMaxLength })
    $stderr = @($output | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] } |
        ForEach-Object { ConvertTo-PmxManagementSafeText $_ })
    $errorText = if ($stderr.Count) { $stderr -join [Environment]::NewLine } else { $stdout -join [Environment]::NewLine }
    return [pscustomobject]@{
        Success       = ($code -eq 0)
        Output        = @($stdout + $stderr)
        StdOut        = $stdout
        StdErr        = $stderr
        Error         = if ($code -eq 0) { '' } else { $errorText }
        ExitCode      = $code
        NativeCommand = $nativeCommand
    }
}

function Test-ProxmoxManagementTransport {
    param($Connection)

    return [bool](Resolve-PmxManagementAdapterConnection $Connection).Success
}

function Invoke-ProxmoxManagementQuery {
    param(
        [Parameter(Mandatory)][string]$Operation,
        [Parameter(Mandatory)]$Connection,
        [hashtable]$Parameters = @{},
        [switch]$RequireObject,
        [switch]$IdentifyIdCollision
    )

    $tokens = New-PmxManagementQueryTokens $Operation $Parameters
    if (-not $tokens.Success) { return New-PmxManagementResult $false $null $tokens.Error $null '' }
    $resolved = Resolve-PmxManagementAdapterConnection $Connection
    if (-not $resolved.Success) { return New-PmxManagementResult $false $null $resolved.Error $null '' }

    $run = Invoke-PmxManagementNative $resolved.Data $tokens.Tokens
    if ($Operation -like 'first-boot-*') { return ConvertFrom-PmxFirstBootReply $run }
    if ($Operation -in 'vm-guest-fingerprint','vm-guest-hostname-state') { return ConvertFrom-PmxAgentSetupReply $run }
    if ($Operation -eq 'guests-service') {
        # is-enabled reports a single word, even for a disabled or masked service.
        # SSH through a PowerShell login shell can reduce exit 4 (not found) to 1.
        $state = $run.StdOut -join "`n"
        if (($run.ExitCode -eq 0 -and $state -cin @('enabled', 'enabled-runtime', 'alias', 'static', 'indirect', 'generated', 'transient')) -or
            ($run.ExitCode -eq 1 -and $state -cin @('disabled', 'masked', 'masked-runtime', 'linked', 'linked-runtime')) -or
            ($run.ExitCode -in @(1, 4) -and $state -ceq 'not-found')) {
            return New-PmxManagementResult $true $state '' $run.ExitCode $run.NativeCommand
        }
        if ($run.ExitCode -eq 255 -and $resolved.Data.Transport -eq 'ssh') {
            $failure = Get-PmxManagementRemoteFailure $run
            return New-PmxManagementResult $false $null $failure.Message $run.ExitCode $run.NativeCommand $failure.Kind
        }
        return New-PmxManagementResult $false $null 'Could not verify pve-guests.service enablement.' $run.ExitCode $run.NativeCommand 'service-unknown'
    }
    if (-not $run.Success) {
        if ($IdentifyIdCollision -and $Operation -eq 'next-id' -and $Parameters.Vmid -and $run.ExitCode -ne 255 -and
            $run.Error -cmatch "(?m)^\s*vmid: guest ID $($Parameters.Vmid) is already in use\s*$") {
            return New-PmxManagementResult $false $null 'Guest ID in use.' $run.ExitCode $run.NativeCommand 'vmid-in-use'
        }
        if ($resolved.Data.Transport -eq 'ssh') {
            $failure = Get-PmxManagementRemoteFailure $run
            if ($failure.Kind -ne 'connection-failed') {
                return New-PmxManagementResult $false $null $failure.Message $run.ExitCode $run.NativeCommand $failure.Kind
            }
        }
        if ($Operation.ToLowerInvariant().StartsWith('vm-guest-')) {
            $agentFailure = Get-PmxManagementVmAgentFailure $run
            if ($agentFailure) {
                return New-PmxManagementResult $false $null $agentFailure.Message $run.ExitCode $run.NativeCommand $agentFailure.Kind
            }
        }
        if ($resolved.Data.Transport -eq 'ssh') {
            $failure = Get-PmxManagementRemoteFailure $run
            return New-PmxManagementResult $false $null $failure.Message $run.ExitCode $run.NativeCommand $failure.Kind
        }
        $message = if ($run.Error) { $run.Error } else { "Proxmox query exited with code $($run.ExitCode)." }
        return New-PmxManagementResult $false $null $message $run.ExitCode $run.NativeCommand 'command-failed'
    }
    if ($Operation -eq 'resource-pool-capability') { return Get-PmxPoolCapability $run }
    if ($Operation -in @('resource-pool-list','resource-pool-get','resource-pool-vms','cluster-status')) {
        return ConvertFrom-PmxManagementDocument $run
    }
    if ($RequireObject) { return ConvertFrom-PmxManagementDocument $run -ObjectOnly }
    $json = $run.StdOut -join [Environment]::NewLine
    $parsed = ConvertFrom-PmxJsonPayload -Json $json
    if (-not $parsed.Success) {
        # The message stays short for ordinary use; the evidence rides along on the result
        # so `--explain` can show WHICH of the failure classes this was. See PF-BUG-002.
        $diagnostics = Get-PmxParseDiagnostics -Operation $Operation `
            -Transport "$($resolved.Data.Transport)" -Run $run -Note $parsed.Note
        $message = if ($parsed.Note -eq 'empty response') {
            'Proxmox returned no JSON data.'
        } else {
            "Proxmox returned malformed JSON ($($parsed.Note))."
        }
        return New-PmxManagementResult $false $null $message $run.ExitCode $run.NativeCommand '' $diagnostics
    }
    $data = $parsed.Data
    $warning = if ($resolved.Data.Transport -eq 'ssh') { '' } else { $run.StdErr -join [Environment]::NewLine }
    return New-PmxManagementResult $true $data $warning $run.ExitCode $run.NativeCommand
}

function Invoke-ProxmoxManagementChange {
    param(
        [Parameter(Mandatory)][string]$Operation,
        [Parameter(Mandatory)]$Connection,
        [hashtable]$Parameters = @{},
        [switch]$Preview
    )

    $tokens = New-PmxManagementChangeTokens $Operation $Parameters
    if (-not $tokens.Success) { return New-PmxManagementResult $false $null $tokens.Error $null '' }
    $resolved = Resolve-PmxManagementAdapterConnection $Connection
    if (-not $resolved.Success) { return New-PmxManagementResult $false $null $resolved.Error $null '' }
    $nativeCommand = Format-PmxManagementNativeCommand $resolved.Data $tokens.Tokens
    if ($Preview) {
        return New-PmxManagementResult $true ([pscustomobject]@{ Preview = $true }) '' $null $nativeCommand
    }

    $run = Invoke-PmxManagementNative $resolved.Data $tokens.Tokens
    if ($Operation -like 'first-boot-*') { return ConvertFrom-PmxFirstBootReply $run }
    if ($Operation -eq 'vm-guest-hostname-sync') { return ConvertFrom-PmxAgentSetupReply $run }
    if (-not $run.Success) {
        if ($Operation -like 'resource-pool-*') {
            $kind = if ($run.ExitCode -eq 255) { (Get-PmxManagementRemoteFailure $run).Kind }
                elseif ($run.Error -match 'permission denied|permission check failed|not authorized|access denied') { 'permission-denied' }
                else { 'uncertain' }
            return New-PmxManagementResult $false $null 'Pool update was not confirmed.' $run.ExitCode $nativeCommand $kind
        }
        if ($resolved.Data.Transport -eq 'ssh') {
            $failure = Get-PmxManagementRemoteFailure $run
            return New-PmxManagementResult $false $null $failure.Message $run.ExitCode $run.NativeCommand $failure.Kind
        }
        $message = if ($run.Error) { $run.Error } else { "Proxmox change exited with code $($run.ExitCode)." }
        return New-PmxManagementResult $false $null $message $run.ExitCode $run.NativeCommand 'command-failed'
    }
    $warning = if ($resolved.Data.Transport -eq 'ssh') { '' } else { $run.StdErr -join [Environment]::NewLine }
    return New-PmxManagementResult $true @($run.StdOut) $warning $run.ExitCode $run.NativeCommand
}
