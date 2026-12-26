# ==============================================================================
# PowerFlow — Container Engine Adapter (Windows)
# ==============================================================================
# Domain   : Platform / Windows
# File     : platform/windows/adapters/container.ps1
# Purpose  : Every docker/podman invocation for `dkr` and `pman`. Components render only.
# Contract : Get-ContainerEngineNames, Get-ContainerEngineInfo, Get-ContainerList,
#            Invoke-ContainerLifecycle, Get-ContainerLogCommand, Get-ContainerShellCommand,
#            Invoke-ContainerInteractive, Get-ContainerComposeProjects,
#            Invoke-ContainerCompose, Get-ContainerEngineIdentity,
#            Get-ContainerEngineConnections, Get-ContainerStoreCount,
#            Get-ContainerResourceNames, Get-ContainerStoreResource,
#            Get-ContainerStoreInventory, Get-ContainerMachines,
#            Resolve-ContainerConnectionMachine
# Depends  : none
# ==============================================================================
#
# HOW THIS DIFFERS FROM THE LINUX ADAPTER
#
# The CLI surface is identical, so parsing and command construction match line for line.
# Elevation does not exist here at all:
#
#   Docker Desktop talks over the npipe://./pipe/docker_engine named pipe, whose ACL is
#   granted to the docker-users group at install time. There is no per-invocation
#   elevation — either your account is in that group or it is not.
#
#   Podman on Windows runs inside a WSL machine. There is no host-side socket to have
#   permissions on, and no sudo. "Installed but unreachable" almost always means the
#   machine is stopped, which is a `podman machine start` away rather than a fault.
#
# So NeedsSudo is always $false here, for both engines.
#
# The `{{json .}}` divergence and the tab-template reasoning are documented in the Linux
# adapter and apply identically — podman's JSON uses `Id` not `ID`, and returns Names,
# Labels and Ports as array/object/array where docker returns strings. Measured against
# podman 6.0.2 on this host, not assumed.
# ==============================================================================

# Field order is load-bearing: it must match the split in Get-ContainerList, and Labels
# must stay last so a tab inside a label value cannot shift the other columns.
# \t, NOT `t. PowerShell does not expand escapes inside single quotes, so a backtick-t
# reaches the engine as a literal backtick followed by 't' — measured against BOTH engines:
# zero real tabs emitted, and the parser below would then skip every container. A
# backslash-t passes through untouched and is expanded by the engine's own Go template
# layer, which is the form docker's own documentation uses. Verified byte-identical on
# docker and podman 6.0.2.
$script:PF_ContainerTemplate =
    '{{.Names}}\t{{.ID}}\t{{.Image}}\t{{.Status}}\t{{.State}}\t{{.Ports}}\t{{.Labels}}'

. (Join-Path $PSScriptRoot '../../common/container.ps1')

<#
.SYNOPSIS
    Resolve an engine name to a usable descriptor, or explain why it is not usable.
.DESCRIPTION
    Same four states as Linux so the component never branches on OS:
      missing      the CLI is not installed
      unreachable  CLI present, engine not up (Desktop not started / machine stopped)
      needs-sudo   reported for a pipe-ACL refusal; never involves elevation on Windows
      ready        usable as-is
#>
function Get-ContainerEngineInfo {
    param([Parameter(Mandatory)][ValidateSet('docker', 'podman')][string]$Engine)

    $descriptor = [pscustomobject]@{
        Name = $Engine; Binary = $Engine; State = 'missing'; Version = ''
        NeedsSudo = $false; Compose = ''; ComposeNoisy = $false; Error = ''
        ServedBy = ''; Mismatched = $false
    }

    if (-not (Get-Command $Engine -CommandType Application -ErrorAction SilentlyContinue)) {
        $descriptor.Error = "the $Engine CLI is not installed"
        return $descriptor
    }

    # $LASTEXITCODE is read IMMEDIATELY, before any pipeline, and BOTH halves of that matter:
    #
    #   1. Podman prints its CLIENT version to stdout even when the server is unreachable,
    #      then exits 125. Measured: `podman --url tcp://127.0.0.1:1 version
    #      --format '{{.Server.Version}}'` emits "6.0.2" and exits 125. Trusting stdout alone
    #      reports state=ready for a stopped machine, and every later call then fails for no
    #      visible reason.
    #   2. `| Select-Object -First 1` SHORT-CIRCUITS the pipeline and leaves $LASTEXITCODE at
    #      0. Measured on the same command: piped -> 0, unpiped -> 125. So piping here would
    #      throw away the only reliable failure signal.
    $version = ''
    try {
        $probeOut = & $Engine version --format '{{.Server.Version}}' 2>$null
        if ($LASTEXITCODE -eq 0) { $version = "$(@($probeOut)[0])".Trim() }
    } catch { }

    if (-not $version) {
        $probe = (& $Engine version --format '{{.Server.Version}}' 2>&1 | Out-String)

        # A pipe-ACL refusal is a group-membership problem, which is fixable but NOT by
        # elevating a single command — so it is reported without ever setting NeedsSudo.
        if ($Engine -eq 'docker' -and $probe -match 'Access is denied|denied the operation') {
            $descriptor.State = 'needs-sudo'
            $descriptor.Error = 'this account cannot open the Docker named pipe'
            return $descriptor
        }

        $descriptor.State = 'unreachable'
        $descriptor.Error = if ($Engine -eq 'podman') {
            'the podman machine is not running'
        } else {
            'Docker Desktop is not running'
        }
        return $descriptor
    }

    $descriptor.State   = 'ready'
    $descriptor.Version = "$version".Trim()

    # Which engine ACTUALLY answered. On a host where podman owns the docker pipe, asking
    # the docker CLI gets you podman — so this is recorded rather than assumed, and the
    # component surfaces it instead of silently mislabelling the engine.
    $descriptor.ServedBy   = Get-ContainerEngineIdentity -Binary $descriptor.Binary
    $descriptor.Mismatched = ([bool]$descriptor.ServedBy -and $descriptor.ServedBy -ne $Engine)

    try { if ((& $Engine compose version 2>$null)) { $descriptor.Compose = 'plugin' } } catch { }
    if (-not $descriptor.Compose) {
        foreach ($standalone in @("$Engine-compose", 'docker-compose')) {
            if (Get-Command $standalone -CommandType Application -ErrorAction SilentlyContinue) {
                $descriptor.Compose = 'standalone'; break
            }
        }
    }
    # Podman delegates compose to an external provider and announces it on every call.
    if ($Engine -eq 'podman') { $descriptor.ComposeNoisy = $true }

    return $descriptor
}

<#
.SYNOPSIS
    Which engine actually answered, regardless of which CLI was used to ask.
.DESCRIPTION
    THIS IS NOT PARANOIA — it was measured on the author's own machine. Podman on Windows
    can register its API on the standard docker pipe (npipe:////./pipe/docker_engine), so
    the `docker` CLI's default context resolves to PODMAN. `docker version` then reports
    Server 6.0.2 on platform "linux/amd64/fedora-44" — a version Docker has never shipped
    and an OS it does not run on.

    Without this check, `dkr` would print "docker 6.0.2" and act on podman's containers
    while claiming to be docker. That is precisely the confusion two commands exist to
    prevent.

    The signal is the engine's own first component name, which the docker CLI faithfully
    reports from whatever is on the other end:

        docker version --format '{{(index .Server.Components 0).Name}}'
          real Docker  -> "Engine"
          podman       -> "Podman Engine"

    The podman CLI does not expose .Server.Components at all (it errors), so the query is
    only meaningful for the docker CLI — which is exactly where the ambiguity lives.
#>
function Get-ContainerEngineIdentity {
    param([Parameter(Mandatory)][string]$Binary)

    if ($Binary -ne 'docker') { return $Binary }
    try {
        $raw = & docker version --format '{{(index .Server.Components 0).Name}}' 2>$null
        if ($LASTEXITCODE -ne 0) { return '' }
        $component = "$(@($raw)[0])"
    } catch { return '' }

    $text = "$component".Trim()
    if (-not $text) { return '' }
    if ($text -match 'podman') { return 'podman' }
    return 'docker'
}
# NeedsSudo is honoured in the signature but never true on Windows, so the component's
# code path is identical across platforms.
function Invoke-PFContainerEngine {
    param(
        [Parameter(Mandatory)]$Engine,
        [Parameter(Mandatory)][string[]]$EngineArgs
    )
    return (& $Engine.Binary @EngineArgs 2>&1)
}

<#
.SYNOPSIS
    Every container, with its compose project and service when it has one.
#>
function Get-ContainerList {
    param([Parameter(Mandatory)]$Engine, [switch]$All)

    $engineArgs = @('ps', '--no-trunc', '--format', $script:PF_ContainerTemplate)
    if ($All) { $engineArgs += '--all' }
    $raw = @(Invoke-PFContainerEngine -Engine $Engine -EngineArgs $engineArgs)

    $out = @()
    foreach ($line in $raw) {
        # Strip ONLY the line ending, never trailing whitespace. A container with no labels
        # produces a line whose LAST field is empty, so it ends in a tab — and TrimEnd()
        # would eat that tab, leaving six fields instead of seven and silently DROPPING the
        # container. Every plain `run` container without compose labels would vanish from
        # the table, which is invisible until someone has one.
        $text = "$line" -replace '[\r\n]+$', ''
        if (-not $text -or $text -notmatch "`t") { continue }

        $parts = $text -split "`t", 7
        if ($parts.Count -lt 7) { continue }

        $labels = @{}
        foreach ($pair in ($parts[6] -split ',')) {
            $eq = $pair.IndexOf('=')
            if ($eq -gt 0) { $labels[$pair.Substring(0, $eq).Trim()] = $pair.Substring($eq + 1) }
        }

        $out += [pscustomobject]@{
            Name       = $parts[0]
            Id         = $parts[1].Substring(0, [Math]::Min(12, $parts[1].Length))
            Image      = $parts[2]
            Status     = $parts[3]
            State      = $parts[4]
            Ports      = $parts[5]
            Project    = "$($labels['com.docker.compose.project'])"
            Service    = "$($labels['com.docker.compose.service'])"
            WorkingDir = "$($labels['com.docker.compose.project.working_dir'])"
            ConfigFile = "$($labels['com.docker.compose.project.config_files'])"
            Engine     = $Engine.Name
        }
    }
    return @($out)
}

<#
.SYNOPSIS
    start / stop / restart, compose-correct when the container belongs to a project.
#>
function Invoke-ContainerLifecycle {
    param(
        [Parameter(Mandatory)]$Engine,
        [Parameter(Mandatory)][ValidateSet('start', 'stop', 'restart')][string]$Action,
        [Parameter(Mandatory)][object[]]$Containers,
        [switch]$WhatIf
    )

    $results = @()
    $grouped = @($Containers | Group-Object -Property { "$($_.Project)|$($_.ConfigFile)" })
    foreach ($group in $grouped) {
        $first = $group.Group[0]
        $names = @($group.Group | ForEach-Object { $_.Name })
        if ($first.Project -and $first.ConfigFile) {
            $services = @($group.Group | ForEach-Object { $_.Service } | Where-Object { $_ })
            $engineArgs = @('compose', '-f', $first.ConfigFile, '-p', $first.Project, $Action) + $services
        }
        else {
            $engineArgs = @($Action) + $names
        }
        $native = "$($Engine.Binary) " + ($engineArgs -join ' ')
        if ($WhatIf) {
            $results += [pscustomobject]@{ Success = $true; Names = $names; Native = $native; Output = @(); WhatIf = $true }
            continue
        }
        $output = @(Invoke-PFContainerEngine -Engine $Engine -EngineArgs $engineArgs)
        if ($Engine.ComposeNoisy) { $output = @(Clear-PFComposeNoise -Lines $output) }
        $results += [pscustomobject]@{ Success = ($LASTEXITCODE -eq 0); Names = $names
            Native = $native; Output = @($output); WhatIf = $false }
    }
    return @($results)
}

function Get-ContainerLogCommand {
    param([Parameter(Mandatory)]$Engine, [Parameter(Mandatory)]$Container,
          [int]$Tail = 200, [switch]$Follow)

    if ($Container.Project -and $Container.ConfigFile) {
        $engineArgs = @('compose', '-f', $Container.ConfigFile, '-p', $Container.Project, 'logs', '--tail', "$Tail")
        if ($Follow) { $engineArgs += '--follow' }
        if ($Container.Service) { $engineArgs += $Container.Service }
    }
    else {
        $engineArgs = @('logs', '--tail', "$Tail")
        if ($Follow) { $engineArgs += '--follow' }
        $engineArgs += $Container.Name
    }
    return [pscustomobject]@{ File = $Engine.Binary; Arguments = $engineArgs
        Native = "$($Engine.Binary) " + ($engineArgs -join ' ') }
}

# Most self-hosted images are Alpine-based and ship no bash, so it is probed rather than
# assumed.
function Get-ContainerShellCommand {
    param([Parameter(Mandatory)]$Engine, [Parameter(Mandatory)]$Container)

    $shell = 'sh'
    try {
        $found = @(Invoke-PFContainerEngine -Engine $Engine `
            -EngineArgs @('exec', $Container.Name, 'sh', '-c', 'command -v bash'))
        if ($LASTEXITCODE -eq 0 -and ($found -join '') -match '/bash') { $shell = 'bash' }
    } catch { }

    $engineArgs = @('exec', '-it', $Container.Name, $shell)
    return [pscustomobject]@{ File = $Engine.Binary; Arguments = $engineArgs
        Shell = $shell; Native = "$($Engine.Binary) " + ($engineArgs -join ' ') }
}

# Kept in the adapter so no component ever invokes a native binary. Output is deliberately
# not captured — following logs and `exec -it` must inherit the real terminal.
function Invoke-ContainerInteractive {
    param([Parameter(Mandatory)]$Command)
    & $Command.File @($Command.Arguments)
}

<#
.SYNOPSIS
    Every compose project on the host, including ones with nothing running.
#>
function Get-ContainerComposeProjects {
    param([Parameter(Mandatory)]$Engine)

    $raw = @(Invoke-PFContainerEngine -Engine $Engine `
        -EngineArgs @('compose', 'ls', '--all', '--format', 'json'))
    if ($Engine.ComposeNoisy) { $raw = @(Clear-PFComposeNoise -Lines $raw) }

    $text = ($raw -join '').Trim()
    if (-not $text -or $text[0] -ne '[') { return @() }
    try { $rows = $text | ConvertFrom-Json } catch { return @() }

    $out = @()
    foreach ($row in @($rows)) {
        $config = "$($row.ConfigFiles)".Split(',')[0].Trim()
        $out += [pscustomobject]@{ Name = "$($row.Name)"; Status = "$($row.Status)"; ConfigFile = $config }
    }
    return @($out)
}

<#
.SYNOPSIS
    Bring a compose project up or down. `down` is never given -v.
#>
function Invoke-ContainerCompose {
    param(
        [Parameter(Mandatory)]$Engine,
        [Parameter(Mandatory)][ValidateSet('up', 'down')][string]$Action,
        [Parameter(Mandatory)][string]$Project,
        [Parameter(Mandatory)][string]$ConfigFile,
        [string[]]$Services = @(),
        [switch]$WhatIf
    )

    $engineArgs = @('compose', '-f', $ConfigFile, '-p', $Project, $Action)
    if ($Action -eq 'up') { $engineArgs += '-d' }
    if ($Services.Count) { $engineArgs += $Services }

    $native = "$($Engine.Binary) " + ($engineArgs -join ' ')
    if ($WhatIf) {
        return [pscustomobject]@{ Success = $true; Native = $native; Output = @(); WhatIf = $true }
    }
    $output = @(Invoke-PFContainerEngine -Engine $Engine -EngineArgs $engineArgs)
    if ($Engine.ComposeNoisy) { $output = @(Clear-PFComposeNoise -Lines $output) }
    return [pscustomobject]@{ Success = ($LASTEXITCODE -eq 0); Native = $native
        Output = @($output); WhatIf = $false }
}
