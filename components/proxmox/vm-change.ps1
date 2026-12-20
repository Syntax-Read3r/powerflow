# ==============================================================================
# PowerFlow — Proxmox VM Changes
# ==============================================================================
# Domain   : Proxmox
# File     : components/proxmox/vm-change.ps1
# Purpose  : Preview, confirm, revalidate, execute, and verify approved VM changes
# Functions: Invoke-PmxVmClone, Invoke-PmxVmCpuSet, Invoke-PmxVmMemorySet,
#            Invoke-PmxVmStart, Invoke-PmxVmShutdown
# Depends  : shared.ps1, config.ps1, vm-read.ps1, clone-plan.ps1, management adapter
# ==============================================================================

function Get-PmxDesiredVmConfig {
    param(
        [Parameter(Mandatory)]$Session,
        [Parameter(Mandatory)]$Vm
    )
    $result = Invoke-ProxmoxManagementQuery -Operation 'vm-config' -Connection $Session.Connection `
        -Parameters @{ Vmid = [int]$Vm.VmId; Node = "$($Vm.Node)"; Current = $false }
    if (-not $result.Success) {
        return [pscustomobject]@{ Success = $false; Config = $null; Error = $result.Error; Result = $result }
    }
    return [pscustomobject]@{ Success = $true; Config = $result.Data; Error = ''; Result = $result }
}

function Get-PmxConfigDigest {
    param($Config)
    $digest = "$(Get-PmxObjectProperty $Config 'digest' '')"
    if ($digest -notmatch '^[a-fA-F0-9]{40}$') { return '' }
    return $digest.ToLowerInvariant()
}

function Test-PmxVmSnapshotIdentity {
    param($Expected, $Actual)
    if (-not $Expected -or -not $Actual) { return $false }
    return (
        $Expected.VmId -eq $Actual.VmId -and
        [string]::Equals("$($Expected.Name)", "$($Actual.Name)", [StringComparison]::Ordinal) -and
        [string]::Equals("$($Expected.Node)", "$($Actual.Node)", [StringComparison]::Ordinal) -and
        $Expected.Template -eq $Actual.Template
    )
}

function Invoke-PmxAmberMutation {
    param(
        [Parameter(Mandatory)]$Session,
        [Parameter(Mandatory)][string]$Operation,
        [Parameter(Mandatory)][hashtable]$Parameters,
        [Parameter(Mandatory)][string]$Title,
        [Parameter(Mandatory)][System.Collections.IDictionary]$Fields,
        [string[]]$Warnings = @(),
        [hashtable]$Options = @{},
        [Parameter(Mandatory)][scriptblock]$Revalidate,
        [Parameter(Mandatory)][scriptblock]$Verify,
        [string]$VmId = ''
    )

    $jsonChange=$Options.Json -and $Operation -in 'vm-clone','first-boot-cancel'
    $preview = Invoke-ProxmoxManagementChange -Operation $Operation -Connection $Session.Connection `
        -Parameters $Parameters -Preview
    if (-not $preview.Success) {
        if (!$jsonChange) { Write-Host "❌ Could not build the change plan: $($preview.Error)" -ForegroundColor Red }
        return [pscustomobject]@{ Success = $false; Executed = $false; Error = $preview.Error }
    }

    $showNative = $Session.Config.ShowNative -or $Options.ContainsKey('ShowNative')
    $native = if ($showNative) { "$($preview.NativeCommand)" } else { '' }
    if ($native -and $Operation -eq 'vm-clone' -and $Options.Start -and !($Options.Json -and $Options.DryRun)) {
        $Fields['Clone command']=$native
        $Fields['After checks']="qm start $VmId"
        $native=''
    }
    $dryRun = $Options.ContainsKey('DryRun')
    $confirmed = $false
    if (!($dryRun -and $jsonChange)) {
        $promptOptions=@{}
        if ($jsonChange) { $promptOptions.Json=$true }
        $confirmed = Confirm-PmxAmberPlan -Title $Title -Fields $Fields -NativeCommand $native `
            -Warnings $Warnings -DryRun:$dryRun @promptOptions
    }
    if ($dryRun) {
        Write-PmxAuditRecord -Operation $Operation -Target $Session.Connection.Label -Outcome 'dry-run' `
            -Message 'validated preview only' -VmId $VmId -DryRun -Config $Session.Config
        return [pscustomobject]@{ Success = $true; Executed = $false; DryRun = $true; Error = ''; Verification = $null; NativeCommand=$native }
    }
    if (-not $confirmed) {
        if (!$jsonChange) { Write-Host '  ⛔ Cancelled — no Proxmox state was changed.' -ForegroundColor Yellow }
        Write-PmxAuditRecord -Operation $Operation -Target $Session.Connection.Label -Outcome 'cancelled' `
            -Message 'confirmation declined or unavailable' -VmId $VmId -Config $Session.Config
        return [pscustomobject]@{ Success = $false; Executed = $false; Cancelled = $true; Error = 'cancelled' }
    }

    try { $fresh = & $Revalidate }
    catch {
        if ($Operation -notin 'vm-clone','first-boot-cancel') { throw }
        $fresh=@{Success=$false;Error='Revalidation could not be completed. No change submitted.'}
    }
    if (-not $fresh.Success) {
        if (!$jsonChange) { Write-Host "❌ Refused after revalidation: $($fresh.Error)" -ForegroundColor Red }
        Write-PmxAuditRecord -Operation $Operation -Target $Session.Connection.Label -Outcome 'refused' `
            -Message $fresh.Error -VmId $VmId -Config $Session.Config
        return [pscustomobject]@{ Success = $false; Executed = $false; Error = $fresh.Error }
    }
    $executionParameters = if ($fresh.PSObject.Properties.Name -contains 'Parameters' -and $fresh.Parameters) {
        $fresh.Parameters
    } else { $Parameters }

    try {
        $result = Invoke-ProxmoxManagementChange -Operation $Operation -Connection $Session.Connection `
            -Parameters $executionParameters
    } catch {
        if ($Operation -notin 'vm-clone','first-boot-cancel') { throw }
        $result = @{ Success=$false; Error='Change reply unavailable.' }
    }
    if ($Operation -eq 'vm-clone' -and !$result.Success) {
        $rejected=$result.FailureKind -in 'permission-denied','authentication-required','auth-required','host-key' -or
            $result.Error -match 'permission denied|permission check failed|not authorized'
        $observed=if (!$rejected) { & $Verify }
        $reason=if ($rejected) { 'Clone rejected. Check permissions.' }
            elseif ($observed.Success) { 'Clone outcome unknown. Expected VM observed after a lost reply. No follow-up changes submitted.' }
            else { "Clone outcome unknown. $($observed.Error)" }
        if (!$jsonChange) { Write-Host "⚠️  $reason Inspect VM $VmId before any retry." -ForegroundColor Yellow }
        Write-PmxAuditRecord -Operation $Operation -Target $Session.Connection.Label -Outcome 'unverified' -Message 'Clone response not verified' -VmId $VmId -Config $Session.Config
        return [pscustomobject]@{Success=$false;Executed=$true;Error=$reason;Verification=$observed;Rejected=$rejected}
    }
    if (-not $result.Success) {
        if (!$jsonChange) { Write-Host "❌ Proxmox rejected the change: $($result.Error)" -ForegroundColor Red }
        Write-PmxAuditRecord -Operation $Operation -Target $Session.Connection.Label -Outcome 'failed' `
            -Message $result.Error -VmId $VmId -Config $Session.Config
        return [pscustomobject]@{ Success = $false; Executed = $true; Error = $result.Error; Result = $result }
    }

    $verified = & $Verify
    if (-not $verified.Success) {
        $message = "Proxmox accepted the change, but verification failed: $($verified.Error)"
        if (!$jsonChange) { Write-Host "⚠️  $message" -ForegroundColor Yellow }
        Write-PmxAuditRecord -Operation $Operation -Target $Session.Connection.Label -Outcome 'unverified' `
            -Message $message -VmId $VmId -Config $Session.Config
        return [pscustomobject]@{ Success = $false; Executed = $true; Error = $message; Result = $result; Verification=$verified }
    }

    if (!$jsonChange) { Write-Host "✅ $($verified.Message)" -ForegroundColor Green }
    Write-PmxAuditRecord -Operation $Operation -Target $Session.Connection.Label -Outcome 'verified' `
        -Message $verified.Message -VmId $VmId -Config $Session.Config
    return [pscustomobject]@{ Success = $true; Executed = $true; Error = ''; Result = $result; Verification = $verified }
}

<#
.SYNOPSIS
    Validate the optional configure-after-clone settings, before anything is created.
.DESCRIPTION
    Everything is validated UP FRONT, because the alternative is discovering that "4Q" is not a
    memory size after a VM already exists. A refusal costs nothing; a half-configured clone
    costs a manual cleanup.
#>
function Get-PmxCloneConfigurePlan {
    param([hashtable]$Options, $SourceDetails)

    $steps = @()

    if ($Options.ContainsKey('Cores')) {
        $cores = 0
        if (-not [int]::TryParse("$($Options.Cores)", [ref]$cores) -or $cores -lt 1 -or $cores -gt 512) {
            return [pscustomobject]@{ Success = $false; Error = "--cores must be a whole number from 1 to 512, got '$($Options.Cores)'"; Steps = @() }
        }
        $steps += [pscustomobject]@{ Kind = 'cpu'; Operation = 'vm-set-cpu'; Value = $cores
            Display = "$cores core$(if ($cores -ne 1) { 's' })"; Field = 'Cores' }
    }

    if ($Options.ContainsKey('Memory')) {
        $memory = ConvertFrom-PmxSize "$($Options.Memory)"
        if (-not $memory.Success) {
            return [pscustomobject]@{ Success = $false; Error = "--memory: $($memory.Error)"; Steps = @() }
        }
        # Proxmox takes memory in MiB. Refusing a value that would round to zero is better than
        # silently setting 0 MiB, which is a VM that cannot boot.
        $mib = [int64]([Math]::Floor($memory.Bytes / 1MB))
        if ($mib -lt 16) {
            return [pscustomobject]@{ Success = $false; Error = "--memory must be at least 16M, got '$($Options.Memory)'"; Steps = @() }
        }
        $steps += [pscustomobject]@{ Kind = 'memory'; Operation = 'vm-set-memory'; Value = $mib
            Display = (Format-PmxBytes ($mib * 1MB)); Field = 'MemoryMiB' }
    }

    if ($Options.ContainsKey('GrowBy')) {
        $delta = ConvertFrom-PmxSize "$($Options.GrowBy)"
        if (-not $delta.Success) {
            return [pscustomobject]@{ Success = $false; Error = "--grow-by: $($delta.Error)"; Steps = @() }
        }
        if ($delta.Bytes -le 0) {
            return [pscustomobject]@{ Success = $false; Error = '--grow-by must be a positive size'; Steps = @() }
        }
        # The disk is resolved from the SOURCE layout, because the clone does not exist yet.
        # A single eligible disk is inferred; anything else is refused rather than guessed at,
        # since growing the wrong disk is not something a preview can take back.
        $eligible = @(Get-PmxGrowableVirtualDisks -Config $SourceDetails.Config)
        if (-not $eligible.Count) {
            return [pscustomobject]@{ Success = $false; Error = 'the source has no growable disk, so --grow-by cannot be planned'; Steps = @() }
        }
        if ($eligible.Count -gt 1) {
            $names = @($eligible | ForEach-Object { $_.Disk }) -join ', '
            return [pscustomobject]@{ Success = $false
                Error = "the source has several growable disks ($names); grow the clone explicitly with pmx disk grow after it exists"; Steps = @() }
        }
        $disk = $eligible[0]
        $final = [int64]$disk.SizeBytes + [int64]$delta.Bytes
        $steps += [pscustomobject]@{ Kind = 'disk'; Operation = 'vm-disk-grow'; Value = $final
            Display = "$($disk.Disk): $(Format-PmxBytes $disk.SizeBytes) -> $(Format-PmxBytes $final)  (+$(Format-PmxBytes $delta.Bytes))"
            DeltaBytes = $delta.Bytes
            NativeDelta = $(if ($delta.Bytes % 1GB) { "+$($delta.MiB)M" } else { "+$([long]($delta.Bytes/1GB))G" })
            Field = 'Size'; Disk = "$($disk.Disk)" }
    }

    return [pscustomobject]@{ Success = $true; Error = ''; Steps = @($steps) }
}

<#
.SYNOPSIS
    Run the configure steps against a clone that already exists, verifying each.
.DESCRIPTION
    NOT AN ATOMIC TRANSACTION, and deliberately so. If the clone succeeds and a later step
    fails, the VM is KEPT — an automatic destructive rollback after a successful clone is a
    worse outcome than a half-configured VM the operator can finish by hand.
    So this reports exactly what happened and returns the remaining work as commands to run.

    The confirmation already happened: the amber plan covered the whole transaction, so these
    steps do not ask again. They still verify individually, because "the command returned 0" is
    not the same as "the setting took".
#>
function Invoke-PmxCloneConfigureSteps {
    param(
        [Parameter(Mandatory)]$Session,
        [Parameter(Mandatory)][int]$VmId,
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Steps,
        $Plan=$null,
        $Deployment=$null
    )

    $outcomes = @()
    foreach ($step in $Steps) {
        if ($step.Kind -eq 'disk') {
            $disk=$Plan.Disks | Where-Object Slot -CEQ $step.Disk
            $storage=Invoke-ProxmoxManagementQuery -Operation storage-list -Connection $Session.Connection -Parameters @{Node=$Plan.Target.Node}
            $active=@($storage.Data | Where-Object { $_.storage -ceq $disk.TargetStorage -and $_.enabled -eq 1 -and $_.active -eq 1 })
            if (!$storage.Success -or $active.Count -ne 1 -or [long]$active[0].avail -lt $step.DeltaBytes) {
                $outcomes += [pscustomobject]@{Step=$step;Success=$false;Error='Cannot confirm enough available space for disk growth.'}
                break
            }
        }
        if ($Deployment) {
            $guard=Get-PmxDeploymentTarget $Session $Plan $Deployment
            if (!$guard.Success) {
                $outcomes += [pscustomobject]@{Step=$step;Success=$false;Error=$guard.Error}
                break
            }
        }
        elseif ($Plan.Target.Pool -and !(Get-PmxCloneObservation $Session $Plan).Success) {
            $outcomes += [pscustomobject]@{Step=$step;Success=$false;Error='Target identity, power or project changed. Step skipped.'}
            break
        }
        $parameters = @{ Vmid = $VmId }
        $parameters[$step.Field] = $step.Value
        if ($step.Kind -eq 'disk') { $parameters.Disk=$step.Disk; $parameters.Size=$step.NativeDelta }
        if ($Deployment) { $parameters.Digest=$Deployment.Digest }
        try { $result=Invoke-ProxmoxManagementChange -Operation $step.Operation -Connection $Session.Connection -Parameters $parameters }
        catch { $result=@{Success=$false;Error='Configuration reply unavailable. Inspect the VM.'} }
        if (-not $result.Success) {
            $outcomes += [pscustomobject]@{ Step = $step; Success = $false; Error = $result.Error
                Diagnostics = $result.Diagnostics }
            # Stop at the first failure: later steps may depend on this one, and continuing
            # would produce a VM whose state is harder to describe than "it stopped here".
            break
        }

        # Verify rather than trust the exit code.
        $verified = $true
        $detail = ''
        if ($Deployment) {
            $guard=Get-PmxDeploymentTarget $Session $Plan $Deployment -Edit $step
            $outcomes += [pscustomobject]@{Step=$step;Success=$guard.Success;Error=$guard.Error}
            if (!$guard.Success) { break }
            continue
        }
        $target = Resolve-PmxManagedVm -Selector "$VmId" -Session $Session
        if (-not $target.Success) { $verified = $false; $detail = 'the VM could not be re-read after the change' }
        else {
            $fresh = Get-PmxManagedVmDetails -Session $Session -Vm $target.Vm
            if (-not $fresh.Success) { $verified = $false; $detail = $fresh.Error }
            else {
                switch ($step.Kind) {
                    'cpu' {
                        $actual = [int](Get-PmxObjectProperty $fresh.Config 'cores' 0)
                        if ($actual -ne [int]$step.Value) { $verified = $false; $detail = "cores read back as $actual" }
                    }
                    'memory' {
                        $actual = [int64](Get-PmxObjectProperty $fresh.Config 'memory' 0)
                        if ($actual -ne [int64]$step.Value) { $verified = $false; $detail = "memory read back as $actual MiB" }
                    }
                    'disk' {
                        $grown = @($fresh.Disks | Where-Object { "$($_.Disk)" -ceq "$($step.Disk)" })
                        if (-not $grown.Count) { $verified = $false; $detail = "disk $($step.Disk) was not found after the resize" }
                        elseif ([int64]$grown[0].SizeBytes -lt [int64]$step.Value) {
                            $verified = $false
                            $detail = "disk read back as $(Format-PmxBytes $grown[0].SizeBytes), expected at least $(Format-PmxBytes $step.Value)"
                        }
                    }
                }
            }
        }
        $outcomes += [pscustomobject]@{ Step = $step; Success = $verified
            Error = $(if ($verified) { '' } else { $detail }); Diagnostics = $null }
        if (-not $verified) { break }
    }
    return @($outcomes)
}

<#
.SYNOPSIS
    Report what succeeded, what did not, and how to finish by hand.
#>
function Show-PmxCloneConfigureOutcome {
    param(
        [Parameter(Mandatory)][int]$VmId,
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Planned,
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Outcomes
    )

    Write-Host ''
    foreach ($outcome in $Outcomes) {
        if ($outcome.Success) { Write-Host "  [OK] $($outcome.Step.Display)" -ForegroundColor Green }
        else { Write-Host "  [X]  $($outcome.Step.Display)  -  $($outcome.Error)" -ForegroundColor Red }
    }

    $failed = @($Outcomes | Where-Object { -not $_.Success })
    if (-not $failed.Count -and $Outcomes.Count -eq $Planned.Count) { return $true }

    # Anything planned but never attempted, because an earlier step stopped the run.
    $attempted = @($Outcomes | ForEach-Object { $_.Step.Kind })
    $skipped = @($Planned | Where-Object { $attempted -notcontains $_.Kind })
    foreach ($step in $skipped) {
        Write-Host "  [-]  $($step.Display)  -  not attempted" -ForegroundColor DarkGray
    }

    Write-Host ''
    Write-Host "  VM $VmId was KEPT. Nothing is rolled back: deleting a successfully cloned VM" -ForegroundColor Yellow
    Write-Host '  because a later setting failed would be the more destructive choice.' -ForegroundColor Yellow
    Write-Host ''
    Write-Host '  Continue manually:' -ForegroundColor DarkGray
    foreach ($step in (@($failed | ForEach-Object { $_.Step }) + $skipped)) {
        switch ($step.Kind) {
            'cpu'    { Write-Host "    pmx vm cpu $VmId $($step.Value)" -ForegroundColor Yellow }
            'memory' { Write-Host "    pmx vm memory $VmId $($step.Value)M" -ForegroundColor Yellow }
            'disk'   { Write-Host "    pmx disk grow $VmId $(Format-PmxBytes $step.Value)" -ForegroundColor Yellow }
        }
    }
    Write-Host "    pmx vm show $VmId" -ForegroundColor Yellow
    Write-Host ''
    return $false
}
function Write-PmxCloneRefusal {
    param($Reason,$JsonMode,$Arguments)
    if (!$JsonMode) { Write-Host $Reason -ForegroundColor Red; return }
    Write-PmxJson ([ordered]@{
        operation='clone'; dry_run=($Arguments -contains '--dry-run'); executed=$false; verified=$false
        start_requested=($Arguments -contains '--start'); setup_requested=($Arguments -contains '--first-boot-setup')
        start_attempted=$false; start_verified=$false; power_state='unknown'; workflow_state='refused'
        hostname_state='not-attempted'; fingerprint_state='not-attempted'; result=$null; plan=$null
        diagnostic=@{state='refused';reason=(ConvertTo-PmxDisplayText $Reason)}
    })
}

function Get-PmxOwnerPower {
    param($Session,$Target)
    try {
        $query=Invoke-ProxmoxManagementQuery -Operation vm-status -Connection $Session.Connection -Parameters @{Vmid=[int]$Target.VmId;Node=$Target.Node}
        if ($query.Success -and $query.Data.status -cin 'stopped','running') { return $query.Data.status }
    } catch {}
    'unknown'
}

function Invoke-PmxVmClone {
    param([object[]]$Arguments = @())

    $switches = Get-PmxGlobalSwitchMap
    # --full is accepted so nobody's existing command breaks, but it has never DONE anything:
    # Options.Full is read nowhere, and the clone parameters below hardcode Full = $true. It is
    # gone from the help text rather than advertised as a choice the user does not have.
    $jsonMode=$Arguments -contains '--json'
    $switches['start'] = 'Start'
    $switches['first-boot-setup'] = 'Setup'
    $switches['full'] = 'Full'
    # --show prints the final managed config after every requested change verifies.
    $switches['show'] = 'Show'
    $parsed = ConvertFrom-PmxArguments -Arguments $Arguments `
        -ValueOptions @{
            'source' = 'Source'; 'source-vmid' = 'Source'; 'new-vmid' = 'NewVmid'; 'name' = 'Name'
            # PF-FEAT-003: clone -> size CPU/RAM -> grow the boot disk, as one guarded workflow.
            # --vmid is the same thing as --new-vmid under the name a native `qm clone` user
            # already has in their head. It stays OPTIONAL: PowerFlow allocates the next free
            # VMID, and an explicit one is only useful when something external expects it.
            'vmid' = 'NewVmid'; 'cores' = 'Cores'; 'memory' = 'Memory'; 'grow-by' = 'GrowBy'; 'pool' = 'Pool'
        } `
        -SwitchOptions $switches -MaxPositionals 3
    if (-not $parsed.Success) {
        # The shared parser's message is accurate but generic ("expected at most 3 positional
        # value(s)"). Append what to type instead — an error that only says what was wrong
        # leaves the user to guess the shape.
        Write-PmxCloneRefusal "❌ $($parsed.Error)" $jsonMode $Arguments
        if (!$jsonMode) { Write-Host '   Use: pmx vm clone <template> <name>' -ForegroundColor DarkGray }
        return
    }
    if ($parsed.Options.Help) { Show-PmxHelp; return }

    # `pmx vm clone debian-base docker-host` — the everyday form.
    #
    # Cloning a template is the most common Proxmox task, and it had the worst ergonomics in
    # pmx: four flags, three flag names to remember, and the magic value `auto` — which is the
    # ONLY value the system accepts anyway (config.ps1 rejects any other vmid-policy). Two
    # positionals now mean source and name, with the VMID resolved automatically; the amber
    # preview prints the resolved VMID before you confirm, so nothing becomes invisible.
    #
    # `pmx disk grow 101 50G` in the same file already reads this way. Clone was the outlier.
    for ($index=0; $index -lt $Arguments.Count-1; $index++) {
        if ($Arguments[$index] -in '--start','--first-boot-setup' -and "$($Arguments[$index+1])" -notlike '--*') {
            Write-PmxCloneRefusal '❌ Start and setup switches take no values. Put positional arguments first.' $jsonMode $Arguments
            return
        }
    }
    if ($parsed.Positionals.Count) {
        # Only the IDENTITY options conflict with positionals. --cores/--memory/--grow-by are
        # modifiers that combine with the positional form, which is the whole point of
        # `pmx vm clone 100 web-prod --cores 2`.
        $named = $parsed.Options.ContainsKey('Source') -or $parsed.Options.ContainsKey('Name')
        if ($named -or ($parsed.Positionals.Count -eq 3 -and $parsed.Options.ContainsKey('NewVmid')) -or $parsed.Positionals.Count -notin @(2, 3)) {
            Write-PmxCloneRefusal '❌ Use: pmx vm clone <template> <name>' $jsonMode $Arguments
            if (!$jsonMode) { Write-Host '       pmx vm clone <template> <new-vmid> <name>      (to choose the VMID)' -ForegroundColor DarkGray }
            if (!$jsonMode) { Write-Host '       pmx vm clone --source <t> --name <n>           (script-friendly)' -ForegroundColor DarkGray }
            return
        }
        $parsed.Options.Source = $parsed.Positionals[0]
        if ($parsed.Positionals.Count -eq 3) {
            $parsed.Options.NewVmid = $parsed.Positionals[1]
            $parsed.Options.Name    = $parsed.Positionals[2]
        }
        else {
            $parsed.Options.Name    = $parsed.Positionals[1]
        }
    }
    # NewVmid is no longer required: 'auto' is the only policy the tool supports, so demanding
    # the user type it was ceremony. Source and Name genuinely cannot be guessed.
    if (-not $parsed.Options.ContainsKey('NewVmid')) { $parsed.Options.NewVmid = 'auto' }
    foreach ($required in @('Source', 'Name')) {
        if (-not $parsed.Options.ContainsKey($required)) {
            Write-PmxCloneRefusal "❌ Missing required clone option: $required." $jsonMode $Arguments
            if (!$jsonMode) { Write-Host '   Use: pmx vm clone <template> <name>' -ForegroundColor DarkGray }
            return
        }
    }
    if (-not (Test-PmxGuestName $parsed.Options.Name)) {
        Write-PmxCloneRefusal '❌ VM names must be lowercase DNS-style names without spaces.' $jsonMode $Arguments
        return
    }

    $session = Get-PmxManagementSession
    if (-not $session.Success) {
        if ($jsonMode) { Write-PmxCloneRefusal 'Proxmox connection unavailable.' $true $Arguments }
        else { Write-PmxDisconnectedState -Session $session }
        return
    }
    $mode = Get-PmxOutputMode -Options $parsed.Options -Config $session.Config
    if (-not $mode.Success) { Write-PmxCloneRefusal "❌ $($mode.Error)" $jsonMode $Arguments; return }
    $jsonMode = $mode.Mode -eq 'json'
    if ($jsonMode) { $parsed.Options.Json=$true }
    $source = Resolve-PmxManagedVm -Selector "$($parsed.Options.Source)" -Session $session
    if (-not $source.Success) { Write-PmxCloneRefusal "❌ $($source.Error)" $jsonMode $Arguments; return }
    if (-not $source.Vm.Template) { Write-PmxCloneRefusal '❌ Clone source must be a Proxmox template.' $jsonMode $Arguments; return }
    if ($source.Vm.Status -ne 'stopped') { Write-PmxCloneRefusal '❌ Clone source must be stopped.' $jsonMode $Arguments; return }
    $pool=$parsed.Options.Pool
    if ($parsed.Options.ContainsKey('Pool') -and !(Test-PmxPoolId $pool)) {
        Write-PmxCloneRefusal '❌ Invalid pool path. Supply one exact visible resource pool ID.' $jsonMode $Arguments
        return
    }

    $newVmid = 0
    if ("$($parsed.Options.NewVmid)" -eq 'auto') {
        $next = Invoke-ProxmoxManagementQuery -Operation 'next-id' -Connection $session.Connection
        if (-not $next.Success -or -not (Test-PmxVmId $next.Data)) { Write-PmxCloneRefusal "❌ Could not obtain the next VMID: $($next.Error)" $jsonMode $Arguments; return }
        $newVmid = [int]$next.Data
    }
    elseif (Test-PmxVmId $parsed.Options.NewVmid) {
        $newVmid = [int]$parsed.Options.NewVmid
        $free = Invoke-ProxmoxManagementQuery -Operation 'next-id' -Connection $session.Connection -Parameters @{ Vmid = $newVmid }
        if (-not $free.Success) { Write-PmxCloneRefusal "❌ VMID $newVmid is not available: $($free.Error)" $jsonMode $Arguments; return }
    }
    else { Write-PmxCloneRefusal '❌ --new-vmid must be auto or an integer from 100 to 999999999.' $jsonMode $Arguments; return }

    $inventory = Get-PmxManagedVmRows -Session $session
    if (-not $inventory.Success) { Write-PmxCloneRefusal "❌ $($inventory.Error)" $jsonMode $Arguments; return }
    if (@($inventory.Vms | Where-Object VmId -eq $newVmid).Count) { Write-PmxCloneRefusal "❌ VMID $newVmid is already in use." $jsonMode $Arguments; return }
    if (@($inventory.Vms | Where-Object { [string]::Equals($_.Name, "$($parsed.Options.Name)", [StringComparison]::OrdinalIgnoreCase) }).Count) {
        Write-PmxCloneRefusal "❌ A VM already uses the name '$($parsed.Options.Name)'." $jsonMode $Arguments; return
    }

    $sourceDetails = Get-PmxManagedVmDetails -Session $session -Vm $source.Vm
    if (-not $sourceDetails.Success) { Write-PmxCloneRefusal "❌ $($sourceDetails.Error)" $jsonMode $Arguments; return }
    if ($pool -and (!(Get-PmxConfigDigest $sourceDetails.Config) -or $sourceDetails.Config.lock -or $sourceDetails.Status.status -cne 'stopped')) {
        Write-PmxCloneRefusal '❌ A stopped, unlocked template with a configuration digest is required.' $jsonMode $Arguments; return
    }
    $configure = Get-PmxCloneConfigurePlan -Options $parsed.Options -SourceDetails $sourceDetails
    if (-not $configure.Success) {
        Write-PmxCloneRefusal "❌ $($configure.Error)" $jsonMode $Arguments
        if (!$jsonMode) { Write-Host '   Nothing was created; the whole plan is validated before the clone starts.' -ForegroundColor DarkGray }
        return
    }
    $configureSteps = @($configure.Steps)
    $deploy=$parsed.Options.Start -or $parsed.Options.Setup
    $guarded=$deploy -or $parsed.Options.GrowBy
    $planned = New-PmxClonePlan -Session $session -SourceDetails $sourceDetails -TargetVmId $newVmid -TargetName "$($parsed.Options.Name)" -Pool $pool -Options $parsed.Options -Steps $configureSteps
    if (-not $planned.Success) { Write-PmxCloneRefusal "❌ $($planned.Error)" $jsonMode $Arguments; return }
    $clonePlan = $planned.Plan

    $parameters = @{ SourceVmid = $source.Vm.VmId; NewVmid = $newVmid; Name = "$($parsed.Options.Name)"; Full = $true }
    if ($pool) { $parameters.Pool=$pool }
    $sourceSnapshot = $source.Vm
    $sourceDigest = Get-PmxConfigDigest $sourceDetails.Config
    $revalidate = {
        if ($pool -or $guarded) {
            $selected=Get-PmxManagementSession
            if (!$selected.Success -or $selected.Node -cne $session.Node -or
                $selected.Connection.Transport -cne $session.Connection.Transport -or
                $selected.Connection.Target -cne $session.Connection.Target -or
                $selected.Connection.Port -ne $session.Connection.Port -or
                $selected.Connection.Label -cne $session.Connection.Label) {
                return @{Success=$false;Error='Proxmox connection changed after confirmation.'}
            }
        }
        $freshSource = Resolve-PmxManagedVm -Selector "$($sourceSnapshot.VmId)" -Session $session
        if (-not $freshSource.Success -or -not (Test-PmxVmSnapshotIdentity $sourceSnapshot $freshSource.Vm) -or
            -not $freshSource.Vm.Template -or $freshSource.Vm.Status -ne 'stopped') {
            return [pscustomobject]@{ Success = $false; Error = 'source identity, template state, or power state changed after confirmation' }
        }
        $freshInventory = Get-PmxManagedVmRows -Session $session
        if (-not $freshInventory.Success) { return [pscustomobject]@{ Success = $false; Error = $freshInventory.Error } }
        if (@($freshInventory.Vms | Where-Object { $_.VmId -eq $newVmid -or [string]::Equals($_.Name, "$($parsed.Options.Name)", [StringComparison]::OrdinalIgnoreCase) }).Count) {
            return [pscustomobject]@{ Success = $false; Error = 'the target VMID or name became occupied after confirmation' }
        }
        $stillFree = Invoke-ProxmoxManagementQuery -Operation 'next-id' -Connection $session.Connection -Parameters @{ Vmid = $newVmid }
        if (-not $stillFree.Success) { return [pscustomobject]@{ Success = $false; Error = 'the target VMID became unavailable after confirmation' } }
        $freshDetails = Get-PmxManagedVmDetails -Session $session -Vm $freshSource.Vm
        if (-not $freshDetails.Success) { return [pscustomobject]@{ Success = $false; Error = $freshDetails.Error } }
        if ((Get-PmxConfigDigest $freshDetails.Config) -cne $sourceDigest) {
            return [pscustomobject]@{ Success = $false; Error = 'source template configuration changed after confirmation' }
        }
        if ($pool -and ($freshDetails.Config.lock -or $freshDetails.Status.status -cne 'stopped' -or
            $parameters.Pool -cne $pool -or $freshSource.Vm.Pool -cne $sourceSnapshot.Pool)) {
            return @{Success=$false;Error='Source lock, power or resource pool changed.'}
        }
        $freshSteps=Get-PmxCloneConfigurePlan -Options $parsed.Options -SourceDetails $freshDetails
        if (!$freshSteps.Success) { return $freshSteps }
        $freshPlanResult = New-PmxClonePlan -Session $session -SourceDetails $freshDetails -TargetVmId $newVmid -TargetName "$($parsed.Options.Name)" -Pool $pool -Options $parsed.Options -Steps $freshSteps.Steps
        if (-not $freshPlanResult.Success) { return $freshPlanResult }
        if (-not (Test-PmxClonePlanIdentity -Expected $clonePlan -Actual $freshPlanResult.Plan)) {
            return [pscustomobject]@{ Success = $false; Error = 'clone disk placement or size changed after confirmation, or cluster or pool identity changed' }
        }
        return [pscustomobject]@{ Success = $true; Error = ''; Parameters = $parameters }
    }.GetNewClosure()
    $deployment=if ($guarded) { New-PmxDeployment $clonePlan }
    $verify = {
        try {
            if ($guarded) { return Get-PmxDeploymentTarget $session $clonePlan $deployment -Initial }
            Get-PmxCloneObservation $session $clonePlan
        }
        catch { @{ Success=$false; State='outcome unknown'; Error='Could not confirm VM identity and placement.' } }
    }.GetNewClosure()
    # PF-FEAT-003: the optional configure steps are validated and planned BEFORE anything is
    # created, and folded into the single preview — so one confirmation covers the whole
    # transaction rather than asking again per setting.

    $fields = [ordered]@{
        'Source VMID' = $source.Vm.VmId
        'Source name' = $source.Vm.Name
        'Source type' = 'Template'
        'Node'        = $source.Vm.Node
        'New VMID'    = $newVmid
        'New name'    = $parsed.Options.Name
        'Clone type'  = 'Full, independent copy'
        'Placement'   = $clonePlan.PlacementPolicy
        'Initial size' = $clonePlan.ProvisionedDisplay
    }
    $warnings = @()
    if ($pool) {
        $fields['Resource pool']=$pool
        $warnings+='Direct pool membership can change inherited access and backup selection.'
    }
    # Every requested change appears in the plan the user confirms.
    foreach ($step in $configureSteps) {
        $label = switch ($step.Kind) { 'cpu' { 'Set CPU' } 'memory' { 'Set memory' } 'disk' { 'Grow disk' } }
        $fields[$label] = $step.Display
    }
    if ($clonePlan.Setup) {
        $fields['First boot']='Register one job on the stopped clone before any start.'
        $fields['Guest setup']="Back up and sync Debian hostname and 127.0.1.1 to $($clonePlan.Target.Name) via agent."
        $fields['SSH host key']='Verify Ed25519 before and after a rename. SSH trust stays unchanged.'
        $warnings+='Review missing, changed or duplicate keys independently.'
    }
    if ($clonePlan.Start) {
        $fields['Power']="Start VM $newVmid once after verification. Autostart stays unchanged."
        $warnings+='This VM may come online immediately.'
        if ($clonePlan.Setup) { $fields['Wait']='Follow the job through its 180-second readiness window.' }
    } elseif ($clonePlan.Setup) {
        $fields['Power']='Leave stopped, pending first boot.'
    }
    if ($configureSteps.Count) {
        # Said before confirmation, not after a failure. The operator should know the shape of
        # the risk while declining is still free.
        # This is not an atomic transaction. Keep the VM after a partial outcome.
        $warnings += 'If a later step fails, the clone is kept and remaining changes stop.'
    }
    if ($session.Config.Explain -or $parsed.Options.ContainsKey('Explain')) {
        $warnings += 'Placement is same-as-source for every disk; no target-storage override is requested.'
        $warnings += 'Provisioned capacity is configured virtual capacity, not allocated thin-pool blocks.'
    }
    if (-not $jsonMode) { Show-PmxClonePlacement -Plan $clonePlan }
    $mutation = Invoke-PmxAmberMutation -Session $session -Operation 'vm-clone' -Parameters $parameters `
        -Title 'CLONE VM' -Fields $fields -Warnings $warnings -Options $parsed.Options -Revalidate $revalidate -Verify $verify -VmId "$newVmid"

    # The configure steps run ONLY after the clone is verified to exist. A dry run reaches here
    # with Executed = $false and must perform zero mutations — the plan above was the output.
    $configureOk = $true
    $outcomes=@()
    if ($configureSteps.Count -and $mutation -and $mutation.Success -and $mutation.Executed) {
        $outcomes = @(Invoke-PmxCloneConfigureSteps -Session $session -VmId $newVmid -Steps $configureSteps -Plan $clonePlan -Deployment $deployment)
        if (-not $jsonMode) {
            $configureOk = Show-PmxCloneConfigureOutcome -VmId $newVmid -Planned $configureSteps -Outcomes $outcomes
        }
        else {
            $configureOk = -not @($outcomes | Where-Object { -not $_.Success }).Count
        }
    }

    # --show prints the final config, but only once everything verified: showing a
    # half-configured VM as the result of a successful command would be misleading.
    if ($guarded -and $mutation.Executed) {
        if ($mutation.Success -and $configureOk) {
            try { Invoke-PmxDeployment $session $clonePlan $deployment -Json:$jsonMode }
            catch { $deployment.Error='Could not confirm the last stage. Check current status.'; $deployment.Power='unknown' }
        } else {
            $deployment.Error=if (!$configureOk) { 'Configuration incomplete.' } else { $mutation.Error }
            $deployment.Power=Get-PmxOwnerPower $session $clonePlan.Target
        }
        if (!$jsonMode -and ($deploy -or !$deployment.Complete)) { Show-PmxDeployment $clonePlan $deployment }
    }
    if (-not $jsonMode -and $mutation -and $mutation.Success -and $mutation.Executed -and (!$deploy -or $deployment.Complete)) {
        if ($parsed.Options.ContainsKey('Show') -and $configureOk) {
            Show-PmxManagedVm -Arguments @("$newVmid")
        }
        elseif ($configureOk -and !$deploy) {
            Write-Host "  Next:  pmx vm show $newVmid" -ForegroundColor DarkGray
        }
    }

    if (!$jsonMode -and $mutation.Executed -and !$mutation.Success -and $configureSteps.Count) {
        Write-Host "  Skipped all follow-up steps. Inspect VM $newVmid before taking further action." -ForegroundColor Yellow
    }
    if ($jsonMode -and $mutation) {
        if (!$configureOk) { $mutation.Success=$false }
        if (!$mutation.Success) {
            $why=if (!$configureOk) { 'partially configured' } elseif ($mutation.Cancelled) { 'cancelled' }
                elseif (!$mutation.Executed -or $mutation.Rejected) { 'rejected' }
                elseif ($mutation.Verification.Success) { 'outcome unknown' } else { $mutation.Verification.State }
            $diagnostic=[ordered]@{
                state=$why; observed_pool=$mutation.Verification.Pool; membership=$mutation.Verification.Membership
                completed=@($outcomes | Where-Object Success | ForEach-Object { $_.Step.Kind })
                failed=@($outcomes | Where-Object { !$_.Success } | ForEach-Object { $_.Step.Kind })
                skipped=@($configureSteps | Select-Object -Skip $outcomes.Count | ForEach-Object Kind)
            }
            Add-Member -InputObject $mutation -NotePropertyName Diagnostic -NotePropertyValue $diagnostic
        }
        $verifiedTarget = if ($mutation.Verification -and $mutation.Verification.Data) { $mutation.Verification.Data } else { $null }
        Write-PmxJson (ConvertTo-PmxCloneContract -Plan $clonePlan -Mutation $mutation -VerifiedTarget $verifiedTarget -Deployment $deployment)
    }
}

function Get-PmxSetInvocation {
    param(
        [object[]]$Arguments,
        [Parameter(Mandatory)][string]$ValueOption,
        [Parameter(Mandatory)][string]$ValueProperty,
        # Named so the usage error is self-contained. Without it the message read
        # "use: <vmid|name> --size <value>, ..." with no clue which command it belonged to.
        [string]$CommandName = "pmx vm"
    )

    $valueOptions = @{ $ValueOption = $ValueProperty }
    $parsed = ConvertFrom-PmxArguments -Arguments $Arguments -ValueOptions $valueOptions `
        -SwitchOptions (Get-PmxGlobalSwitchMap) -MaxPositionals 2
    if (-not $parsed.Success) { return $parsed }

    if ($parsed.Positionals.Count -eq 1 -and $parsed.Options.ContainsKey($ValueProperty)) {
        $parsed.Options.Vm = $parsed.Positionals[0]
    }
    elseif ($parsed.Positionals.Count -eq 2 -and -not $parsed.Options.ContainsKey($ValueProperty)) {
        $parsed.Options.Vm = $parsed.Positionals[0]
        $parsed.Options[$ValueProperty] = $parsed.Positionals[1]
    }
    else {
        return [pscustomobject]@{ Success = $false; Options = $parsed.Options; Positionals = $parsed.Positionals; Error = "use: $CommandName <vmid|name> <value>   (or: $CommandName <vmid|name> --$ValueOption <value>)" }
    }
    return $parsed
}

function Invoke-PmxVmCpuSet {
    param([object[]]$Arguments = @())

    if (@($Arguments | Where-Object { "$_" -eq '--help' }).Count) { Show-PmxHelp; return }
    $parsed = Get-PmxSetInvocation -Arguments $Arguments -ValueOption 'cores' -ValueProperty 'Cores' -CommandName 'pmx vm cpu'
    if (-not $parsed.Success) { Write-Host "❌ $($parsed.Error)" -ForegroundColor Red; return }
    $cores = 0
    if (-not [int]::TryParse("$($parsed.Options.Cores)", [ref]$cores) -or $cores -lt 1 -or $cores -gt 1024) {
        Write-Host '❌ --cores must be an integer from 1 to 1024.' -ForegroundColor Red; return
    }
    $session = Get-PmxManagementSession
    if (-not $session.Success) { Write-PmxDisconnectedState -Session $session; return }
    $resolved = Resolve-PmxManagedVm -Selector "$($parsed.Options.Vm)" -Session $session
    if (-not $resolved.Success) { Write-PmxResolveFailure -Resolved $resolved; return }
    if ($resolved.Vm.Template) { Write-Host '❌ Clone the template before changing its CPU allocation.' -ForegroundColor Red; return }
    $desired = Get-PmxDesiredVmConfig -Session $session -Vm $resolved.Vm
    if (-not $desired.Success) { Write-Host "❌ $($desired.Error)" -ForegroundColor Red; return }
    $current = [int](Get-PmxObjectProperty $desired.Config 'cores' 1)
    $sockets = [int](Get-PmxObjectProperty $desired.Config 'sockets' 1)
    if ($current -eq $cores) { Write-Host "✅ VM $($resolved.Vm.VmId) already has $cores core(s) per socket; nothing changed." -ForegroundColor Green; return }
    $digest = Get-PmxConfigDigest $desired.Config
    if (-not $digest) { Write-Host '❌ Proxmox did not return a configuration digest; refusing a race-prone update.' -ForegroundColor Red; return }
    $nodeStatus = Invoke-ProxmoxManagementQuery -Operation 'node-status' -Connection $session.Connection -Parameters @{ Node = $resolved.Vm.Node }
    $logical = if ($nodeStatus.Success) { [int](Get-PmxObjectProperty (Get-PmxObjectProperty $nodeStatus.Data 'cpuinfo' $null) 'cpus' 0) } else { 0 }
    $total = $cores * [math]::Max(1, $sockets)
    $warnings = @("Proxmox cores are per socket: $cores × $sockets socket(s) = $total vCPU(s).")
    if ($logical -gt 0 -and $total -ge [math]::Ceiling($logical * 0.8)) { $warnings += "This assigns $total of the node's $logical logical CPUs." }
    $parameters = @{ Vmid = $resolved.Vm.VmId; Cores = $cores; Digest = $digest }
    $snapshot = $resolved.Vm
    $revalidate = {
        $freshVm = Resolve-PmxManagedVm -Selector "$($snapshot.VmId)" -Session $session
        if (-not $freshVm.Success -or -not (Test-PmxVmSnapshotIdentity $snapshot $freshVm.Vm)) { return [pscustomobject]@{ Success = $false; Error = 'VM identity changed after confirmation' } }
        $freshConfig = Get-PmxDesiredVmConfig -Session $session -Vm $freshVm.Vm
        if (-not $freshConfig.Success) { return [pscustomobject]@{ Success = $false; Error = $freshConfig.Error } }
        $freshDigest = Get-PmxConfigDigest $freshConfig.Config
        if ($freshDigest -cne $digest -or [int](Get-PmxObjectProperty $freshConfig.Config 'cores' 1) -ne $current) { return [pscustomobject]@{ Success = $false; Error = 'VM CPU configuration changed after confirmation' } }
        return [pscustomobject]@{ Success = $true; Error = ''; Parameters = @{ Vmid = $snapshot.VmId; Cores = $cores; Digest = $freshDigest } }
    }.GetNewClosure()
    $verify = {
        $freshConfig = Get-PmxDesiredVmConfig -Session $session -Vm $snapshot
        if (-not $freshConfig.Success -or [int](Get-PmxObjectProperty $freshConfig.Config 'cores' 0) -ne $cores) { return [pscustomobject]@{ Success = $false; Error = 'desired core count was not returned' } }
        return [pscustomobject]@{ Success = $true; Error = ''; Message = "VM $($snapshot.VmId) now requests $cores core(s) per socket ($total vCPU total)." }
    }.GetNewClosure()
    $fields = [ordered]@{ VM = "$($snapshot.VmId) $($snapshot.Name)"; Current = "$current core(s) per socket"; Requested = "$cores core(s) per socket"; 'Total vCPUs' = $total }
    $null = Invoke-PmxAmberMutation -Session $session -Operation 'vm-set-cpu' -Parameters $parameters `
        -Title 'CHANGE VM CPU' -Fields $fields -Warnings $warnings -Options $parsed.Options -Revalidate $revalidate -Verify $verify -VmId "$($snapshot.VmId)"
}

function Invoke-PmxVmMemorySet {
    param([object[]]$Arguments = @())

    if (@($Arguments | Where-Object { "$_" -eq '--help' }).Count) { Show-PmxHelp; return }
    $parsed = Get-PmxSetInvocation -Arguments $Arguments -ValueOption 'size' -ValueProperty 'Size' -CommandName 'pmx vm memory'
    if (-not $parsed.Success) { Write-Host "❌ $($parsed.Error)" -ForegroundColor Red; return }
    $size = ConvertFrom-PmxSize -Value "$($parsed.Options.Size)" -Kind memory
    if (-not $size.Success -or $size.MiB -gt [int]::MaxValue) { Write-Host "❌ $($size.Error)" -ForegroundColor Red; return }
    $session = Get-PmxManagementSession
    if (-not $session.Success) { Write-PmxDisconnectedState -Session $session; return }
    $resolved = Resolve-PmxManagedVm -Selector "$($parsed.Options.Vm)" -Session $session
    if (-not $resolved.Success) { Write-PmxResolveFailure -Resolved $resolved; return }
    if ($resolved.Vm.Template) { Write-Host '❌ Clone the template before changing its memory allocation.' -ForegroundColor Red; return }
    $desired = Get-PmxDesiredVmConfig -Session $session -Vm $resolved.Vm
    if (-not $desired.Success) { Write-Host "❌ $($desired.Error)" -ForegroundColor Red; return }
    $current = [long](Get-PmxObjectProperty $desired.Config 'memory' 0)
    if ($current -eq $size.MiB) { Write-Host "✅ VM $($resolved.Vm.VmId) already requests $($size.Canonical); nothing changed." -ForegroundColor Green; return }
    $digest = Get-PmxConfigDigest $desired.Config
    if (-not $digest) { Write-Host '❌ Proxmox did not return a configuration digest; refusing a race-prone update.' -ForegroundColor Red; return }
    $nodeStatus = Invoke-ProxmoxManagementQuery -Operation 'node-status' -Connection $session.Connection -Parameters @{ Node = $resolved.Vm.Node }
    $nodeMemory = if ($nodeStatus.Success) { [long](Get-PmxObjectProperty (Get-PmxObjectProperty $nodeStatus.Data 'memory' $null) 'total' 0) } else { 0L }
    $warnings = @("Requested memory: $($size.Canonical); Proxmox value: $($size.MiB) MiB.")
    if ($nodeMemory -gt 0 -and $size.Bytes -ge ($nodeMemory * 0.8)) { $warnings += "This assigns at least 80% of the node's $(Format-PmxBytes $nodeMemory) memory." }
    $parameters = @{ Vmid = $resolved.Vm.VmId; MemoryMiB = [int]$size.MiB; Digest = $digest }
    $snapshot = $resolved.Vm
    $revalidate = {
        $freshVm = Resolve-PmxManagedVm -Selector "$($snapshot.VmId)" -Session $session
        if (-not $freshVm.Success -or -not (Test-PmxVmSnapshotIdentity $snapshot $freshVm.Vm)) { return [pscustomobject]@{ Success = $false; Error = 'VM identity changed after confirmation' } }
        $freshConfig = Get-PmxDesiredVmConfig -Session $session -Vm $freshVm.Vm
        if (-not $freshConfig.Success) { return [pscustomobject]@{ Success = $false; Error = $freshConfig.Error } }
        $freshDigest = Get-PmxConfigDigest $freshConfig.Config
        if ($freshDigest -cne $digest -or [long](Get-PmxObjectProperty $freshConfig.Config 'memory' 0) -ne $current) { return [pscustomobject]@{ Success = $false; Error = 'VM memory configuration changed after confirmation' } }
        return [pscustomobject]@{ Success = $true; Error = ''; Parameters = @{ Vmid = $snapshot.VmId; MemoryMiB = [int]$size.MiB; Digest = $freshDigest } }
    }.GetNewClosure()
    $verify = {
        $freshConfig = Get-PmxDesiredVmConfig -Session $session -Vm $snapshot
        if (-not $freshConfig.Success -or [long](Get-PmxObjectProperty $freshConfig.Config 'memory' 0) -ne $size.MiB) { return [pscustomobject]@{ Success = $false; Error = 'desired memory value was not returned' } }
        return [pscustomobject]@{ Success = $true; Error = ''; Message = "VM $($snapshot.VmId) now requests $($size.Canonical)." }
    }.GetNewClosure()
    $fields = [ordered]@{ VM = "$($snapshot.VmId) $($snapshot.Name)"; Current = "$(Format-PmxBytes ($current * 1MB)) ($current MiB)"; Requested = "$($size.Canonical) ($($size.MiB) MiB)" }
    $null = Invoke-PmxAmberMutation -Session $session -Operation 'vm-set-memory' -Parameters $parameters `
        -Title 'CHANGE VM MEMORY' -Fields $fields -Warnings $warnings -Options $parsed.Options -Revalidate $revalidate -Verify $verify -VmId "$($snapshot.VmId)"
}

function Get-PmxLifecycleInvocation {
    param([object[]]$Arguments)
    return (Get-PmxReadInvocation -Arguments $Arguments -RequireSelector -PositionalSelectorOnly)
}

function Invoke-PmxVmLifecycleChange {
    param(
        # [AllowEmptyCollection()] is LOAD-BEARING. Invoke-PmxVmStart and Invoke-PmxVmShutdown
        # both default $Arguments to @() and pass it straight through, so a bare
        # `pmx vm start` crashed on parameter binding before this body could run. The body
        # already resolves an empty selector through the VM picker.
        [Parameter(Mandatory)][AllowEmptyCollection()][object[]]$Arguments,
        [Parameter(Mandatory)][ValidateSet('start', 'shutdown')][string]$Action
    )
    if (@($Arguments | Where-Object { "$_" -eq '--help' }).Count) { Show-PmxHelp; return }
    $parsed = Get-PmxLifecycleInvocation -Arguments $Arguments
    if (-not $parsed.Success) { Write-Host "❌ $($parsed.Error)" -ForegroundColor Red; return }
    $session = Get-PmxManagementSession
    if (-not $session.Success) { Write-PmxDisconnectedState -Session $session; return }
    $resolved = Resolve-PmxManagedVm -Selector "$($parsed.Options.Selector)" -Session $session
    if (-not $resolved.Success) { Write-PmxResolveFailure -Resolved $resolved; return }
    if ($resolved.Vm.Template) { Write-Host '❌ Templates cannot be started or shut down.' -ForegroundColor Red; return }
    $wanted = if ($Action -eq 'start') { 'running' } else { 'stopped' }
    if ($resolved.Vm.Status -eq $wanted) { Write-Host "✅ VM $($resolved.Vm.VmId) is already $wanted; nothing changed." -ForegroundColor Green; return }
    if ($Action -eq 'start' -and $resolved.Vm.Status -ne 'stopped') { Write-Host "❌ VM is '$($resolved.Vm.Status)', not stopped." -ForegroundColor Red; return }
    if ($Action -eq 'shutdown' -and $resolved.Vm.Status -ne 'running') { Write-Host "❌ VM is '$($resolved.Vm.Status)', not running." -ForegroundColor Red; return }
    $snapshot = $resolved.Vm
    $operation = if ($Action -eq 'start') { 'vm-start' } else { 'vm-shutdown' }
    $parameters = @{ Vmid = $snapshot.VmId }
    $revalidate = {
        $fresh = Resolve-PmxManagedVm -Selector "$($snapshot.VmId)" -Session $session
        if (-not $fresh.Success -or -not (Test-PmxVmSnapshotIdentity $snapshot $fresh.Vm) -or $fresh.Vm.Status -ne $snapshot.Status) {
            return [pscustomobject]@{ Success = $false; Error = 'VM identity or power state changed after confirmation' }
        }
        return [pscustomobject]@{ Success = $true; Error = ''; Parameters = $parameters }
    }.GetNewClosure()
    $verify = {
        # Cluster inventory can lag behind the node's current VM power state.
        $lastStatus = ''
        for ($attempt = 0; $attempt -lt 3; $attempt++) {
            if ($attempt -gt 0) { Start-Sleep -Seconds 1 }
            $status = Get-PmxOwnerPower $session $snapshot
            if ($status -eq 'unknown') { continue }
            if ($status -eq $wanted) {
                return [pscustomobject]@{ Success = $true; Error = ''; Message = "VM $($snapshot.VmId) is $wanted." }
            }
            if ($status) { $lastStatus = $status }
        }
        $detail = if ($lastStatus) { "last reported state was '$lastStatus'" } else { 'current state could not be read' }
        return [pscustomobject]@{ Success = $false; Error = "Could not confirm '$wanted' ($detail). Check with pmx vm status $($snapshot.VmId)." }
    }.GetNewClosure()
    $fields = [ordered]@{ VM = "$($snapshot.VmId) $($snapshot.Name)"; Current = $snapshot.Status; Requested = $wanted }
    $warnings = if ($Action -eq 'shutdown') { @('This requests a graceful guest shutdown; it does not force-stop the VM.') } else { @() }
    $null = Invoke-PmxAmberMutation -Session $session -Operation $operation -Parameters $parameters `
        -Title "$(if ($Action -eq 'start') { 'START VM' } else { 'SHUT DOWN VM' })" -Fields $fields `
        -Warnings $warnings -Options $parsed.Options -Revalidate $revalidate -Verify $verify -VmId "$($snapshot.VmId)"
}

function Invoke-PmxVmStart { param([object[]]$Arguments = @()); Invoke-PmxVmLifecycleChange -Arguments $Arguments -Action start }
function Invoke-PmxVmShutdown { param([object[]]$Arguments = @()); Invoke-PmxVmLifecycleChange -Arguments $Arguments -Action shutdown }
