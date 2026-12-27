# ==============================================================================
# PowerFlow — Bootloader
# ==============================================================================
# Version  : 3.0.0
# Repo     : https://github.com/Syntax-Read3r/powerflow
# Purpose  : Platform-aware bootloader. Detects the OS, loads that platform's
#            adapters, then the shared components, then the platform bindings.
# ==============================================================================
#
# This same file is $PROFILE on BOTH platforms — pwsh looks for
# Microsoft.PowerShell_profile.ps1 on Windows and Linux alike.
#
# Load order matters:
#   1. settings            — script-scoped variables everything else reads
#   2. platform adapters   — MUST precede components; components call them
#   3. platform paths      — PATH, prompt, shell integrations
#   4. components          — shared domain logic (no OS APIs)
#   5. windows-only        — features with no Linux equivalent (WSL, GNU coreutil clones)
#   6. platform bindings   — OPTIONAL (Windows only); adds names, never removes them
#   7. help                — references everything above
# ==============================================================================

$script:PowerFlowRoot = Split-Path -Parent $MyInvocation.MyCommand.Path

# ------------------------------------------------------------------------------
# Platform detection
# ------------------------------------------------------------------------------
# CAREFUL: $IsWindows does NOT exist in Windows PowerShell 5.1 — it is $null there,
# which is falsy. A naive `if ($IsWindows)` would classify a 5.1 box as "not
# Windows", the platform layer would never load, and the profile would break for
# every 5.1 user. 5.1 is always Desktop edition and always Windows, so check that
# first. PowerFlow supports 5.1+ (see install.ps1's `#Requires -Version 5.1`).
# ------------------------------------------------------------------------------
$script:PowerFlowOS =
    if ($PSVersionTable.PSEdition -eq 'Desktop') { 'windows' }   # Windows PowerShell 5.1
    elseif ($IsWindows)                          { 'windows' }   # pwsh 6+ on Windows
    elseif ($IsLinux)                            { 'linux' }
    elseif ($IsMacOS)                            { 'macos' }
    else                                         { 'unknown' }

if ($script:PowerFlowOS -eq 'macos') {
    Write-Warning "PowerFlow: macOS is not supported yet. Falling back to the Linux platform layer."
    $script:PowerFlowOS = 'linux'
}
elseif ($script:PowerFlowOS -eq 'unknown') {
    Write-Warning "PowerFlow: could not detect the platform. Aborting profile load."
    return
}

# ------------------------------------------------------------------------------
# Source helpers
# ------------------------------------------------------------------------------
# IMPORTANT: the dot-source (. $_p) happens in the bootloader body, NOT inside a
# function. Dot-sourcing inside a function puts the definitions in that function's
# local scope, which is destroyed on return — every component would vanish.
$script:PFProfileReady = $true
$_pf_load = {
    $_pf_previousPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Stop'
        . $_p
        if (!$?) { $script:PFProfileReady = $false }
    } catch {
        $script:PFProfileReady = $false
        Write-Warning "PowerFlow could not load $_p. $($_.Exception.Message)"
    } finally {
        $ErrorActionPreference = $_pf_previousPreference
    }
}
function _pf_path {
    param([string]$relativePath)
    $fullPath = Join-Path $script:PowerFlowRoot $relativePath
    if (Test-Path $fullPath) { return $fullPath }
    $script:PFProfileReady = $false
    Write-Warning "PowerFlow: component not found: $fullPath"
    return $null
}

# Enumerate every .ps1 under a directory, in stable order.
function _pf_files {
    param([string]$relativeDir)
    $dir = Join-Path $script:PowerFlowRoot $relativeDir
    if (-not (Test-Path $dir)) {
        $script:PFProfileReady = $false
        Write-Warning "PowerFlow: directory not found: $dir"
        return @()
    }
    return @(Get-ChildItem -Path $dir -Filter *.ps1 -File | Sort-Object Name | Select-Object -ExpandProperty FullName)
}

# ------------------------------------------------------------------------------
# 1. Settings
# Retire definitions left in memory by an earlier profile. Never remove a
# function supplied by the user, or remove anything on disk during reload.
$_pf_retired=Join-Path $script:PowerFlowRoot 'components/projects/create-next.ps1'
foreach ($_pf_old in 'create-next','create-n','Get-PFProjectTemplates','Write-PFProjectTemplates') {
    $_pf_definition=Get-Item -LiteralPath "Function:$_pf_old" -ErrorAction SilentlyContinue
    if ($_pf_definition -and $_pf_definition.ScriptBlock.File -eq $_pf_retired) {
        # Verify the in-memory source even if an update has already retired
        # its file. This is the LF-normalized v5.9.91 distribution.
        $_pf_ast=$_pf_definition.ScriptBlock.Ast
        while ($_pf_ast.Parent) { $_pf_ast=$_pf_ast.Parent }
        $_pf_text=$_pf_ast.Extent.Text.Trim().Replace("`r",'')
        $_pf_bytes=[IO.MemoryStream]::new([Text.Encoding]::UTF8.GetBytes($_pf_text))
        try { $_pf_digest=(Get-FileHash -Algorithm SHA256 -InputStream $_pf_bytes).Hash }
        finally { $_pf_bytes.Dispose() }
        if ($_pf_digest -ceq 'D9C69F844CECC77A808FD8193E2D9D17AF1F90BB1CEE9B96EE2E1BE2D34EEBE4') {
            Remove-Item -LiteralPath "Function:$_pf_old"
        } else {
            Write-Warning "Preserved an unverified $_pf_old definition. Open a clean shell to finish the upgrade."
        }
        Remove-Variable _pf_ast,_pf_text,_pf_bytes,_pf_digest
    }
}
Remove-Variable _pf_old,_pf_retired,_pf_definition
# ------------------------------------------------------------------------------
$_p = _pf_path "config\PowerFlow.settings.ps1"; if ($_p) { . $_pf_load }

# ------------------------------------------------------------------------------
# 2. Platform adapters — MUST load before components
# ------------------------------------------------------------------------------
foreach ($_p in (_pf_files "platform\$script:PowerFlowOS\adapters")) { . $_pf_load }

# ------------------------------------------------------------------------------
# 3. Platform paths — PATH, Starship, zoxide, auto-navigate
# ------------------------------------------------------------------------------
$_p = _pf_path "config\paths.$script:PowerFlowOS.ps1"; if ($_p) { . $_pf_load }

# ------------------------------------------------------------------------------
# 4. Components — shared domain logic (dependency order within each domain)
# ------------------------------------------------------------------------------
$_pf_components = @(
    # registry.ps1 MUST be first — every component registers its commands into it.
    "components\help\registry.ps1"
    "components\help\catalog.ps1"
    "components\help\names.ps1"

    "components\core\version.ps1"
    "components\core\dependencies.ps1"
    "components\core\recovery.ps1"

    "components\shared\strings.ps1"
    # educate.ps1 BEFORE flags.ps1, and the order is load-bearing: Invoke-PFParamCommand
    # strips --educate via Split-PFEducateFlag, so the definitions must already exist when
    # flags.ps1 is dot-sourced. (Function bodies resolve at CALL time, so this would also
    # work reversed — but the dependency is real and the order should show it.)
    # outcome.ps1 FIRST among the shared helpers: it decides what a marker means, and
    # commands across every domain report through it.
    "components\shared\outcome.ps1"
    "components\shared\terminal.ps1"
    "components\shared\educate.ps1"
    # flags.ps1 early — every command may route its flags through it.
    "components\shared\flags.ps1"
    "components\core\whats-new.ps1"
    "components\core\powerflow.ps1"
    # volumes.ps1 MUST precede BOTH navigation and system: `nav setup` and `storage root`
    # ask the same "could this volume hold what grows" question, and shared/ is the only
    # place whose load order makes that dependency run forwards for both.
    "components\shared\volumes.ps1"
    # timerange.ps1 is the shared human time-range grammar: PF-FEAT-004 wants it on
    # pman events and PF-FEAT-005 on pman logs, and the backlog asks for one parser.
    "components\shared\timerange.ps1"

    # Shell: bash builtins PowerShell lacks, plus the Linux teaching layer.
    # lessons.ps1 MUST precede teach.ps1 and brothers.ps1 — both read its data.
    "components\shell\bash-compat.ps1"
    "components\shell\history.ps1"
    "components\shell\keys.ps1"
    "components\shell\lessons.ps1"
    "components\shell\teach.ps1"
    "components\shell\brothers.ps1"

    # roots.ps1 MUST precede nav.ps1 — nav resolves its search roots through it.
    "components\navigation\roots.ps1"
    "components\navigation\bookmarks.ps1"
    "components\navigation\projects.ps1"
    "components\navigation\nav.ps1"
    "components\navigation\directory.ps1"

    "components\files\listing.ps1"
    "components\files\replacement.ps1"
    "components\files\operations.ps1"
    "components\files\rename.ps1"
    "components\files\clipboard.ps1"
    "components\files\command.ps1"

    "components\git\remote.ps1"        # Create-RemoteRepository — used by git-a
    "components\git\commit.ps1"
    "components\git\branches.ps1"
    "components\git\rollback.ps1"
    "components\git\interactive.ps1"
    "components\git\version-files.ps1" # Get-ProjectVersion — MUST precede release.ps1
    "components\git\release.ps1"
    "components\git\reset.ps1"
    "components\git\command.ps1"

    "components\github\repositories.ps1"
    "components\github\browser.ps1"
    "components\github\review.ps1"
    "components\github\command.ps1"

    "components\terminal\tabs.ps1"



    "components\system\config-files.ps1"
    "components\system\shutdown.ps1"
    "components\system\path.ps1"
    "components\system\apps.ps1"
    # storage.ps1 AFTER apps.ps1 — its verbs delegate to installed-apps / disk-big.
    "components\system\storage.ps1"
    "components\system\health.ps1"
    # Proxmox is an ordered component domain: shared helpers first, thin router last.
    # dkr / pman — one component, two engines; the adapter owns every docker/podman call.
    "components\containers\containers.ps1"

    "components\proxmox\shared.ps1"
    "components\proxmox\connection-state.ps1"
    "components\proxmox\config.ps1"
    "components\proxmox\resource-readings.ps1"
    "components\proxmox\host.ps1"
    "components\proxmox\physical-disks.ps1"
    "components\proxmox\evidence.ps1"
    "components\proxmox\disk-model.ps1"
    "components\proxmox\vm-read.ps1"
    "components\proxmox\vm-config.ps1"
    "components\proxmox\network-config-model.ps1"
    "components\proxmox\guest-network-model.ps1"
    "components\proxmox\network-view.ps1"
    "components\proxmox\network-read.ps1"
    "components\proxmox\clone-plan.ps1"
    "components\proxmox\vm-change.ps1"
    "components\proxmox\clone-deployment.ps1"
    "components\proxmox\first-boot.ps1"
    "components\proxmox\disk-grow.ps1"
    "components\proxmox\snapshots.ps1"
    "components\proxmox\guest-catalog.ps1"
    "components\proxmox\guest-operations.ps1"
    "components\proxmox\guest-connection.ps1"
    "components\proxmox\guest-change.ps1"
    "components\proxmox\guest-agent.ps1"
    "components\proxmox\guest.ps1"
    "components\proxmox\resource-pool-catalog.ps1"
    "components\proxmox\resource-pool-model.ps1"
    "components\proxmox\resource-pool-search.ps1"
    "components\proxmox\resource-pool-metrics.ps1"
    "components\proxmox\resource-pool-read.ps1"
    "components\proxmox\resource-pool-tree.ps1"
    "components\proxmox\console-inventory.ps1"
    "components\proxmox\console.ps1"
    "components\proxmox\id-catalog.ps1"
    "components\proxmox\id-model.ps1"
    "components\proxmox\id-change.ps1"
    "components\proxmox\id-live.ps1"
    "components\proxmox\id-read.ps1"
    "components\proxmox\resource-pool-change.ps1"
    "components\proxmox\zfs-model.ps1"
    "components\proxmox\zfs.ps1"
    "components\proxmox\help.ps1"
    "components\proxmox\command.ps1"
    "components\system\team-room.ps1"
    "components\system\fonts.ps1"
    "components\system\login.ps1"
    "components\system\sysconfig.ps1"
    "components\system\startup.ps1"
    "components\system\pc.ps1"

    # Saved SSH endpoints have a separate privacy/invocation boundary before the router.
    "components\network\server-privacy.ps1"
    "components\network\servers.ps1"

    "components\yubikey\catalog.ps1"
    "components\yubikey\setup.ps1"
    "components\yubikey\ssh.ps1"
    "components\yubikey\command.ps1"
)
foreach ($_c in $_pf_components) {
    $_p = _pf_path $_c; if ($_p) { . $_pf_load }
}

# ------------------------------------------------------------------------------
# 5. Windows-only features (WSL launchers — no Linux equivalent)
# ------------------------------------------------------------------------------
if ($script:PowerFlowOS -eq 'windows') {
    foreach ($_p in (_pf_files "windows-only")) { . $_pf_load }
}

# ------------------------------------------------------------------------------
# 6. Platform bindings — OPTIONAL, and must load after components
# ------------------------------------------------------------------------------
# Only Windows has one, and all it does is ADD names (`rm` -> `del`, plus the Unix
# helpers Windows lacks). Linux deliberately has no bindings file: components/ no longer
# claims any coreutil name, so there is nothing left to unbind. Tested with Test-Path
# rather than _pf_path because a missing file is the normal case here, not a fault —
# _pf_path would print a warning on every Linux shell start.
$_p = Join-Path $script:PowerFlowRoot "platform/$script:PowerFlowOS/bindings.ps1"
if (Test-Path $_p) { . $_pf_load }

# ------------------------------------------------------------------------------
# 7. Help (last — its text references everything above)
# ------------------------------------------------------------------------------
$_p = _pf_path "components\help\menu.ps1"; if ($_p) { . $_pf_load }

Remove-Variable _p, _c, _pf_components, _pf_load, _pf_previousPreference -ErrorAction SilentlyContinue

# ------------------------------------------------------------------------------
# Startup checks (non-blocking, after all components are loaded)
# ------------------------------------------------------------------------------
if (!$script:PFProfileReady -or !(Get-Command Test-PFUpdateInteractive -ErrorAction SilentlyContinue)) {
    Write-Warning 'PowerFlow loaded incompletely. Check the warnings above or run pwsh-recovery.'
    return
}
if (!(Test-PFUpdateInteractive)) { return }
if ($script:PowerFlowOS -eq 'windows') { Initialize-PFWslShortcut }
Show-PFShortNameWarning
if (Show-PFStartupNotice) { return }
if ($script:CHECK_PROFILE_UPDATES) { Check-PowerFlowUpdates }
if ($script:CHECK_DEPENDENCIES)    { Initialize-Dependencies }
if ($script:CHECK_UPDATES)         { Check-PowerShellUpdates }

# ------------------------------------------------------------------------------
# Done
# ------------------------------------------------------------------------------
Write-Host "✅ PowerFlow v${script:POWERFLOW_VERSION} loaded" -NoNewline -ForegroundColor Green
Write-Host " ($script:PowerFlowOS)" -NoNewline -ForegroundColor DarkGray
Write-Host ". Type " -NoNewline -ForegroundColor Green
Write-Host "pwsh-h" -NoNewline -ForegroundColor Yellow
Write-Host " for help" -ForegroundColor Green
