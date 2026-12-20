# Pure planners and action-specific verification for reviewed guest changes.
function Get-PmxGuestHostnamePlan {
    param([string]$Old, [string]$Next, [string]$Hosts, [switch]$PreserveDomain)
    $review = [pscustomobject]@{ State = 'review'; Hosts = $Hosts; EditHosts = $false }
    if (-not (Test-PmxGuestName $Old) -or -not (Test-PmxGuestName $Next)) { return $review }
    $matchingLines = 0
    $newLines = @()
    foreach ($line in ($Hosts -split '(?<=\n)')) {
        $beforeComment = ($line -split '#', 2)[0]
        $tokens = @($beforeComment.Trim() -split '\s+' | Where-Object { $_ })
        $oldTokens = @($tokens | Where-Object { $_ -ieq $Old })
        if ($tokens.Count -and $tokens[0] -eq '127.0.1.1' -and !$oldTokens.Count) { return $review }
        # Only the agent worker supports one fully-qualified alias alongside the exact short name.
        if ($PreserveDomain -and $oldTokens.Count -eq 1) {
            $fqdn=@($tokens | Where-Object { $_ -like "$Old.*" })
            if ($fqdn.Count -gt 1) { return $review }
            if ($fqdn.Count) {
                $suffix=$fqdn[0].Substring($Old.Length)
                if (!$fqdn[0].StartsWith("$Old.",[StringComparison]::Ordinal) -or ($Next+$suffix).Length -gt 253 -or
                    $suffix -cnotmatch '\A(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)+\z') { return $review }
                $tokens=@($tokens | Where-Object { $_ -cne $fqdn[0] })
            }
        }
        if (@($tokens | Where-Object { $_ -like "$Old.*" -or $_ -like "$Old-*" -or $_ -like "$Next.*" -or ($_ -ieq $Next -and $Old -cne $Next) }).Count) { return $review }
        if ($oldTokens.Count) {
            if ($oldTokens.Count -ne 1 -or $oldTokens[0] -cne $Old -or $tokens[0] -ne '127.0.1.1') { return $review }
            $matchingLines++
            $pattern = '(?<!\S)' + [regex]::Escape($Old) + '(?=\s|\.|$)'
            $prefix = [regex]::Replace($beforeComment, $pattern, $Next, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
            $line = $prefix + $line.Substring($beforeComment.Length)
        }
        $newLines += $line
    }
    if ($matchingLines -ne 1) { return $review }
    if ($Old -ceq $Next) { return [pscustomobject]@{ State = 'unchanged'; Hosts = $Hosts; EditHosts = $false } }
    return [pscustomobject]@{ State = 'plan'; Hosts = $newLines -join ''; EditHosts = $true }
}

function Get-PmxGuestHostnameAssessment {
    param($Target, $Fields)
    if (-not (Test-PmxGuestName $Target.Vm.Name) -or ($Fields.Static -and -not (Test-PmxGuestName $Fields.Static)) -or ($Fields.Runtime -and -not (Test-PmxGuestName $Fields.Runtime))) { return 'invalid' }
    if ($Fields.Managed -eq 'review') { return 'managed externally or ownership requires review' }
    if (-not $Fields.Static -or -not $Fields.Runtime) { return 'unknown' }
    if ($Fields.Static -ceq $Target.Vm.Name -and $Fields.Runtime -ceq $Target.Vm.Name) { return 'match' }
    return 'mismatch'
}

function Get-PmxGuestPackagePlan {
    param([string]$Text, $Fields)
    $invalid = @{ Success = $false; Reason = 'Package cache or simulation could not be verified.' }
    $cacheTime = 0L
    $hasTimestamp = [long]::TryParse("$($Fields.CacheTime)", [ref]$cacheTime) -and $cacheTime -gt 0
    $age = if ($hasTimestamp) { [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() - $cacheTime } else { $null }
    if ($Text -match '(?m)^(Remv|Purg)\b|DOWNGRADED|unauthenticated|WARNING:|^E:|^W:') { return @{ Success = $false; Reason = 'Simulation includes a removal, downgrade or warning.' } }
    $packages = @()
    foreach ($line in ($Text -split '\r?\n')) {
        if ($line -notmatch '^Inst\s') { continue }
        if ($line -cnotmatch '^Inst ([a-z0-9][a-z0-9+.-]*(?::[a-z0-9-]+)?) \[([^]]+)\] \(([A-Za-z0-9.+:~_-]+)\s') { return @{ Success = $false; Reason = 'Simulation contains an unapproved new installation or unknown package version.' } }
        if (($Fields.Held -split ',') -contains $matches[1]) { return @{ Success = $false; Reason = 'Simulation includes a held package.' } }
        $packages += "$($matches[1])=$($matches[3])"
    }
    if ($Fields.PackageAudit -ne 'clean' -or $Text -notmatch '(?m)^(\d+) upgraded, (\d+) newly installed, (\d+) to remove and \d+ not upgraded\.') { return $invalid }
    if ([int]$matches[1] -ne $packages.Count -or [int]$matches[2] -ne 0 -or [int]$matches[3] -ne 0) { return $invalid }
    $fresh = $hasTimestamp -and $age -ge 0 -and $age -le 604800
    return @{ Success = $fresh; Packages = $packages; Age = $(if ($hasTimestamp) { [math]::Round($age / 3600, 1) } else { $null }); RebootPending = $Fields.RebootPending; Held = $Fields.Held; Reason = $(if (-not $hasTimestamp) { 'Package cache age is unknown. Refresh manually before an upgrade.' } elseif (-not $fresh) { 'Package list metadata is stale or its clock is inconsistent. Refresh manually and preview again.' } else { '' }) }
}

function Get-PmxGuestChangePlan {
    param($Invocation, $Target, $Identity, [string]$State)
    $fields = Get-PmxGuestFields $State
    $route = $Invocation.Route.Id
    $operand = $Invocation.Operand
    $plan = @{ Success = $true; NoChange = $false; Reason = ''; StateHash = (Get-PmxGuestHash $State); Before = ''; After = ''; Login = $Identity.Fields.Login }
    $refuse = @{ Success = $false; Reason = 'Current object state is incomplete or unsafe for this change.' }
    switch -Regex ($route) {
        '^hostname ' {
            $nextName = if ($route -eq 'hostname sync') { $Target.Vm.Name } else { $operand }
            if ((Test-PmxGuestName $nextName) -and $fields.Static -ceq $nextName -and $fields.Runtime -ceq $nextName) { $plan.NoChange = $true; return $plan }
            if (-not (Test-PmxGuestName $nextName) -or $fields.Managed -ne 'no' -or $fields.Static -cne $fields.Runtime -or -not $fields.Hosts -or $fields.HostsHash -cnotmatch '^[a-f0-9]{64}$') { return $refuse }
            try { $hosts = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($fields.Hosts)) } catch { return $refuse }
            if ((Get-PmxGuestHash $hosts) -cne $fields.HostsHash) { return $refuse }
            $hostnamePlan = Get-PmxGuestHostnamePlan -Old $fields.Static -Next $nextName -Hosts $hosts
            if ($hostnamePlan.State -eq 'review') { return @{ Success = $false; Reason = 'Hostname mapping or external ownership needs review.' } }
            $plan.NoChange = $hostnamePlan.State -eq 'unchanged'; $plan.Old = $fields.Static; $plan.Next = $nextName
            $plan.HostsHash = $fields.HostsHash; $plan.EditHosts = $hostnamePlan.EditHosts; $plan.Hosts = $hostnamePlan.Hosts
            $plan.Before = $fields.Static; $plan.After = $nextName
            break
        }
        '^service ' {
            $unit = if ($operand -like '*.service') { $operand } else { "$operand.service" }
            if ($fields.Id -cne $unit -or $fields.LoadState -ne 'loaded' -or $fields.UnitFileState -match 'masked' -or $unit -match '^(ssh|sshd|network|networking|systemd-networkd|NetworkManager|qemu-guest-agent|dbus|systemd-resolved|wg-quick)(?:[.@-]|$)') { return $refuse }
            $action = $route.Split(' ')[1]
            if ($action -eq 'reload' -and ($fields.CanReload -ne 'yes' -or $fields.ActiveState -ne 'active')) { return $refuse }
            if ($action -in @('enable','disable') -and $fields.UnitFileState -notin @('enabled','disabled')) { return $refuse }
            $plan.Before = "$($fields.ActiveState), boot: $($fields.UnitFileState)"
            $plan.After = $action
            $plan.Unit = $unit
            $plan.NoChange = ($action -eq 'start' -and $fields.ActiveState -eq 'active') -or ($action -eq 'stop' -and $fields.ActiveState -eq 'inactive') -or ($action -eq 'enable' -and $fields.UnitFileState -eq 'enabled') -or ($action -eq 'disable' -and $fields.UnitFileState -eq 'disabled')
            $plan.InvocationId = $fields.InvocationID
            break
        }
        '^user password$' {
            if ($operand -and $operand -cne $Identity.Fields.Login) { return @{ Success = $false; Reason = 'Use reset-password for an explicitly selected other account.' } }
            if ($Identity.Fields.Login -eq 'root' -or [int]$Identity.Fields.Uid -lt 1000) { return $refuse }
            $plan.Before = 'Current signed-in account'; $plan.After = 'Native interactive password change'; break
        }
        '^user ' {
            if ($operand -eq 'root' -or $operand -ceq $Identity.Fields.Login) { return $refuse }
            if ($route -eq 'user add') {
                if ($fields.Exists -ne 'no') { return $refuse }
                $plan.Before = 'Account absent'; $plan.After = 'Regular local account, locked password and home directory'; break
            }
            $account = "$($fields.Account)" -split ':'
            $uid = 0
            if ($fields.Exists -ne 'yes' -or $account.Count -ne 5 -or $account[0] -cne $operand -or -not [int]::TryParse($account[1],[ref]$uid) -or $uid -lt 1000 -or $uid -ge 65534 -or
                $fields.Groups -match '(?:^|\s)(sudo|wheel|root|admin)(?:\s|$)' -or $fields.Admin -ne 'no' -or $fields.PasswordStatus -notin @('L','P')) { return $refuse }
            $plan.Before = "UID $uid; password state $($fields.PasswordStatus)"
            $plan.After = $route.Split(' ')[1]
            $plan.AccountUid = $uid
            $plan.NoChange = ($route -eq 'user lock' -and $fields.PasswordStatus -eq 'L') -or ($route -eq 'user unlock' -and $fields.PasswordStatus -eq 'P')
            break
        }
        '^docker ' {
            if ($fields.Id -cnotmatch '^[a-f0-9]{64}$' -or $fields.Running -cnotin @('true','false')) { return $refuse }
            $plan.ContainerId = $fields.Id; $plan.StartedAt = $fields.StartedAt
            $plan.Before = "$($fields.Status), health: $($fields.Health)"; $plan.After = $route.Split(' ')[1]
            $plan.NoChange = ($route -eq 'docker start' -and $fields.Running -eq 'true') -or ($route -eq 'docker stop' -and $fields.Running -eq 'false')
            break
        }
        '^upgrade$' {
            $packagePlan = Get-PmxGuestPackagePlan -Text $State -Fields $fields
            if (-not $packagePlan.Success) { return $packagePlan }
            $plan.Packages = $packagePlan.Packages; $plan.NoChange = -not $plan.Packages.Count
            $plan.Before = "Cache age: $($packagePlan.Age) hours; held: $($packagePlan.Held); reboot pending: $($packagePlan.RebootPending)"
            $plan.After = $plan.Packages -join ', '; break
        }
        default { return $refuse }
    }
    return $plan
}

function Test-PmxGuestChangeResult {
    param($Invocation, $Plan, [string]$State)
    $fields = Get-PmxGuestFields $State
    switch -Regex ($Invocation.Route.Id) {
        '^hostname ' {
            if ($fields.Static -cne $Plan.Next -or $fields.Runtime -cne $Plan.Next) { return $false }
            return $fields.HostsHash -ceq (Get-PmxGuestHash $Plan.Hosts) -and '127.0.1.1' -in ($fields.LocalResolved -split ',')
        }
        '^service ' {
            if ($fields.LoadState -ne 'loaded' -or $fields.Id -cne $Plan.Unit) { return $false }
            switch ($Invocation.Route.Id) {
                'service start' { return $fields.ActiveState -eq 'active' }
                'service stop' { return $fields.ActiveState -eq 'inactive' }
                'service restart' { return $fields.ActiveState -eq 'active' -and [bool]$fields.InvocationID -and $fields.InvocationID -ne $Plan.InvocationId }
                'service reload' { return $false } # A running service alone cannot prove a reload occurred.
                'service enable' { return $fields.UnitFileState -eq 'enabled' }
                'service disable' { return $fields.UnitFileState -eq 'disabled' }
            }
        }
        '^user add$' {
            $account = "$($fields.Account)" -split ':'
            $uid = 0
            return $fields.Exists -eq 'yes' -and $account.Count -eq 5 -and $account[0] -ceq $Invocation.Operand -and [int]::TryParse($account[1],[ref]$uid) -and $uid -ge 1000 -and $uid -lt 65534 -and $fields.HomeOwner -ceq "$uid" -and $fields.PasswordStatus -eq 'L' -and $fields.Admin -eq 'no' -and $fields.Groups -notmatch '(?:^|\s)(sudo|wheel|root|admin)(?:\s|$)'
        }
        '^user (lock|unlock)$' {
            $account = "$($fields.Account)" -split ':'
            $expectedStatus = if ($Invocation.Route.Id -eq 'user lock') { 'L' } else { 'P' }
            return $account.Count -eq 5 -and $account[0] -ceq $Invocation.Operand -and $account[1] -ceq "$($Plan.AccountUid)" -and $fields.PasswordStatus -eq $expectedStatus
        }
        '^docker ' {
            if ($fields.Id -cne $Plan.ContainerId) { return $false }
            if ($Invocation.Route.Id -eq 'docker stop') { return $fields.Running -eq 'false' }
            return $fields.Running -eq 'true' -and ($Invocation.Route.Id -ne 'docker restart' -or ($fields.StartedAt -and $fields.StartedAt -cne $Plan.StartedAt))
        }
        '^upgrade$' {
            $remaining = Get-PmxGuestPackagePlan -Text $State -Fields $fields
            return $remaining.Success -and -not @($remaining.Packages | Where-Object { $_ -in $Plan.Packages }).Count
        }
    }
    return $false
}

function Invoke-PmxVmRename {
    param([object[]]$Arguments = @())
    $parsed = ConvertFrom-PmxArguments -Arguments $Arguments -SwitchOptions @{ 'dry-run' = 'DryRun'; 'show-native' = 'ShowNative'; 'explain' = 'Explain' } -MinPositionals 2 -MaxPositionals 2
    if (-not $parsed.Success -or $parsed.Positionals[0] -notmatch '^[A-Za-z0-9][A-Za-z0-9_.-]{0,127}$' -or -not (Test-PmxGuestName $parsed.Positionals[1])) { Write-Host 'Use: pmx vm rename <vm> <name> [--dry-run]' -ForegroundColor Red; return }
    $session = Get-PmxManagementSession
    if (-not $session.Success) { Write-PmxDisconnectedState -Session $session; return }
    $target = Get-PmxGuestTarget $session $parsed.Positionals[0]
    if (-not $target.Success -or $target.Vm.Template -or $target.Locked) { Write-Host 'VM unavailable, locked or a template.' -ForegroundColor Red; return }
    $nextName = $parsed.Positionals[1]
    if ($target.Vm.Name -ceq $nextName) { Write-Host 'VM already has the requested name.' -ForegroundColor Green; return }
    $config = $target.Details.Config
    if (@($config.PSObject.Properties | Where-Object { $_.Name -match '^ci(?:custom|user|password|type|upgrade)$' -or ($_.Name -match '^(ide|sata|scsi|virtio)\d+$' -and "$($_.Value)" -match 'cloudinit') }).Count) { Write-Host 'Cloud-init configuration requires review before renaming this VM.' -ForegroundColor Yellow; return }
    $digest = Get-PmxConfigDigest $config
    if (-not $digest) { Write-Host 'VM configuration digest unavailable.' -ForegroundColor Red; return }
    $inventory = Get-PmxManagedVmRows -Session $session
    if (-not $inventory.Success -or @($inventory.Vms | Where-Object { $_.VmId -ne $target.Vm.VmId -and $_.Name -ieq $nextName }).Count) { Write-Host 'Requested VM name could not be confirmed available.' -ForegroundColor Red; return }
    $parameters = @{ Vmid = $target.Vm.VmId; Node = $target.Vm.Node; Name = $nextName; Digest = $digest }
    $revalidate = {
        $fresh = Get-PmxGuestTarget $session "$($target.Vm.VmId)"
        $rows = Get-PmxManagedVmRows -Session $session
        if (-not $fresh.Success -or -not (Test-PmxVmSnapshotIdentity $target.Vm $fresh.Vm) -or $fresh.Locked -or $fresh.Uuid -cne $target.Uuid -or (Get-PmxConfigDigest $fresh.Details.Config) -cne $digest -or -not $rows.Success -or @($rows.Vms | Where-Object { $_.VmId -ne $target.Vm.VmId -and $_.Name -ieq $nextName }).Count) { return [pscustomobject]@{ Success = $false; Error = 'VM identity, configuration or name availability changed.' } }
        return [pscustomobject]@{ Success = $true; Parameters = $parameters }
    }.GetNewClosure()
    $verify = {
        $fresh = Get-PmxGuestTarget $session "$($target.Vm.VmId)"
        if (-not $fresh.Success -or $fresh.Vm.Name -cne $nextName -or $fresh.Uuid -cne $target.Uuid) { return [pscustomobject]@{ Success = $false; Error = 'VM display name or identity could not be verified.' } }
        return [pscustomobject]@{ Success = $true; Message = 'Proxmox VM display name verified.' }
    }.GetNewClosure()
    $null = Invoke-PmxAmberMutation -Session $session -Operation 'vm-rename' -Parameters $parameters -Title 'RENAME VM' -Fields ([ordered]@{ VM = "$($target.Vm.Node) / $($target.Vm.VmId)"; Current = $target.Vm.Name; Requested = $nextName }) -Warnings @('The Debian hostname and saved guest link are separate.') -Options $parsed.Options -Revalidate $revalidate -Verify $verify -VmId "$($target.Vm.VmId)"
}
