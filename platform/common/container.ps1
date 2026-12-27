# Shared container inventory. Engine invocation, elevation and terminal hand-off stay in the adapters.

function Get-ContainerEngineNames { return @('docker', 'podman') }

# Podman prints an ANSI-wrapped provider banner before compose output when it delegates —
# observed on this host: ESC[4m>>>> Executing external compose provider
# "…docker-compose.exe" … <<<< then ESC[0m[]. Left in place the JSON is unparseable and the
# failure is SILENT, because the leading byte simply stops being '['.
function Clear-PFComposeNoise {
    param([string[]]$Lines)
    $clean = @()
    foreach ($line in $Lines) {
        $text = ("$line" -replace "`e\[[0-9;]*[A-Za-z]", '').Trim()
        if (-not $text) { continue }
        if ($text -match '^>+\s*Executing external compose provider') { continue }
        if ($text -match 'Please see podman-compose\(1\)') { continue }
        $clean += $text
    }
    return $clean
}

# ==============================================================================
# CONTAINER STORES — the "two toy boxes" problem
# ==============================================================================
# A podman machine exposes TWO stores, not one: a rootless store owned by your user and a
# rootful store owned by root. They hold DIFFERENT containers. Exactly one connection is the
# default, and every plain `podman ps` looks only at that one. Podman Desktop has the same
# limitation — it can show one or the other, never both at once.
#
# Measured on the author's machine, which has two machines and therefore FOUR stores:
#
#   podman-machine-default        rootless   belief-index-dev/prod  (5 containers)
#   podman-machine-default-root   rootful    the Hutano docker-* stack   <- was the default
#   zavoya-build / -root          second machine on another drive, not running
#
# So `pman` could truthfully report "no containers on this host" while five of them sat one
# connection away. That is the same confident-wrong-answer defect as PF-BUG-004, arriving
# through a different door.
#
# THE FIX IS NOT TO MAKE THE USER SWITCH.
#
# `podman machine set --rootful=true|false` changes the default, and that is a real thing a
# user may want — but it is the wrong answer to "where are my containers?". Every store can be
# read WITHOUT changing anything, by naming the connection explicitly:
#
#   podman --connection <name> ps
#
# That is read-only and leaves the default untouched, so PowerFlow can simply look in all of
# them and say where things are. Nobody has to remember a flag or move a camera.
#
# Docker has the same concept under a different name — contexts — so this is one contract.
# ==============================================================================

<#
.SYNOPSIS
    Every store this engine can see, and which one is currently the default.
.DESCRIPTION
    Rootful-ness is read from the connection URI (ssh://root@ versus ssh://user@) rather than
    the name suffix, because the name is only a convention and can be anything.

    A store that cannot be reached is reported as unreachable, NOT as empty. An unreachable
    machine and a machine with no containers are different facts, and collapsing them is how a
    tool ends up confidently telling you that you have nothing.
#>
function Get-ContainerEngineConnections {
    param([Parameter(Mandatory)]$Engine)

    if ($Engine.Name -eq 'podman') {
        $raw = @(Invoke-PFContainerEngine -Engine $Engine `
            -EngineArgs @('system', 'connection', 'ls', '--format', 'json'))
        $text = ($raw -join '').Trim()
        if (-not $text -or $text[0] -ne '[') { return @() }
        try { $rows = $text | ConvertFrom-Json } catch { return @() }

        return @($rows | ForEach-Object {
            $uri = "$($_.URI)"
            [pscustomobject]@{
                Name      = "$($_.Name)"
                Uri       = $uri
                IsDefault = [bool]$_.Default
                IsRootful = ($uri -match '://root@')
                Engine    = 'podman'
            }
        })
    }

    # Docker calls them contexts. `--format json` emits one object per line, not an array.
    $raw = @(Invoke-PFContainerEngine -Engine $Engine -EngineArgs @('context', 'ls', '--format', 'json'))
    $out = @()
    foreach ($line in $raw) {
        $text = "$line".Trim()
        if (-not $text -or $text[0] -ne '{') { continue }
        try { $row = $text | ConvertFrom-Json } catch { continue }
        $out += [pscustomobject]@{
            Name      = "$($row.Name)"
            Uri       = "$($row.DockerEndpoint)"
            IsDefault = [bool]$row.Current
            IsRootful = $false          # docker has no rootless/rootful split of this kind
            Engine    = 'docker'
        }
    }
    return @($out)
}

<#
.SYNOPSIS
    Count the containers in a store WITHOUT making it the default.
.DESCRIPTION
    Naming the connection is read-only, which is the whole point: the question "where are my
    containers?" must never require changing which store you are pointed at.

    Returns -1 for an unreachable store so the caller can distinguish "nothing here" from
    "could not look", and say so.
#>
function Get-ContainerStoreCount {
    param([Parameter(Mandatory)]$Engine, [Parameter(Mandatory)][string]$Connection)

    $selector = if ($Engine.Name -eq 'podman') { @('--connection', $Connection) } else { @('--context', $Connection) }
    $raw = @(Invoke-PFContainerEngine -Engine $Engine -EngineArgs ($selector + @('ps', '--all', '--format', '{{.Names}}')))
    if ($LASTEXITCODE -ne 0) { return -1 }

    $names = @($raw | ForEach-Object { "$_".Trim() } | Where-Object { $_ -and $_ -notmatch 'Cannot connect|connection refused|no such host' })
    return $names.Count
}

# ==============================================================================
# STORE INVENTORY — everything a store owns, not just its containers
# ==============================================================================
# Containers are the least of it. Each store keeps its OWN images, volumes, networks and
# (podman only) pods, and none of them are shared with the other store. So "where did my
# volume go?" has the same answer as "where did my container go?", and needs the same view.
#
# There is no built-in combined rootful+rootless inventory in either CLI. It is assembled
# here by asking each connection in turn — read-only, because naming a connection never
# changes which one is default.
#
# PODS ARE PODMAN-ONLY. Docker has no equivalent, so the count is $null rather than 0 and the
# column is omitted for docker. Reporting 0 would imply docker has pods and you have none.
# ==============================================================================

# Resource -> the argument list that lists it, and whether both engines have it.
# --format is used so a count is a line count rather than a parse of a decorated table.
$script:PF_ContainerResources = [ordered]@{
    containers = @{ Args = @('ps', '--all', '--format', '{{.Names}}');  Engines = @('docker', 'podman') }
    images     = @{ Args = @('images', '--format', '{{.Repository}}:{{.Tag}}'); Engines = @('docker', 'podman') }
    volumes    = @{ Args = @('volume', 'ls', '--format', '{{.Name}}'); Engines = @('docker', 'podman') }
    networks   = @{ Args = @('network', 'ls', '--format', '{{.Name}}'); Engines = @('docker', 'podman') }
    pods       = @{ Args = @('pod', 'ls', '--format', '{{.Name}}');    Engines = @('podman') }
}

function Get-ContainerResourceNames { return @($script:PF_ContainerResources.Keys) }

<#
.SYNOPSIS
    List one resource in one store, without changing which store is default.
.DESCRIPTION
    Returns $null for a resource the engine does not have (pods on docker) and $null for an
    unreachable store, so the caller can distinguish "not applicable", "cannot look" and
    "genuinely empty" — three different facts that all render as an empty list otherwise.
#>
function Get-ContainerStoreResource {
    param(
        [Parameter(Mandatory)]$Engine,
        [Parameter(Mandatory)][string]$Connection,
        [Parameter(Mandatory)][string]$Resource
    )

    $spec = $script:PF_ContainerResources[$Resource]
    if (-not $spec) { return $null }
    if ($Engine.Name -notin $spec.Engines) { return $null }

    $selector = if ($Engine.Name -eq 'podman') { @('--connection', $Connection) } else { @('--context', $Connection) }
    $raw = @(Invoke-PFContainerEngine -Engine $Engine -EngineArgs ($selector + $spec.Args))
    if ($LASTEXITCODE -ne 0) { return $null }

    return @($raw |
        ForEach-Object { "$_".Trim() } |
        Where-Object { $_ -and $_ -notmatch 'Cannot connect|connection refused|no such host|is not running' })
}

<#
.SYNOPSIS
    Counts for every resource in one store, in a single pass.
.DESCRIPTION
    Reachability is probed once with the cheapest query, and the rest are skipped when it
    fails — a stopped machine otherwise costs one timeout per resource type.
#>
function Get-ContainerStoreInventory {
    param([Parameter(Mandatory)]$Engine, [Parameter(Mandatory)][string]$Connection)

    $inventory = [ordered]@{}
    $containers = Get-ContainerStoreResource -Engine $Engine -Connection $Connection -Resource 'containers'
    if ($null -eq $containers) {
        # Unreachable. Do not pay a timeout for each remaining resource to learn the same thing.
        foreach ($name in (Get-ContainerResourceNames)) { $inventory[$name] = $null }
        return [pscustomobject]@{ Connection = $Connection; Reachable = $false; Counts = $inventory }
    }

    $inventory['containers'] = $containers.Count
    foreach ($name in (Get-ContainerResourceNames)) {
        if ($name -eq 'containers') { continue }
        $rows = Get-ContainerStoreResource -Engine $Engine -Connection $Connection -Resource $name
        $inventory[$name] = if ($null -eq $rows) { $null } else { $rows.Count }
    }
    return [pscustomobject]@{ Connection = $Connection; Reachable = $true; Counts = $inventory }
}

# ==============================================================================
# MACHINES — the layer above stores
# ==============================================================================
# Three concepts, and conflating any two of them produces a misleading inventory:
#
#   MACHINE      a small Linux VM. Linux containers need Linux underneath them, so on
#                Windows and macOS podman runs one. It can be running or stopped.
#   STORE        what podman owns INSIDE a machine. Each machine has TWO — a rootless store
#                and a rootful store — holding different containers, images, volumes and pods.
#   CONNECTION   the address the CLI uses to reach one store of one machine. Not the machine,
#                not the store: the route to them.
#
# So two machines means FOUR stores, reached through four connections:
#
#   machine A ── rootless store ← connection A
#             └─ rootful  store ← connection A-root
#   machine B ── rootless store ← connection B
#             └─ rootful  store ← connection B-root
#
# WHY THIS LAYER MATTERS FOR THE INVENTORY
#
# Without it, a stopped machine's stores are reported as "unreachable" with no reason, which
# is honest but unhelpful — the user is told a fact and left to guess the cause. With it, the
# same store reads "machine stopped", and the fix is one named command away. That is the
# difference between not lying and actually helping.
#
# CONNECTIONS ARE MATCHED TO MACHINES BY PORT, NOT BY NAME.
#
# The obvious mapping is to strip a "-root" suffix off the connection name, and it would work
# today. But a connection name is a convention the user can change, while the SSH port in the
# connection URI and the Port in the machine record are the same fact reported twice. Matching
# on the fact rather than the convention is the same reasoning that makes rootful-ness come
# from the URI rather than the name suffix.
# ==============================================================================

<#
.SYNOPSIS
    Every podman machine, with whether it is actually running.
.DESCRIPTION
    Returns an empty list for docker: Docker Desktop is a single implicit VM with no
    user-visible machine layer, so there is nothing to group by and nothing to start.
#>
function Get-ContainerMachines {
    param([Parameter(Mandatory)]$Engine)

    if ($Engine.Name -ne 'podman') { return @() }

    $raw = @(Invoke-PFContainerEngine -Engine $Engine -EngineArgs @('machine', 'ls', '--format', 'json'))
    $text = ($raw -join '').Trim()
    if (-not $text -or $text[0] -ne '[') { return @() }
    try { $rows = $text | ConvertFrom-Json } catch { return @() }

    return @($rows | ForEach-Object {
        [pscustomobject]@{
            Name        = "$($_.Name)"
            Running     = [bool]$_.Running
            Starting    = [bool]$_.Starting
            VMType      = "$($_.VMType)"
            Cpus        = $_.CPUs
            MemoryBytes = [int64]("0" + "$($_.Memory)")
            DiskBytes   = [int64]("0" + "$($_.DiskSize)")
            Port        = $_.Port
        }
    })
}

<#
.SYNOPSIS
    Which machine a connection reaches, matched on the SSH port.
.DESCRIPTION
    The port appears in the connection URI (ssh://user@127.0.0.1:62206/...) and again as the
    machine's Port, so it is the same fact reported twice — unlike the name, which is a
    convention. Falls back to a name-prefix match only if no port is available.
#>
function Resolve-ContainerConnectionMachine {
    param([Parameter(Mandatory)]$Connection, [object[]]$Machines)

    if (-not $Machines -or -not $Machines.Count) { return $null }

    if ("$($Connection.Uri)" -match ':(\d+)/') {
        $port = [int]$Matches[1]
        $hit = @($Machines | Where-Object { [int]("0" + "$($_.Port)") -eq $port })
        if ($hit.Count) { return $hit[0] }
    }

    # Name fallback: strip the rootful suffix. Only reached when the URI carries no port.
    $stem = "$($Connection.Name)" -replace '-root$', ''
    $hit = @($Machines | Where-Object { $_.Name -ieq $stem })
    if ($hit.Count) { return $hit[0] }
    return $null
}

<#
.SYNOPSIS
    Log lines, CAPTURED, with timestamps.
.DESCRIPTION
    Separate from Get-ContainerLogCommand on purpose. That one builds a command for
    Invoke-ContainerInteractive, which deliberately does not capture output because
    `--follow` and `exec -it` must inherit the real terminal. A cleaned, grouped view needs
    the opposite: the lines in hand, before anything is printed.

    Timestamps are always requested. They are the axis the grouping and the lifecycle
    correlation both rely on, and a log read without them cannot answer "when did it stop".
#>
function Get-ContainerLogText {
    param(
        [Parameter(Mandatory)]$Engine,
        [Parameter(Mandatory)]$Container,
        [int]$Tail = 30,
        [switch]$All
    )

    $engineArgs = @('logs', '--timestamps')
    # `--tail all` is how both engines spell "everything"; omitting --tail is NOT the same,
    # because compose defaults differently from a plain container.
    if ($All) { $engineArgs += @('--tail', 'all') } else { $engineArgs += @('--tail', "$Tail") }
    $engineArgs += $Container.Name

    $raw = @(Invoke-PFContainerEngine -Engine $Engine -EngineArgs $engineArgs)
    $ok = ($LASTEXITCODE -eq 0)
    $lines = @($raw | ForEach-Object { "$_" -replace '[\r\n]+$', '' })

    return [pscustomobject]@{
        Success = $ok
        Lines   = @($lines)
        Native  = "$($Engine.Binary) " + ($engineArgs -join ' ')
        Error   = $(if ($ok) { '' } else { ($lines -join "`n") })
    }
}

<#
.SYNOPSIS
    The lifecycle fields from `inspect`, without anyone writing a Go template.
.DESCRIPTION
    The whole point of the readable view: `.State.ExitCode`, `.State.FinishedAt` and
    `.Config.StopSignal` are useful and nobody remembers the paths. Read from the JSON
    rather than `--format`, so one query answers every field instead of one per field.

    Supported is false rather than throwing when inspect fails — a container that has been
    removed between listing and inspecting is a normal race, not an error worth an
    exception.
#>
function Get-ContainerInspectState {
    param([Parameter(Mandatory)]$Engine, [Parameter(Mandatory)]$Container)

    $engineArgs = @('inspect', $Container.Name)
    $raw = @(Invoke-PFContainerEngine -Engine $Engine -EngineArgs $engineArgs)
    $native = "$($Engine.Binary) inspect $($Container.Name)"
    if ($LASTEXITCODE -ne 0) {
        return [pscustomobject]@{ Supported = $false; Native = $native
            Error = "inspect failed: $((@($raw) -join ' ').Trim())" }
    }

    $text = (@($raw) -join "`n").Trim()
    try { $data = @($text | ConvertFrom-Json) } catch {
        return [pscustomobject]@{ Supported = $false; Native = $native
            Error = 'inspect returned output that is not JSON' }
    }
    if (-not @($data).Count) {
        return [pscustomobject]@{ Supported = $false; Native = $native; Error = 'inspect returned no records' }
    }
    $record = @($data)[0]
    $state  = $record.State
    $config = $record.Config

    # Podman and Docker disagree on capitalisation in a few places, so each field is read
    # through a fallback rather than one spelling being assumed.
    function Get-Field { param($Object, [string[]]$Names)
        foreach ($n in $Names) {
            if ($null -ne $Object -and $Object.PSObject.Properties.Name -contains $n) { return $Object.$n }
        }
        return $null
    }

    $exitCode = Get-Field $state @('ExitCode', 'exitCode')
    $ports = @()
    $display = @()
    $portMap = Get-Field $record.NetworkSettings @('Ports', 'ports')
    if ($portMap) {
        foreach ($p in $portMap.PSObject.Properties) {
            $before = $ports.Count
            foreach ($binding in @($p.Value)) {
                if (-not $binding) { continue }
                $hostPort = Get-Field $binding @('HostPort', 'hostPort')
                if ($hostPort) { $ports += "$hostPort -> $($p.Name)" }
            }
            if ($before -eq $ports.Count) { $display += "$($p.Name) (unbound)" }
            else { $display += $ports[$before..($ports.Count-1)] }
        }
    }

    return [pscustomobject]@{
        Supported  = $true
        Native     = $native
        Error      = ''
        Image      = "$(Get-Field $config @('Image', 'image'))"
        Status     = "$(Get-Field $state @('Status', 'status'))"
        Running    = [bool](Get-Field $state @('Running', 'running'))
        Paused     = [bool](Get-Field $state @('Paused', 'paused'))
        Restarting = [bool](Get-Field $state @('Restarting', 'restarting'))
        OOMKilled  = [bool](Get-Field $state @('OOMKilled', 'oomKilled'))
        Dead       = [bool](Get-Field $state @('Dead', 'dead'))
        ExitCode   = $(if ($null -ne $exitCode) { [int]$exitCode } else { $null })
        StateError = "$(Get-Field $state @('Error', 'error'))"
        StartedAt  = "$(Get-Field $state @('StartedAt', 'startedAt'))"
        FinishedAt = "$(Get-Field $state @('FinishedAt', 'finishedAt'))"
        StopSignal = "$(Get-Field $config @('StopSignal', 'stopSignal'))"
        Ports      = @($ports)
        # Human-only evidence. The public JSON contract lists bindings only.
        PortDisplay = if ($display) { $display -join ', ' }
                      elseif ($null -ne $portMap) { 'None reported' }
                      else { 'Unknown (port map unavailable)' }
    }
}
