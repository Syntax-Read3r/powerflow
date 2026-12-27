function Protect-PmxGuestText {
    param([string]$Text)
    $clean = ConvertTo-PmxDisplayText $Text
    $clean = $clean -replace '(?is)-----BEGIN [^-]*PRIVATE KEY-----.*?-----END [^-]*PRIVATE KEY-----', '[redacted private key]'
    $clean = $clean -replace '(?im)^.*\b(?:password|passwd|secret|token|api[_-]?key|authorization|credential)\b\s*[:= ].*$', '[redacted sensitive line]'
    $clean = $clean -replace '(?i)\b(?:Bearer|Basic)\s+[A-Za-z0-9+/._=-]+', '[redacted authorization]'
    $clean = $clean -replace '(?i)\b(?:gh[pousr]_|github_pat_)[A-Za-z0-9_]+', '[redacted token]'
    $clean = $clean -replace '(?i)\b[a-z][a-z0-9+.-]*://[^\s/@:]+:[^\s/@]+@', '[redacted credentials]@'
    return $clean
}

function New-PmxGuestOutcome {
    param([string]$State, [string]$Message, $Data = $null)
    return [pscustomobject]@{ State = $State; Message = $Message; Data = $Data }
}

function ConvertTo-PmxGuestPortBindings {
    param($Bindings)
    if ($null -eq $Bindings) { return $null }
    if ($Bindings -isnot [System.Collections.IDictionary]) { throw 'Invalid port binding model' }
    $safe = [ordered]@{}
    foreach ($port in $Bindings.Keys) {
        if ($port -cnotmatch '^([0-9]{1,5})/(tcp|udp|sctp)$' -or [int]$matches[1] -lt 1 -or [int]$matches[1] -gt 65535) { throw 'Invalid container port' }
        $safeBindings = @()
        foreach ($binding in @($Bindings[$port] | Where-Object { $null -ne $_ })) {
            $ipAddress = $null; $hostPort = 0
            $hostIp = "$($binding.HostIp)"; $hostPortText = "$($binding.HostPort)"
            if (($hostIp -and -not [Net.IPAddress]::TryParse($hostIp,[ref]$ipAddress)) -or
                ($hostPortText -and (-not [int]::TryParse($hostPortText,[ref]$hostPort) -or $hostPort -lt 0 -or $hostPort -gt 65535))) { throw 'Invalid published port binding' }
            $safeBindings += [ordered]@{ HostIp = $hostIp; HostPort = $hostPortText }
        }
        $safe[$port] = $safeBindings
    }
    return $safe
}

function Get-PmxGuestDockerDiagnosis {
    param($Fields)
    $configured = $null; $active = $null; $networks = $null; $addresses = @()
    try {
        if ($Fields.Configured) { $configured = ConvertTo-PmxGuestPortBindings (ConvertFrom-Json $Fields.Configured -AsHashtable -ErrorAction Stop) }
        if ($Fields.Active) { $active = ConvertTo-PmxGuestPortBindings (ConvertFrom-Json $Fields.Active -AsHashtable -ErrorAction Stop) }
        if ($Fields.Networks) { $networks = ConvertFrom-Json $Fields.Networks -AsHashtable -ErrorAction Stop }
        if ($Fields.Addresses) { $addresses = @(ConvertFrom-Json $Fields.Addresses -ErrorAction Stop | ForEach-Object addr_info | ForEach-Object local) }
    } catch { return @{ State = 'unknown'; Summary = 'Container network evidence was malformed.' } }
    $missing = @()
    $different = @()
    $localOnly = @()
    $missingAddress = @()
    foreach ($port in @($configured.Keys)) {
        if (-not $port) { continue }
        if ($null -ne $active) {
            if (-not $active.Contains($port) -or -not @($active[$port] | Where-Object { $_ }).Count) { $missing += $port }
            else {
                foreach ($requested in @($configured[$port])) {
                    $matchesBinding = @($active[$port] | Where-Object {
                        ($requested.HostIp -eq '' -or $_.HostIp -eq $requested.HostIp) -and
                        ($requested.HostPort -eq '' -or "$($_.HostPort)" -eq "$($requested.HostPort)")
                    })
                    if (-not $matchesBinding.Count) { $different += $port }
                }
            }
        }
        foreach ($binding in @($configured[$port])) {
            if ($binding.HostIp -in @('127.0.0.1','::1')) { $localOnly += $port }
            elseif ($addresses.Count -and $binding.HostIp -and $binding.HostIp -notin @('0.0.0.0','::') -and $binding.HostIp -notin $addresses) { $missingAddress += $port }
        }
    }
    $state = if ($Fields.Running -eq 'false') { 'stopped' } elseif ($Fields.NetworkMode -eq 'host') { 'host-network' } elseif ($missing.Count) { 'configured-without-active-binding' } elseif ($different.Count) { 'active-binding-differs' } elseif ($missingAddress.Count) { 'configured-address-not-present' } elseif ($localOnly.Count) { 'loopback-binding' } elseif ($null -eq $configured -or $null -eq $active) { 'publication-unknown' } elseif (-not $configured.Count) { 'no-configured-ports' } else { 'publication-reported' }
    $summary = if ($missing.Count) { "Container reports $($Fields.Health). $($missing -join ', ') configured but no active Docker publication. The cause remains unconfirmed." } else { "Container state: $($Fields.Status); health: $($Fields.Health); publication: $state. Client reachability is unverified." }
    return [ordered]@{ State = $state; Summary = $summary; Health = $Fields.Health; NetworkMode = $Fields.NetworkMode; NetworkAttachments = $(if ($null -ne $networks) { $networks.Count } else { $null }); Configured = $configured; Active = $active; DifferentBindings = @($different | Sort-Object -Unique); MissingAddress = $missingAddress; Loopback = $localOnly; RootCause = $null }
}

function ConvertTo-PmxGuestReadData {
    param($Invocation, $Target, $Result)
    $fields = Get-PmxGuestFields $Result.Output
    if ($Invocation.Route.Id -eq 'network') {
        if ($Result.PSObject.Properties.Name -contains 'Interfaces') {
            $interfaces = @($Result.Interfaces)
            $routes = $Result.Routes; $routes6 = $Result.Routes6; $dns = $Result.Dns
        } else {
            try {
                $ipRows = @(ConvertFrom-Json $fields.Interfaces -ErrorAction Stop)
                $agentShape = @($ipRows | ForEach-Object { [pscustomobject]@{
                    name = $_.ifname; 'hardware-address' = $_.address
                    'ip-addresses' = @($_.addr_info | ForEach-Object { [pscustomobject]@{ 'ip-address' = $_.local; prefix = $_.prefixlen } })
                } })
                $interfaces = @(Get-PmxVmReportedNetworkInterfaces -Data $agentShape)
                $routes = ConvertFrom-Json $fields.Routes -ErrorAction Stop
                $routes6 = ConvertFrom-Json $fields.Routes6 -ErrorAction Stop
                $dns = @($fields.Dns -split ',' | Where-Object { $_ -match '^[0-9a-fA-F:.]+$' })
            } catch { return [ordered]@{ State = 'unknown'; Reason = 'Guest network evidence was incomplete or malformed.' } }
            foreach ($interface in $interfaces) {
                $nativeInterface = $ipRows | Where-Object ifname -ceq $interface.Name | Select-Object -First 1
                $interface | Add-Member -NotePropertyName LinkKind -NotePropertyValue $nativeInterface.linkinfo.info_kind
            }
        }
        $adapters = @(Get-PmxConfiguredNetworkAdapters -Config $Target.Details.Config)
        $joined = Join-PmxNetworkAdapters -Adapters $adapters -Interfaces $interfaces
        $groups = [ordered]@{ ConfiguredVmAdapters = @(); BridgeOrContainerCandidates = @(); OtherInterfaces = @() }
        foreach ($interface in $joined.Interfaces) {
            if ($interface.MatchedAdapter) { $groups.ConfiguredVmAdapters += $interface }
            elseif ($interface.LinkKind -in @('bridge','veth') -or $interface.Name -match '^(docker\d+|br-|veth|podman\d+)') { $groups.BridgeOrContainerCandidates += $interface }
            else { $groups.OtherInterfaces += $interface }
        }
        return [ordered]@{ Interfaces = $groups; Routes = $routes; Routes6 = $routes6; Dns = $dns; Warnings = @($joined.Warnings) }
    }
    if ($Invocation.Route.Id -like 'hostname*') {
        return [ordered]@{ ProxmoxName = $Target.Vm.Name; Static = (Protect-PmxGuestText $fields.Static); Runtime = (Protect-PmxGuestText $fields.Runtime); Assessment = (Get-PmxGuestHostnameAssessment $Target $fields); Ownership = (Protect-PmxGuestText $fields.Managed) }
    }
    if ($Invocation.Route.Id -in @('docker status','docker ports','docker diagnose')) { return Get-PmxGuestDockerDiagnosis $fields }
    if ($Invocation.Route.Id -eq 'updates') {
        $packagePlan = Get-PmxGuestPackagePlan -Text $Result.Output -Fields $fields
        return [ordered]@{ Verified = $packagePlan.Success; Packages = @($packagePlan.Packages | Where-Object { $_ }); CacheTime = $fields.CacheTime; AgeHours = $packagePlan.Age; Held = $fields.Held; RebootPending = $fields.RebootPending; Reason = $packagePlan.Reason }
    }
    if ($Invocation.Route.Id -eq 'service status' -or $Invocation.Route.Id -eq 'user show') {
        $safeFields = [ordered]@{}
        foreach ($key in @($fields.Keys | Sort-Object)) { $safeFields[$key] = Protect-PmxGuestText $fields[$key] }
        return $safeFields
    }
    return [ordered]@{ Lines = @((Protect-PmxGuestText $Result.Output) -split '\r?\n') }
}

function Get-PmxGuestAccess {
    param($Target, $Binding, $Identity)
    return [ordered]@{
        Node = $Target.Vm.Node; VmId = $Target.Vm.VmId; Name = $Target.Vm.Name; Running = $Target.Running
        Link = $(if ($Binding) { $Binding.Alias } else { 'missing or stale' }); HostTrust = $(if ($Binding) { 'verified saved key' } else { 'unverified' })
        Login = $(if ($Identity.Success) { $Identity.Fields.Login } elseif ($Identity) { $Identity.Kind } else { 'untested' })
        GuestAgent = "$(Get-PmxObjectProperty $Target.Details.Config 'agent' '0') (configured state only)"
        Next = "pmx guest $($Target.Vm.VmId) link <srv-alias> --dry-run"
    }
}

function Get-PmxGuestNativePreview {
    param($Invocation, $Target, $Plan)
    $action = $Invocation.Route.Id
    $value = $Invocation.Operand
    if ($Invocation.Via -eq 'agent') {
        $vmid = $Target.Vm.VmId
        $command = switch ($action) {
            'ssh fingerprint' { '/usr/bin/ssh-keygen -l -E sha256 -f /etc/ssh/ssh_host_ed25519_key.pub' }
            'hostname sync' { '[guarded hostname sync]' }
            'network' { return "qm guest cmd $vmid network-get-interfaces; fixed agent ip route, ip -6 route and resolver reads" }
            'whoami' { '/usr/bin/id' }
            'os' { return "qm guest exec $vmid --timeout 15 -- /bin/cat /etc/os-release; qm guest exec $vmid --timeout 15 -- /usr/bin/uname -srmo" }
            'uptime' { '/bin/cat /proc/uptime' }
            default { return "qm guest exec $vmid --timeout 15 -- /usr/bin/hostnamectl --static hostname; qm guest exec $vmid --timeout 15 -- /bin/hostname" }
        }
        return "qm guest exec $vmid --timeout 15 -- $command"
    }
    switch -Regex ($action) {
        '^hostname (set|sync)$' { return "hostnamectl set-hostname $($Plan.Next); guarded /etc/hosts replacement after backup" }
        '^service (start|stop|restart|reload|enable|disable)$' { return "sudo systemctl $($action.Split(' ')[1]) $value" }
        '^service logs$' { return "journalctl --no-pager -u $value -n $($Invocation.Lines)" }
        '^docker (start|stop|restart)$' { return "docker --host unix:///var/run/docker.sock $($action.Split(' ')[1]) $($Plan.ContainerId)" }
        '^docker logs$' { return "docker --host unix:///var/run/docker.sock logs --tail $($Invocation.Lines) $value" }
        '^user password$' { return 'passwd (native terminal)' }
        '^user reset-password$' { return "sudo passwd $value (native terminal)" }
        '^user lock$' { return "sudo passwd -l $value" }
        '^user unlock$' { return "sudo passwd -u $value" }
        '^user add$' { return "sudo useradd -m -U -s /bin/bash $value" }
        '^upgrade$' { return "sudo apt-get --only-upgrade --no-remove install $($Plan.Packages -join ' ')" }
        default { return ("$($Invocation.Route.Native) $value").Trim() }
    }
}

function Confirm-PmxGuestChange {
    param($Target, $Identity, $Invocation, $Plan, [string]$Alias)
    $fields = [ordered]@{
        Target = "$($Target.Vm.Node) / VM $($Target.Vm.VmId) / $($Target.Vm.Name)"
        'Guest login' = $(if ($Identity.Success) { "$($Identity.Fields.Login) via SSH ($Alias)" } else { $Alias })
        'Guest hostname' = $(if ($Identity.Fields.Hostname) { $Identity.Fields.Hostname } else { 'unverified' })
        Action = $Invocation.Route.Id; Before = $Plan.Before; After = $Plan.After
    }
    $warnings = @()
    if ($Invocation.Via -eq 'agent') {
        $fields['Host key'] = $Plan.Fingerprint
        $warnings += 'Privileged QEMU Guest Agent action. Back up /etc/hostname and /etc/hosts, edit only the reviewed 127.0.1.1 name and run hostnamectl set-hostname. SSH trust stays unchanged.'
    } elseif ($Invocation.Route.Effect -eq 'Change' -and $Invocation.Route.Id -notlike 'docker *' -and $Invocation.Route.Id -ne 'user password') { $warnings += 'This operation requires guest administrator privileges. A non-root login uses the native sudo prompt.' }
    if ($Invocation.Route.Id -like 'hostname *') { $warnings += 'The Proxmox label and saved SSH shortcut remain independent. Recovery files are created on the guest before changes.' }
    if ($Invocation.Route.Id -match '^service (stop|restart|reload)$|^docker (stop|restart)$|^upgrade$') { $warnings += 'This may interrupt the selected workload. Service changes can affect dependent workloads.' }
    if ($Invocation.Route.Id -like 'user *') { $warnings += 'Passwords must be entered in the native terminal. Locking a password can leave SSH keys usable.' }
    $native = if ($Invocation.Options.ShowNative) { Get-PmxGuestNativePreview $Invocation $Target $Plan } else { '' }
    return Confirm-PmxAmberPlan -Title 'GUEST CHANGE' -Fields $fields -NativeCommand $native -Warnings $warnings -DryRun:$Invocation.Options.DryRun
}

function Confirm-PmxGuestStrongTarget {
    param($Target)
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { return $false }
    return (Read-Host "Type VMID $($Target.Vm.VmId) to confirm") -ceq "$($Target.Vm.VmId)"
}

function Invoke-PmxGuestLinkChange {
    param($Session, $Target, $Invocation, $Store)
    $unlink = $Invocation.Route.Id -eq 'unlink'
    $old = $Store.Records[$Target.Key]
    if ($unlink -and -not $old) { return New-PmxGuestOutcome 'unchanged' 'No saved link exists for this VM.' }
    $alias = if ($unlink) { $old.alias } else { $Invocation.Operand }
    $binding = $null; $identity = $null; $manual = $false
    if (-not $unlink) {
        if (-not $Target.Uuid -or -not $Target.Running -or $Target.Vm.Template -or $Target.Locked) { return New-PmxGuestOutcome 'refused' 'Link requires a running, unlocked VM with a stable SMBIOS UUID.' }
        $binding = Get-PmxGuestServerBinding $alias
        if (-not $binding) { return New-PmxGuestOutcome 'refused' 'Saved alias or independently verified host key is missing. Verify the key in the VM console before using srv.' }
        foreach ($recordKey in $Store.Records.Keys) {
            if ($recordKey -cne $Target.Key -and ($Store.Records[$recordKey].uuid -ceq $Target.Uuid -or $Store.Records[$recordKey].trustHash -ceq $binding.TrustHash)) { return New-PmxGuestOutcome 'refused' 'VM identity or host key is already linked to another guest.' }
        }
        $identity = Invoke-PmxGuestReadIdentity -Target $Target -Binding $binding -AllowPrompt
        if (-not $identity.Success) { return New-PmxGuestOutcome 'refused' $identity.Error }
        if ($old -and $old.alias -ceq $alias -and $old.uuid -ceq $Target.Uuid -and $old.trustHash -ceq $binding.TrustHash -and $old.endpointHash -ceq $binding.EndpointHash -and $old.manual -is [bool] -and ($identity.UuidVerified -or $old.manual)) {
            return New-PmxGuestOutcome 'unchanged' 'The verified guest association already exists.'
        }
        if (-not $identity.UuidVerified) {
            $manual = $true
            $keyLines = @($binding.Trust -split '\n')
            if ($keyLines.Count -ne 1) { return New-PmxGuestOutcome 'refused' 'Guest UUID unavailable. Independently verify a single saved host key in the VM console before linking.' }
            $keyBlob = [Convert]::FromBase64String(($keyLines[0] -split '\s+')[2])
            $algorithm = [Security.Cryptography.SHA256]::Create()
            try { $fingerprint = 'SHA256:' + [Convert]::ToBase64String($algorithm.ComputeHash($keyBlob)).TrimEnd('=') } finally { $algorithm.Dispose() }
            Write-Host 'Guest UUID is unavailable. Compare the saved host key fingerprint with the independently opened VM console.' -ForegroundColor Yellow
            Write-Host "  $fingerprint"
            if (-not $Invocation.Options.DryRun -and (-not (Confirm-PmxGuestStrongTarget $Target) -or (Read-Host 'Type the fingerprint observed in the VM console') -cne $fingerprint)) { return New-PmxGuestOutcome 'cancelled' 'Independent fingerprint verification was declined.' }
        }
    }
    $plan = @{ Before = $(if ($old) { $old.alias } else { 'no link' }); After = $(if ($unlink) { 'remove association only' } else { $alias }) }
    $confirmed = Confirm-PmxGuestChange -Target $Target -Identity $identity -Invocation $Invocation -Plan $plan -Alias $alias
    if ($Invocation.Options.DryRun) { return New-PmxGuestOutcome 'preview' 'No link or trust store changes made.' }
    if (-not $confirmed) { return New-PmxGuestOutcome 'cancelled' 'No link changes made.' }
    if (-not $unlink) {
        $fresh = Get-PmxGuestTarget -Session $Session -Selector "$($Target.Vm.VmId)"
        $freshBinding = Get-PmxGuestServerBinding $alias
        if (-not $fresh.Success -or -not (Test-PmxVmSnapshotIdentity $Target.Vm $fresh.Vm) -or $fresh.Uuid -cne $Target.Uuid -or -not $fresh.Running -or $fresh.Locked -or -not $freshBinding -or $freshBinding.EndpointHash -cne $binding.EndpointHash -or $freshBinding.TrustHash -cne $binding.TrustHash) { return New-PmxGuestOutcome 'refused' 'The target or saved connection changed after confirmation.' }
        $freshIdentity = Invoke-PmxGuestReadIdentity -Target $fresh -Binding $freshBinding -AllowPrompt
        if (-not $freshIdentity.Success -or (-not $manual -and -not $freshIdentity.UuidVerified)) { return New-PmxGuestOutcome 'refused' 'Guest identity could not be reverified.' }
        $Store.Records[$Target.Key] = @{ alias = $alias; uuid = $Target.Uuid; trustHash = $binding.TrustHash; endpointHash = $binding.EndpointHash; manual = $manual }
    } else { $Store.Records.Remove($Target.Key) }
    if (-not (Save-PmxGuestLinksAtomic -Expected $Store.Raw -Content ($Store.Records | ConvertTo-Json -Depth 6))) { return New-PmxGuestOutcome 'refused' 'Guest links changed concurrently or could not be saved.' }
    $verifiedStore = Get-PmxGuestLinkStore
    $savedRecord = if ($verifiedStore.Success) { $verifiedStore.Records[$Target.Key] } else { $null }
    if (-not $verifiedStore.Success -or ($unlink -and $verifiedStore.Records.Contains($Target.Key)) -or (-not $unlink -and ($savedRecord.uuid -cne $Target.Uuid -or $savedRecord.alias -cne $alias -or $savedRecord.trustHash -cne $binding.TrustHash -or $savedRecord.endpointHash -cne $binding.EndpointHash -or $savedRecord.manual -ne $manual))) { return New-PmxGuestOutcome 'unverified' 'Association write was accepted but could not be verified.' }
    return New-PmxGuestOutcome 'verified' $(if ($unlink) { 'Guest association removed.' } else { 'Guest association verified and saved.' })
}

function Invoke-PmxGuestOne {
    param($Session, $Target, $Invocation, [switch]$NoPrompt)
    if (-not $Target.Success) { return New-PmxGuestOutcome 'refused' $Target.Error }
    $route = $Invocation.Route.Id
    if ($Invocation.Via -eq 'agent') {
        if ($route -in 'ssh fingerprint','hostname sync') { return Invoke-PmxGuestSetup $Session $Target $Invocation }
        if ($Invocation.Route.Effect -ne 'Read') { return New-PmxGuestOutcome 'refused' 'Unsupported agent operation.' }
        $agentResult = Invoke-PmxGuestAgentRead -Session $Session -Target $Target -Operation $route
        if (-not $agentResult.Success) { return New-PmxGuestOutcome 'unavailable' "Agent read unavailable ($($agentResult.Kind))." }
        return New-PmxGuestOutcome 'read' 'Explicit agent read completed.' (ConvertTo-PmxGuestReadData $Invocation $Target $agentResult)
    }
    $store = Get-PmxGuestLinkStore
    if (-not $store.Success) { return New-PmxGuestOutcome 'refused' $store.Error }
    if ($Invocation.Route.Effect -eq 'Link') { return Invoke-PmxGuestLinkChange $Session $Target $Invocation $store }
    $binding = Get-PmxGuestVerifiedBinding -Target $Target -Store $store
    $identity = $null
    if ($binding -and $Target.Running -and -not $Target.Locked -and -not $Target.Vm.Template) {
        $identity = Invoke-PmxGuestReadIdentity -Target $Target -Binding $binding -AllowPrompt:(-not ($NoPrompt -or $route -eq 'access' -or $Invocation.Options.Json))
    }
    if ($route -eq 'access') { return New-PmxGuestOutcome 'read' 'Guest access evidence.' (Get-PmxGuestAccess $Target $binding $identity) }
    if (-not $Target.Running -or $Target.Locked -or $Target.Vm.Template) { return New-PmxGuestOutcome 'refused' 'Guest must be running, unlocked and a non-template VM.' }
    if (-not $binding) { return New-PmxGuestOutcome 'refused' "Guest association missing or stale. Use pmx guest $($Target.Vm.VmId) access and link." }
    if (-not $identity.Success -or (-not $binding.Manual -and -not $identity.UuidVerified)) { return New-PmxGuestOutcome 'refused' 'Guest identity or login could not be reverified.' }
    if ($route -eq 'user password' -and -not $Invocation.Operand) { $Invocation.Operand = $identity.Fields.Login }
    $allowPrompt = -not ($NoPrompt -or $Invocation.Options.Json)
    $read = Invoke-PmxGuestLinkedOperation -Target $Target -Binding $binding -Invocation $Invocation -AllowPrompt:$allowPrompt
    if (-not $read.Success) { return New-PmxGuestOutcome 'unavailable' "Guest read unavailable ($($read.Kind))." }
    if ($Invocation.Route.Effect -eq 'Read') { return New-PmxGuestOutcome 'read' 'Guest read completed.' (ConvertTo-PmxGuestReadData $Invocation $Target $read) }
    $plan = Get-PmxGuestChangePlan -Invocation $Invocation -Target $Target -Identity $identity -State $read.Output
    if (-not $plan.Success) { return New-PmxGuestOutcome 'refused' $plan.Reason }
    if ($plan.NoChange) { return New-PmxGuestOutcome 'unchanged' 'Requested state already exists.' }
    $confirmed = Confirm-PmxGuestChange -Target $Target -Identity $identity -Invocation $Invocation -Plan $plan -Alias $binding.Alias
    if ($Invocation.Options.DryRun) { return New-PmxGuestOutcome 'preview' 'No guest changes made.' }
    if (-not $confirmed) { return New-PmxGuestOutcome 'cancelled' 'No guest changes made.' }
    if ($route -match '^user reset-password$|^user lock$|^upgrade$|^service (stop|restart)$|^docker (stop|restart)$' -and -not (Confirm-PmxGuestStrongTarget $Target)) { return New-PmxGuestOutcome 'cancelled' 'Target confirmation declined.' }
    $fresh = Get-PmxGuestTarget -Session $Session -Selector "$($Target.Vm.VmId)"
    if (-not $fresh.Success -or -not (Test-PmxVmSnapshotIdentity $Target.Vm $fresh.Vm) -or $fresh.Uuid -cne $Target.Uuid -or -not $fresh.Running -or $fresh.Locked) { return New-PmxGuestOutcome 'refused' 'The selected VM changed after confirmation.' }
    $freshStore = Get-PmxGuestLinkStore
    $freshBinding = Get-PmxGuestVerifiedBinding -Target $fresh -Store $freshStore
    if (-not $freshBinding -or $freshBinding.Alias -cne $binding.Alias -or $freshBinding.TrustHash -cne $binding.TrustHash -or $freshBinding.EndpointHash -cne $binding.EndpointHash) { return New-PmxGuestOutcome 'refused' 'Guest association changed after confirmation.' }
    $freshIdentity = Invoke-PmxGuestReadIdentity -Target $fresh -Binding $freshBinding -AllowPrompt
    if (-not $freshIdentity.Success -or (-not $freshBinding.Manual -and -not $freshIdentity.UuidVerified) -or $freshIdentity.Fields.Login -cne $identity.Fields.Login) { return New-PmxGuestOutcome 'refused' 'Guest identity changed after confirmation.' }
    $freshRead = Invoke-PmxGuestLinkedOperation -Target $fresh -Binding $freshBinding -Invocation $Invocation -AllowPrompt
    if (-not $freshRead.Success -or (Get-PmxGuestHash $freshRead.Output) -cne $plan.StateHash) { return New-PmxGuestOutcome 'refused' 'The affected guest object changed after confirmation.' }
    $write = Invoke-PmxGuestLinkedOperation -Target $fresh -Binding $freshBinding -Invocation $Invocation -Plan $plan -Apply -AllowPrompt
    if (-not $write.Success -and $write.Kind -in @('authentication-denied','host-key-failed','host-key-unverified','terminal-required','unsupported-operation','client-missing','invalid-connection')) { return New-PmxGuestOutcome 'refused' 'The guest connection or required terminal was refused before execution.' }
    if ($route -in @('user password','user reset-password')) {
        if ($write.Success) { return New-PmxGuestOutcome 'accepted' 'Native passwd reported success. The new password was not tested.' }
        return New-PmxGuestOutcome 'unverified' 'Native passwd did not report success. Verify the account before trying again.'
    }
    $verified = Invoke-PmxGuestLinkedOperation -Target $fresh -Binding $freshBinding -Invocation $Invocation -AllowPrompt
    if ($route -eq 'service reload' -and $write.Success -and $verified.Success) {
        $reloadState = Get-PmxGuestFields $verified.Output
        if ($reloadState.ActiveState -eq 'active' -and $reloadState.Result -eq 'success') { return New-PmxGuestOutcome 'accepted' 'Native reload completed and the service is active. The effective configuration still requires independent verification.' }
    }
    if (-not $verified.Success -or -not (Test-PmxGuestChangeResult -Invocation $Invocation -Plan $plan -State $verified.Output)) { return New-PmxGuestOutcome 'unverified' 'The requested result is unconfirmed. Inspect the same VM before retrying.' }
    if ($route -eq 'upgrade') {
        $uuid = if ($freshBinding.Manual) { '' } else { $fresh.Uuid }
        $installed = Invoke-PmxGuestSsh -Alias $freshBinding.Alias -Server $freshBinding.Server -Trust $freshBinding.Trust -Uuid $uuid -Operation 'upgrade verify' -Lines 50 -Plan $plan -AllowPrompt
        if (-not $installed.Success -or (@($installed.Output.Trim() -split '\r?\n' | Sort-Object) -join "`n") -cne (@($plan.Packages | Sort-Object) -join "`n")) { return New-PmxGuestOutcome 'unverified' 'Installed package versions could not be verified. Review package state before retrying.' }
        $postFields = Get-PmxGuestFields $verified.Output
        return New-PmxGuestOutcome 'verified' "Package versions verified. Reboot pending: $($postFields.RebootPending)."
    }
    $data = $null
    if ($route -like 'docker *') {
        $containerState = Get-PmxGuestFields $verified.Output
        $data = [ordered]@{ Running = $containerState.Running; Health = $containerState.Health }
    }
    return New-PmxGuestOutcome 'verified' $(if ($write.Success) { 'Guest change verified.' } else { 'The initial operation returned an uncertain result. The requested state was subsequently verified.' }) $data
}

function Write-PmxGuestOutcome {
    param($Outcome, $Invocation, $Target, $Config)
    $mode = Get-PmxOutputMode -Options $Invocation.Options -Config $Config
    $native = if ($Invocation.Options.ShowNative -and $Invocation.Route.Effect -eq 'Read') { Get-PmxGuestNativePreview $Invocation $Target $null } else { $null }
    if ($Invocation.Route.Effect -eq 'Read' -and $mode.Mode -eq 'json') {
        $document = [ordered]@{ schema = 1; action = $Invocation.Route.Id; vmid = $Target.Vm.VmId; via = $Invocation.Via; state = $Outcome.State; message = $Outcome.Message; data = $Outcome.Data }
        if ($native) { $document.native = $native }
        if ($Invocation.Options.Explain) { $document.explanation = $Invocation.Route.Purpose }
        Write-PmxJson $document
        return
    }
    $view=Get-PFView -Width (Get-PmxTextWidth)
    if ($Target.Success) { Write-PFLine "VM $($Target.Vm.VmId) $($Target.Vm.Name) / $($Target.Vm.Node)" Heading $view '  ' '    ' }
    Write-PmxField 'Result' (Protect-PmxGuestText "$($Outcome.State): $($Outcome.Message)")
    if ($Outcome.Data -is [System.Collections.IDictionary]) {
        foreach ($key in $Outcome.Data.Keys) {
            $value = $Outcome.Data[$key]
            if ($key -eq 'Lines') { foreach ($line in $value) { Write-Host "  $line" }; continue }
            if ($key -eq 'Interfaces' -and $value -is [System.Collections.IDictionary]) {
                foreach ($groupName in $value.Keys) {
                    Write-Host "  $groupName" -ForegroundColor Yellow
                    foreach ($interface in @($value[$groupName])) {
                        Write-PmxField (ConvertTo-PmxDisplayText $interface.Name) ("$($interface.MatchedAdapter) " + (@($interface.Addresses | ForEach-Object Cidr) -join ', ')).Trim()
                    }
                    if (-not @($value[$groupName]).Count) { Write-Host '    None reported.' -ForegroundColor DarkGray }
                }
                continue
            }
            if ($value -is [System.Collections.IDictionary] -or $value -is [array]) { $value = $value | ConvertTo-Json -Depth 8 -Compress }
            Write-PmxField $key (Protect-PmxGuestText "$value")
        }
    }
    if ($Invocation.Options.Explain) { Write-PFLine $Invocation.Route.Purpose Secondary $view '  ' '  ' }
    if ($native) { Write-PmxField 'Native' $native DarkGray }
}

function Invoke-PmxGuestCommand {
    param([object[]]$Arguments = @())
    $invocation = Get-PmxGuestInvocation $Arguments
    if (-not $invocation.Success) { Write-Host $invocation.Error -ForegroundColor Red; return }
    $session = Get-PmxManagementSession
    if (-not $session.Success) {
        if ($invocation.Options.Json -and $invocation.Route.Effect -eq 'Read') { Write-PmxJson ([ordered]@{ schema = 1; action = $invocation.Route.Id; state = 'unavailable'; message = 'Proxmox management session unavailable.' }); return }
        Write-PmxDisconnectedState -Session $session; return
    }
    if ($invocation.Route.Effect -eq 'Read' -and (Get-PmxOutputMode -Options $invocation.Options -Config $session.Config).Mode -eq 'json') { $invocation.Options.Json = $true }
    if ($session.Config.ShowNative) { $invocation.Options.ShowNative = $true }
    if ($session.Config.Explain) { $invocation.Options.Explain = $true }
    if ($invocation.Fleet) {
        $inventory = Get-PmxManagedVmRows -Session $session
        if (-not $inventory.Success) { Write-Host 'Guest inventory unavailable.' -ForegroundColor Red; return }
        $rows = @()
        foreach ($vm in @($inventory.Vms | Where-Object Node -ceq $session.Node)) {
            $outcome = if ($vm.Template -or $vm.Status -ne 'running') { New-PmxGuestOutcome 'skipped' 'Template or stopped VM.' } else { Invoke-PmxGuestOne -Session $session -Target (Get-PmxGuestTarget $session "$($vm.VmId)") -Invocation $invocation -NoPrompt }
            $rows += [pscustomobject]@{ Vmid = $vm.VmId; Name = $vm.Name; State = $outcome.State; Assessment = $outcome.Data.Assessment; Reason = $outcome.Message; Preview = $(if ($outcome.Data.Assessment -eq 'mismatch') { "pmx guest $($vm.VmId) hostname sync --dry-run" } else { '' }) }
        }
        $mode = Get-PmxOutputMode -Options $invocation.Options -Config $session.Config
        $document = [ordered]@{ schema = 1; action = 'hostname check'; guests = $rows }
        if ($invocation.Options.Explain) { $document.explanation = 'Compare names across accessible running guests using verified associations.' }
        if ($invocation.Options.ShowNative) { $document.native = $invocation.Route.Native }
        if ($mode.Mode -eq 'json') { Write-PmxJson $document }
        else {
            $rows | Format-Table -AutoSize | Out-Host
            if ($document.explanation) { Write-Host "  $($document.explanation)" -ForegroundColor DarkGray }
            if ($document.native) { Write-PmxField 'Native' $document.native DarkGray }
        }
        return
    }
    $target = Get-PmxGuestTarget $session $invocation.Selector
    if (-not $target.Success -and $invocation.Route.Id -eq 'unlink' -and (Test-PmxVmId $invocation.Selector)) {
        $saved = Get-PmxGuestLinkStore
        $instance = Get-PmxGuestInstanceKey $session
        $key = "$instance/$($invocation.Selector)"
        if ($saved.Success -and $saved.Records.Contains($key)) {
            $target = [pscustomobject]@{ Success = $true; Key = $key; Vm = [pscustomobject]@{ VmId = [int]$invocation.Selector; Node = $session.Node; Name = 'saved association' } }
        }
    }
    $outcome = Invoke-PmxGuestOne -Session $session -Target $target -Invocation $invocation
    if ($invocation.Route.Effect -ne 'Read' -and $target.Success) {
        Write-PmxAuditRecord -Operation "guest $($invocation.Route.Id)" -Target 'guest' -VmId "$($target.Vm.VmId)" -Outcome $outcome.State -DryRun:$invocation.Options.DryRun -Config $session.Config
    }
    Write-PmxGuestOutcome $outcome $invocation $target $session.Config
}
