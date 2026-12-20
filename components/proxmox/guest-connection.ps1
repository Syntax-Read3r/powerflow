function Get-PmxGuestHash {
    param([string]$Text)
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($algorithm.ComputeHash([Text.Encoding]::UTF8.GetBytes($Text)))).Replace('-', '').ToLowerInvariant() }
    finally { $algorithm.Dispose() }
}

function Get-PmxGuestFields {
    param([string]$Text)
    $fields = @{ }
    foreach ($line in ($Text -split '\r?\n')) {
        if ($line -cmatch '^([A-Za-z][A-Za-z0-9]*)=(.*)$') { $fields[$matches[1]] = $matches[2] }
    }
    return $fields
}

function Get-PmxGuestInstanceKey {
    param($Session)
    return Get-PmxGuestHash "$($Session.Connection.Transport)|$($Session.Connection.Target)|$($Session.Connection.Port)|$($Session.Node)"
}

function Get-PmxVmUuid {
    param($Config)
    $uuid = ''
    $smbios = "$(Get-PmxObjectProperty $Config 'smbios1' '')"
    if ($smbios -match '(?:^|,)uuid=([a-fA-F0-9]{8}(?:-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12})(?:,|$)') { $uuid = $matches[1].ToLowerInvariant() }
    if ($uuid -in @('00000000-0000-0000-0000-000000000000','ffffffff-ffff-ffff-ffff-ffffffffffff')) { $uuid = '' }
    if ([regex]::Matches($smbios,'(?:^|,)uuid=').Count -ne 1) { return '' }
    $uuid
}

function Get-PmxGuestTarget {
    param($Session, [string]$Selector)
    $resolved = Resolve-PmxManagedVm -Session $Session -Selector $Selector
    if (-not $resolved.Success) { return [pscustomobject]@{ Success = $false; Error = 'Guest selector did not resolve to one VM.' } }
    $vm = $resolved.Vm
    if ($vm.Node -cne $Session.Node) { return [pscustomobject]@{ Success = $false; Error = 'VM belongs to another node. Select its owning Proxmox node first.' } }
    $details = Get-PmxManagedVmDetails -Session $Session -Vm $vm
    if (-not $details.Success) { return [pscustomobject]@{ Success = $false; Error = 'Could not inspect the selected VM configuration and current status.' } }
    $uuid = Get-PmxVmUuid $details.Config
    $running = (Get-PmxObjectProperty $details.Status 'status' '') -eq 'running'
    if ($Session.FirstBoot -and $running) { $vm.Status='running' }
    $locked = [bool](Get-PmxObjectProperty $details.Config 'lock' '')
    $instance = Get-PmxGuestInstanceKey $Session
    return [pscustomobject]@{ Success = $true; Vm = $vm; Details = $details; Uuid = $uuid; Running = $running; Locked = $locked; Instance = $instance; Key = "$instance/$($vm.VmId)" }
}

function Get-PmxGuestLinkStore {
    $path = Join-Path (Get-PowerFlowConfigPath) 'pmx-guest-links.json'
    try {
        $raw = if (Test-Path -LiteralPath $path -PathType Leaf) { [IO.File]::ReadAllText($path) } else { '' }
        $records = if ($raw) { ConvertFrom-Json -InputObject $raw -AsHashtable -ErrorAction Stop } else { @{} }
        if ($records -isnot [System.Collections.IDictionary]) { throw 'Invalid store' }
        return [pscustomobject]@{ Success = $true; Raw = $raw; Records = $records }
    } catch { return [pscustomobject]@{ Success = $false; Error = 'Guest link store is unreadable. Review the private configuration before changing links.' } }
}

function Get-PmxGuestServerBinding {
    param([string]$Alias)
    if (-not (Test-PmxGuestOperand 'alias' $Alias)) { return $null }
    $servers = Get-PFServers
    if (-not $servers.ContainsKey($Alias)) { return $null }
    $server = $servers[$Alias]
    $trust = Get-PmxGuestSshTrust -Alias $Alias
    if (-not $trust) { return $null }
    $keyMaterial = @($trust -split '\n' | ForEach-Object { ($_ -split '\s+', 2)[1] } | Sort-Object -Unique) -join "`n"
    return [pscustomobject]@{ Alias = $Alias; Server = $server; Trust = $trust; TrustHash = (Get-PmxGuestHash $keyMaterial); EndpointHash = (Get-PmxGuestHash "$($server.user)@$($server.host):$($server.port)") }
}

function Get-PmxGuestVerifiedBinding {
    param($Target, $Store)
    if (-not $Target.Uuid -or -not $Store.Success -or -not $Store.Records.Contains($Target.Key)) { return $null }
    $link = $Store.Records[$Target.Key]
    if ($link.uuid -cne $Target.Uuid -or $link.manual -isnot [bool] -or "$($link.trustHash)" -cnotmatch '^[a-f0-9]{64}$' -or "$($link.endpointHash)" -cnotmatch '^[a-f0-9]{64}$') { return $null }
    $binding = Get-PmxGuestServerBinding -Alias $link.alias
    if (-not $binding -or $link.trustHash -cne $binding.TrustHash -or $link.endpointHash -cne $binding.EndpointHash) { return $null }
    $binding | Add-Member -NotePropertyName Manual -NotePropertyValue ([bool]$link.manual)
    return $binding
}

function Invoke-PmxGuestReadIdentity {
    param($Target, $Binding, [switch]$AllowPrompt)
    $result = Invoke-PmxGuestSsh -Alias $Binding.Alias -Server $Binding.Server -Trust $Binding.Trust -Operation identity -AllowPrompt:$AllowPrompt
    if (-not $result.Success) { return [pscustomobject]@{ Success = $false; Error = 'Guest login could not be verified.'; Kind = $result.Kind } }
    $identity = Get-PmxGuestFields $result.Output
    $loginUid = 0
    if ($identity.Login -cne "$($Binding.Server.user)" -or -not [int]::TryParse("$($identity.Uid)", [ref]$loginUid) -or $loginUid -lt 0 -or ($identity.Uuid -and $identity.Uuid.ToLowerInvariant() -cne $Target.Uuid)) {
        return [pscustomobject]@{ Success = $false; Error = 'Guest identity does not match the selected VM or login.'; Kind = 'identity-mismatch' }
    }
    if ($identity.Os -cne 'debian' -or $identity.Version -cne '13' -or $identity.Init -cne 'systemd') {
        return [pscustomobject]@{ Success = $false; Error = 'Guest does not report supported Debian 13 with systemd.'; Kind = 'unsupported-guest' }
    }
    return [pscustomobject]@{ Success = $true; Fields = $identity; UuidVerified = [bool]$identity.Uuid }
}

function ConvertFrom-PmxGuestAgentExec {
    param($Result)
    if (-not $Result.Success) {
        $kind = if ($Result.FailureKind -in @('agent-unavailable','timeout','permission-denied','auth-required','authentication-failed','connection-failed','command-failed')) { $Result.FailureKind } else { 'agent-query-failed' }
        return [pscustomobject]@{ Success = $false; Kind = $kind; Output = '' }
    }
    $reply = $Result.Data
    $boolValues = @{}
    foreach ($key in @('exited','out-truncated','err-truncated')) {
        $value = Get-PmxObjectProperty $reply $key
        if ($null -eq $value) { continue }
        if ($value -isnot [bool] -and (($value -isnot [int] -and $value -isnot [long]) -or $value -notin @(0,1))) { return [pscustomobject]@{ Success = $false; Kind = 'invalid'; Output = '' } }
        $boolValues[$key] = [bool]$value
    }
    $exitCode = Get-PmxObjectProperty $reply 'exitcode'
    $pidValue = Get-PmxObjectProperty $reply 'pid'
    $kind = if (-not $boolValues.ContainsKey('exited')) { if (($pidValue -is [int] -or $pidValue -is [long]) -and $pidValue -gt 0) { 'pending' } else { 'incomplete' } }
        elseif (-not $boolValues.exited) { 'pending' }
        elseif ($null -ne (Get-PmxObjectProperty $reply 'signal')) { 'signalled' }
        elseif ($null -eq $exitCode) { 'incomplete' }
        elseif ($exitCode -isnot [int] -and $exitCode -isnot [long]) { 'invalid' }
        elseif ($exitCode -ne 0) { 'failed' }
        elseif ($boolValues['out-truncated'] -or $boolValues['err-truncated']) { 'truncated' }
        else { 'completed' }
    $dataText = Get-PmxObjectProperty $reply 'out-data' ''
    if ($kind -eq 'completed' -and $dataText -isnot [string]) { $kind = 'invalid' }
    $outputText = if ($kind -eq 'completed') { "$dataText" } else { '' }
    if ($outputText.Length -gt 262144) { $kind = 'truncated'; $outputText = '' }
    return [pscustomobject]@{ Success = $kind -eq 'completed'; Kind = $kind; Output = $outputText }
}

function Invoke-PmxGuestAgentRead {
    param($Session, $Target, [string]$Operation)
    if ($Operation -notin @('whoami','os','uptime','network','hostname','hostname check')) { return [pscustomobject]@{ Success = $false; Kind = 'unsupported-agent-action' } }
    if (-not $Target.Running -or $Target.Vm.Template -or $Target.Locked) { return [pscustomobject]@{ Success = $false; Kind = 'guest-unavailable' } }
    $parameters = @{ Vmid = $Target.Vm.VmId; Node = $Target.Vm.Node }
    $configAgent = "$(Get-PmxObjectProperty $Target.Details.Config 'agent' '0')"
    if ((Get-PmxAgentSetting $configAgent) -ne 'Enabled') { return [pscustomobject]@{ Success = $false; Kind = 'agent-disabled' } }
    if ($Operation -eq 'network') {
        $result = Invoke-ProxmoxManagementQuery -Operation 'vm-guest-network' -Connection $Session.Connection -Parameters $parameters
        if (-not $result.Success) { return ConvertFrom-PmxGuestAgentExec $result }
        $interfaces = @(Get-PmxVmReportedNetworkInterfaces -Data $result.Data)
        $routes = ConvertFrom-PmxGuestAgentExec (Invoke-ProxmoxManagementQuery -Operation 'vm-guest-routes' -Connection $Session.Connection -Parameters $parameters)
        $routes6 = ConvertFrom-PmxGuestAgentExec (Invoke-ProxmoxManagementQuery -Operation 'vm-guest-routes6' -Connection $Session.Connection -Parameters $parameters)
        $dns = ConvertFrom-PmxGuestAgentExec (Invoke-ProxmoxManagementQuery -Operation 'vm-guest-dns' -Connection $Session.Connection -Parameters $parameters)
        return [pscustomobject]@{ Success = $true; Kind = ''; Interfaces = $interfaces; Routes = $(if ($routes.Success) { Protect-PmxGuestText $routes.Output } else { $null }); Routes6 = $(if ($routes6.Success) { Protect-PmxGuestText $routes6.Output } else { $null }); Dns = $(if ($dns.Success) { @(($dns.Output -split '\r?\n') | Where-Object { $_ -match '^\s*nameserver\s+[0-9a-fA-F:.]+\s*$' }) } else { $null }) }
    }
    if ($Operation -like 'hostname*') {
        $static = ConvertFrom-PmxGuestAgentExec (Invoke-ProxmoxManagementQuery -Operation 'vm-guest-static-hostname' -Connection $Session.Connection -Parameters $parameters)
        $runtime = ConvertFrom-PmxGuestAgentExec (Invoke-ProxmoxManagementQuery -Operation 'vm-guest-hostname' -Connection $Session.Connection -Parameters $parameters)
        if (-not $static.Success) { return $static }
        if (-not $runtime.Success) { return $runtime }
        return [pscustomobject]@{ Success = $true; Kind = ''; Output = "Static=$($static.Output.Trim())`nRuntime=$($runtime.Output.Trim())`nManaged=unknown" }
    }
    $read = ConvertFrom-PmxGuestAgentExec (Invoke-ProxmoxManagementQuery -Operation "vm-guest-$Operation" -Connection $Session.Connection -Parameters $parameters)
    if ($Operation -eq 'os' -and $read.Success) {
        $kernel = ConvertFrom-PmxGuestAgentExec (Invoke-ProxmoxManagementQuery -Operation 'vm-guest-kernel' -Connection $Session.Connection -Parameters $parameters)
        $read.Output += if ($kernel.Success) { "`n$($kernel.Output)" } else { "`nKernel and architecture unavailable." }
    }
    return $read
}

function Invoke-PmxGuestLinkedOperation {
    param($Target, $Binding, $Invocation, $Plan, [switch]$Apply, [switch]$AllowPrompt)
    $uuid = if ($Binding.Manual) { '' } else { $Target.Uuid }
    return Invoke-PmxGuestSsh -Alias $Binding.Alias -Server $Binding.Server -Trust $Binding.Trust -Uuid $uuid -Operation $Invocation.Route.Id -Operand $Invocation.Operand -Lines $Invocation.Lines -Plan $Plan -Apply:$Apply -AllowPrompt:$AllowPrompt
}
