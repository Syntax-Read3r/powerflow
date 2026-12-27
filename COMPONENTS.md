# PowerFlow Component Registry

Every file in the architecture, its domain, the platforms it runs on, and the functions it exports.

## Architecture in one line

`components/` holds **platform-agnostic** domain logic and never calls an OS API directly.
It calls **adapters**. `platform/<os>/adapters/` implements the same contracts per OS.
This is why one codebase runs on both Windows and Linux — see
[docs/plan-archive/linux/architecture.md](docs/plan-archive/linux/architecture.md).

---

## Bootloader & Config

| File | Platform | Exports / Purpose |
|------|----------|-------------------|
| `Microsoft.PowerShell_profile.ps1` | Both | Platform-aware bootloader. Detects the OS, loads adapters → components → bindings. Also `$PROFILE` on Linux. |
| `config/PowerFlow.settings.ps1` | Both | `$script:POWERFLOW_VERSION`, `$script:POWERFLOW_REPO`, `$script:CHECK_*` flags and blank legacy database settings |
| `config/paths.windows.ps1` | Windows | Scoop PATH, Starship, Zoxide, auto-navigate |
| `config/paths.linux.ps1` | Linux | `~/.local/bin`, XDG dirs, PowerFlow PATH fragment, Starship, Zoxide, auto-navigate |

---

## Platform adapters — the OS boundary

Both platforms implement the **same contract**. Components call these names and never
know which OS they are on. CI enforces parity (`release-validate.yml`).

| Adapter | Contract | Windows backend | Linux backend |
|---------|----------|-----------------|---------------|
| `adapters/elevation.ps1` | `Test-Admin`, `Assert-Admin` | `WindowsPrincipal` | `id -u` / `sudo` |
| `adapters/file-replacement.ps1` | `Get-PFEntryIdentity`, `New-PFTransferDirectory`, `Copy-PFStage`, `Publish-PFFile` | Volume and file index, protected staging, replace with backup | Device and inode, permission checks, rename with no-replace or exchange |
| `adapters/clipboard.ps1` | `Copy-ToClipboard`, `Get-FromClipboard`, `Test-ClipboardSupport` | `Set-Clipboard` | `wl-copy` → `xclip` → `xsel` |
| `adapters/packages.ps1` | Shared: `Get-PackageManagerName`, `Test-PackageManager`, `Install-PackageManager`, `Test-Dependency`, `Install-Dependency`, `Uninstall-Dependency`, `Get-DependencyInstallHint`; Windows internal: `Add-ScoopShimToCurrentPath`, `Get-PackageManagerRemovalWarning`, `Confirm-PackageManagerRemoval`, `Uninstall-PackageManager` | required Scoop prerequisite; current-process shim activation; separately confirmed removal | apt / dnf / pacman / zypper / apk |
| `adapters/openers.ps1` | `Open-Path`, `Open-Editor`, `Open-Url`, `Get-FileManagerName` | `explorer.exe`, `code` | `xdg-open`, `$EDITOR` |
| `adapters/reachability.ps1` | `Invoke-PFReachabilityProbe`, `Get-PFReachabilityMap` | TCP and ICMP in `platform/common/reachability.ps1` | Same worker in isolated runspaces, no SSH authentication |
| `adapters/terminal.ps1` | `New-TerminalTab`, `Switch-TerminalTab`, `Close-TerminalTabAt`, `Send-TerminalKeys`, `Test-TerminalSupport` | Windows Terminal (`wt`), SendKeys and `Open-PFWslTerminal` | tmux windows |
| `adapters/power.ps1` | `Invoke-Shutdown`, `Stop-Shutdown` | `shutdown.exe /s /t` | `shutdown -h +N` |
| `adapters/env.ps1` | `Get-PersistentPath`, `Add-PersistentPathEntry`, `Test-PersistentPathEntry`, `Get-PathScopeLabel` | Registry (`SetEnvironmentVariable`) | PowerFlow-managed rc fragment |
| `adapters/locations.ps1` | `Get-StarshipConfigPath`, `Get-TerminalSettingsPath`, `Get-TempPath`, `Get-HomePath`, `Get-PowerFlowDataPath`, `Get-PowerFlowConfigPath`, `Get-PowerFlowNavigationDataPath`, `Get-UserFolderPath` | `%LOCALAPPDATA%`, `%TEMP%`; `Get-PowerFlowNavigationDataPath` honours `$env:POWERFLOW_DATA_HOME` and otherwise keeps the legacy home path; **`Get-UserFolderPath` reads the Known Folder registry** — `Join-Path $HOME 'Documents'` is WRONG once OneDrive Known Folder Move redirects Documents/Pictures/Desktop to `~\OneDrive\…`, leaving the local path an empty stub or absent (measured: `~\Pictures` did not exist at all). Takes `-Prefer auto\|local\|known` so someone who keeps files off OneDrive can say so | XDG (`~/.config`, `~/.local/share`), `$TMPDIR`; the navigation-data override has the same contract and fallback; **`Get-UserFolderPath`** faces the same trap in another shape — XDG user dirs can be relocated or localised (`~/Documentos`) — so it uses `xdg-user-dir(1)`, then parses `~/.config/user-dirs.dirs`, then falls back to `~/<Name>` |
| `adapters/pwsh-update.ps1` | `Invoke-PowerShellUpdate` | winget / MSI / Store | apt / snap / dotnet-tool |
| `adapters/apps.ps1` | `Get-InstalledApplication`, `Uninstall-Application`, `Get-DiskHotspot`, `Measure-FolderSize`, `Move-ToTrash`, `Remove-PathPermanently`, `Test-TrashSupport`, `Test-ProtectedPath` | registry + Scoop; Recycle Bin | dpkg / rpm / pacman; `gio trash` | **Storage additions:** `Get-StorageVolume`, `Resolve-StorageVolume`, `Get-StorageNativeCommand`. Windows enumerates via `Get-Volume` (falling back to `Get-PSDrive`), keeping only Fixed/Removable — a network drive is someone else's disk and walking one looks like a hang. Linux uses `findmnt -J -l`, and the **pseudo-filesystem filter is the load-bearing part**: an unfiltered mount list on a modern desktop is mostly noise (one squashfs loop per snap, a tmpfs per session, plus proc/sysfs/cgroup), which would bury the two mounts anyone cares about. Selector resolution is per-platform on purpose — `D`/`d`/`D:`/`D:\`/label on Windows, mount path/device/trailing directory name on Linux — because "what a volume is called" is exactly the knowledge a component must not hold. |
| `adapters/perms.ps1` | `Get-FileMode`, `Set-FileMode`, `Test-PermsSupported`, `Get-Umask`, `Set-Umask` | **returns `$null`** — Windows has ACLs, not POSIX mode bits, and inventing a fake `755` would teach something false | `stat(1)` for the mode; **libc `umask(2)` via P/Invoke** for the umask³ |
| `adapters/fonts.ps1` | `Get-NerdFontName`, `Test-NerdFont`, `Install-NerdFont`, `Uninstall-NerdFont`, `Get-NerdFontInstructions`, `Get-NerdFontInstallHint` | Scoop nerd-fonts bucket; font registry read for detection | download → `~/.local/share/fonts/PowerFlow-NerdFont` → `fc-cache`; `fc-list` for detection |
| `adapters/login.ps1` | `Get-LoginLaunchState`, `Enable-LoginLaunch`, `Disable-LoginLaunch` | **`'always'` / no-op** — pwsh always sources `$PROFILE`, so there is no login hook to manage | the guarded `~/.bashrc` block (byte-identical to `install.sh --auto-login`) |
| `adapters/sysconfig.ps1` | `Test-SysConfigSupported`, `Get-SysConfigOptions`, `Get-SysConfigChoices`, `Set-SysConfig`, `Test-HostNameValid`, `Get-HostRenamePlan`, `Set-HostRename`, `Test-HostResolution` — plus Linux-internal `Get-CurrentHostName`, `Set-MachineHostName` | `Set-TimeZone` / `Set-Culture` / `Rename-Computer` / W32Time, each applied for the user — machine-wide ones via a single UAC prompt (`Invoke-ElevatedCommand`). Four settings: keyboard is omitted because a Windows layout is an input-language tip, not a keymap. Validates a value against its own choices first (`Set-Culture` will otherwise write a bogus culture). **Rename:** `Rename-Computer`, reported as taking effect on restart; there is no `/etc/hosts` analogue to sync, so that half is absent rather than faked | `localectl` / `timedatectl` / `hostnamectl`; a domain model (keyboard/timezone/locale/hostname/ntp) so new settings are one row. Keyboard detects vconsole vs X11 (`Get-KeyboardMode`) so Debian/Ubuntu work too. **Rename:** previews the `/etc/hosts` edit before applying it, backs the file up, and rewrites **only** the 127.x line naming this host. Falls back to `hostname` + `/etc/hostname` where there is no systemd (Alpine, Arch). Rewritten in-process rather than with `sed -i` — .NET regex escaping and POSIX BRE disagree on exactly the characters that matter |
| `adapters/startup.ps1` | `Get-StartupEntry`, `Set-StartupEntryState`, `Remove-StartupEntry`, `Add-StartupEntry`, `Get-StartupFolderPath` | both Startup folders **and** the HKCU/HKLM `Run` keys, joined against `Explorer\StartupApproved` for each entry's REAL state (Task Manager disables by flag, not deletion). Disable writes the same flag; folder deletes go to the Recycle Bin | XDG autostart `.desktop` files (`~/.config/autostart`, `/etc/xdg/autostart`). `Hidden=true` is the analogue of StartupApproved. A system entry is shadow-copied into the user dir rather than edited — the package owns the original |
| `adapters/health.ps1` | `Get-MachineInfo`, `Get-PowerSnapshot`, `Get-StabilityEvents`, `Get-FirmwareInfo`, `Set-CpuMaxState`, `Export-StabilityReport` — plus internal `Get-GpuInfo`, `Get-MemoryInfo`, `Get-DiskInfo`, `Get-SlotInfo`, `Format-HwVendor` (both platforms), plus contract `Get-ProcessMemoryUsage` (RAM by program, with system-critical + self flags) | `powercfg` (hex decoded, stock plans by GUID), WHEA/WER via `Get-WinEvent`, CIM, minidumps. **GPU:** `Win32_VideoController` filtered of virtual/streaming adapters, VRAM from the display-class registry (`AdapterRAM` is uint32 and wraps >4 GB; on an iGPU it reports shared memory, so only dedicated counts). **RAM:** `Win32_PhysicalMemory` using `SMBIOSMemoryType` (`MemoryType` is 0 on modern boards) + configured vs rated speed | cpufreq governor + `scaling_max_freq`, kernel MCE via `journalctl`, `/sys/class/dmi/id` (no root needed), `/var/crash`. **GPU:** `nvidia-smi` then `lspci -mm` (bracketed product name preferred); integrated vs discrete by PCI bus, not vendor — AMD ships APUs *and* cards; VRAM keyed by PCI slot via `Get-DrmVramBySlot`. **RAM:** `dmidecode -t 17` as root or `sudo -n` (never prompts), else size only with a reason |
| `adapters/proxmox.ps1` | `Test-ProxmoxSupport`, `Get-ProxmoxViewData`, `Get-ProxmoxNodeSummary`, `Get-ProxmoxDisks`, `Get-ProxmoxStorage`, `Get-ProxmoxZfsPools`, `Get-ProxmoxGuests`, `Get-ProxmoxUpdates`, `Get-ProxmoxSmartInfo`, `Get-ProxmoxSmartReport`, `Start-ProxmoxSmartTest`, `Get-ProxmoxDiskSafety`, `Get-ProxmoxDiskEvidence`, `Invoke-ProxmoxCapacityProbe` | Local reads return empty or unavailable results — Proxmox VE is a Debian-based hypervisor and does not exist on Windows. The stubs exist so the component loads and `pmx help` still works⁸ | `pvesh` for the node/guest/storage API, `lsblk -J` + `/dev/disk/by-id` for stable identity, `smartctl -j`, `zpool`, `journalctl -k`, `f3probe` for the capacity probe |
| `adapters/proxmox-management.ps1` | `Test-ProxmoxManagementTransport`, `Invoke-ProxmoxManagementQuery`, `Invoke-ProxmoxManagementChange` plus private allow-list/token builders | SSH only: validates a saved target and maps documented operations to fixed `pvesh`, `qm` and `systemctl is-enabled pve-guests.service` tokens | local Proxmox queries, changes and owner-only service checks or the same fixed operations over SSH elsewhere; structured results have `Success`, `Data`, `Error`, `ExitCode`, `NativeCommand`, `FailureKind`; remote errors/previews are alias-only |
| `adapters/proxmox-register.ps1` | `Get-PmxRegisterRoot`, `Resolve-PmxBackupPath`, `Read-PmxPrivateFile`, `Write-PmxPrivateFile` and terminal checks in `platform/common/proxmox-register.ps1` | Current-user ACL and atomic file replacement | Private directories (0700) and files (0600) with atomic replacement |
| `adapters/proxmox-console.ps1` | `Get-PmxConsoleBlocker`, `Invoke-PmxConsoleQuery`, `Invoke-PmxConsoleTerminal` and `Get-PmxConsoleTerminalResult` | Direct the user to the owning Proxmox host | Root-only local `pvesh --noproxy get` reads and a direct `qm terminal` handoff with inherited streams and terminal restoration |
| `adapters/proxmox-zfs.ps1` | Local context, pool snapshot, physical candidates, device settling, preview and saved-plan lifecycle | Unsupported locally. Never forwards ZFS operations | Linux reads structured ZFS, kernel and Proxmox evidence. `proxmox-zfs-store.ps1` owns protected plan files and locks. Live add disabled on both platforms. |
| `adapters/container.ps1` | `Get-ContainerEngineNames`, `Get-ContainerEngineInfo`, `Get-ContainerEngineIdentity`, `Get-ContainerList`, `Invoke-ContainerLifecycle`, `Get-ContainerLogCommand`, `Get-ContainerLogText`, `Get-ContainerInspectState`, `Get-ContainerShellCommand`, `Invoke-ContainerInteractive`, `Get-ContainerComposeProjects`, `Invoke-ContainerCompose` | **Serves BOTH docker and podman** from one body, parameterised by an engine descriptor — podman is a deliberate drop-in and the whole go-template surface was measured byte-identical on podman 6.0.2 and Docker Desktop. Docker Desktop over the `npipe://./pipe/docker_engine` named pipe; podman over a WSL machine. **Never elevates on Windows** for either engine. `Get-ContainerEngineIdentity` records which engine ACTUALLY answered: podman can register itself on the standard docker pipe, so the `docker` CLI's default context may resolve to podman — measured on the author's own host, where `docker version` reported Server 6.0.2 on `fedora-44`. Without it `dkr` would print "docker 6.0.2" and act on podman's containers. **`Get-ContainerLogText` is separate from `Get-ContainerLogCommand` on purpose:** the latter builds a command for `Invoke-ContainerInteractive`, which deliberately does *not* capture output because `--follow` and `exec -it` must inherit the real terminal — a tidied view needs the opposite, the lines in hand before anything is printed. | Same contract, same body. Elevation differs: only **docker** may retry under `sudo -n`, because podman is rootless and `sudo podman ps` queries **root's separate container store** — a different set of containers, not the same ones with more rights, so elevating would show the wrong set and report success. `Clear-PFComposeNoise` strips podman's ANSI-wrapped external-provider banner, which otherwise makes compose JSON unparseable *silently* (the leading byte stops being `[`). The version probe gates on **`$LASTEXITCODE`, read before any pipeline**: podman prints its CLIENT version to stdout and exits 125 when unreachable, and `\| Select-Object -First 1` short-circuits the pipeline and leaves `$LASTEXITCODE` at 0 — both measured. |
| `adapters/ssh-session.ps1` | `Invoke-PFPrivateSshSession`, `Get-PFPrivateSshSessionResult` plus private askpass preparation | Compiles/caches the shipped console helper; the helper reads `CONIN$`, masks input, and writes only to OpenSSH's askpass pipe | Copies/chmods the shipped `/dev/tty` helper; hidden input goes only to OpenSSH's askpass pipe |
| `adapters/guest-ssh.ps1` | `Get-PmxGuestSshTrust`, `Invoke-PmxGuestSsh`, `Save-PmxGuestLinksAtomic` | Shared `platform/common/guest-ssh.ps1` implementation, strict pinned host keys, bounded captured SSH, native terminal for privileged/password commands | Same operation contract and shared implementation, private link file mode on Linux |
| `adapters/powerflow-update.ps1` | `Test-PFUpdateInteractive`, `Get-PFInstalledManifest`, `Test-PFUpdateFiles`, `Invoke-PFUpdateInstaller`, `Get-PFUpgradeStorage` and notice locking in `platform/common/powerflow-update.ps1` | Per-installation receipt under the PowerFlow data directory in local app data | Same helpers using the XDG data directory |
| `adapters/team-room.ps1` | `Get-TeamRoomState`, `Set-TeamRoomArm`, `Set-TeamRoomTask`, `Stop-TeamRoomWatcher` — plus internal `Get-TeamRoomBootInstant`, `Get-TeamRoomArmState`, `Get-TeamRoomWatchers`, `Get-TeamRoomTasks`, `Get-TeamRoomStateRoots` | Scheduled Tasks (`TeamChat-<agent>-<repo>`) for the wake connector; `Win32_Process` command lines to find live `node teamchat-wait.js` watchers; `LastBootUpTime` for the boot instant | `/proc/<pid>/cmdline` for watchers (matched on the **script** name — they are all plain `node`), `/proc/uptime` for the boot instant. `Set-TeamRoomTask` **reports it cannot act**: the wake connector registers a Windows Scheduled Task and team-room ships no Linux equivalent — no cron job, no systemd timer⁹ |

> ⁹ **A standard user folder is not `$HOME/<Name>`, on either platform.** Windows OneDrive
> Known Folder Move redirects Documents/Pictures/Desktop to `~\OneDrive\…` and leaves the local
> path an empty stub — or absent, as `~\Pictures` was on the machine this was found on. So
> `nav -pics` silently vanished and `nav -docs` would have landed in the *wrong* folder, which
> is worse than failing. Linux has the same problem wearing different clothes: XDG user dirs are
> relocatable and **localised** (`~/Documentos`). Both go through `Get-UserFolderPath`.
>
> The **preference** (`auto`/`local`/`known`) lives in PowerFlow config, not the adapter: the
> adapter answers *"where is Documents under policy P"*, the component decides P. Under `local`
> a missing folder returns empty rather than falling back to the redirect — silently falling
> back would ignore the preference the user just set — and `Repair-PFUserFolders` offers to
> create it. Creating is offered and confirmed, never automatic: it is a real directory on
> someone's disk.

> ⁸ **A stub that lies is worse than a stub that is empty.** The Windows Proxmox adapter
> returns `$false`/`@()`/`$null` and never guesses. `pmx` checks `Test-ProxmoxSupport`
> *after* handling `help`, so the help text — the one thing that is useful on a laptop
> while you are reading about the host — still prints, and every other verb says plainly
> that this is not a Proxmox node rather than rendering an empty dashboard.
>
> ⁹ **A cross-platform contract may not fake the half it cannot do.** Both `team-room`
> adapters expose `Set-TeamRoomTask`, because CI's parity check requires it; the Linux one
> prints *why* and returns `$false`. Returning `$true` would have made `team-room start`
> report success for a wake connector that was never installed — the exact class of
> silent lie this command exists to eliminate.

### Command bindings — loaded **after** components

| File | Platform | Purpose |
|------|----------|---------|
| `platform/windows/bindings.ps1` | Windows | **Adds only.** Binds `rm` → `del` and `mv` → `mvf` (safe on Windows: there is no GNU tool underneath, and PowerShell's own `rm`/`mv` are thin Remove-Item/Move-Item aliases). Provides `grep`, `less`, `pwd`, `which`, which Windows lacks. |
| *(Linux has no bindings file)* | Linux | Deliberately absent. `components/` claims no coreutil name, so there is nothing left to unbind — see CLAUDE.md, "Command Shadowing on Linux". Two CI gates keep it that way. |

---

The Windows and Linux adapters import `platform/common/proxmox-management.ps1`
for allow-listed tokens, results and diagnostics, `container.ps1` for inventory
and inspect data, and `ssh-session.ps1` for private result lookup. Each OS owns
transport, launch, privileges, streams and cleanup.

## Components — shared domain logic (both platforms)

| Internal helpers | Platform | Contract |
| --- | --- | --- |
| `Get-PFManualEntries` | Both | Fold `-ManualParent` and `-ManualHint` into the overview. Preserve detail, completion and search |
| `Move-PFParentDirectory`, `Test-PFTabIndex`, `Open-PFConfigurationFile` | Both | Depth, index and editor routing for existing commands |
| `Invoke-PFGitCommit`, `Invoke-PFGitPush`, `Test-PFGitDeletionTarget` | Both | Message and stage boundaries, a single push outcome and local branch checks |
| `Get-PmxAgentSetting`, `Invoke-PmxAllocationChange` | Both | Parse raw evidence, guard desired CPU and memory changes |
| `Invoke-PFLinuxPowerCommand` | Linux | Resolve shutdown as an application even in a root shell |


| File | Domain | Functions |
|------|--------|-----------|
| `components/core/version.ps1` | Core | `Check-PowerFlowUpdates`, `powerflow-update`, `Get-PowerFlowVersion`, `powerflow-version`, `pwsh-reminders`. `Invoke-PFUpdateRequest` validates consent before shared binding. `Invoke-PFUpdateFlow` handles checks, prompts and verification. |
| `components/core/powerflow.ps1` | Both | `Get-PFPreferenceActions`, `Get-PFPreferenceTopics` and `Show-PFPreferenceFocus` supply offline update, edit, startup and system pages. `pfw` and `powerflow` share `Invoke-PowerFlowCommand`. `Get-PFShortForms` supplies help, discovery and completion. Each name is bound only if available. |
| `components/core/whats-new.ps1` and `components/core/releases.json` | Core | `Get-PFReleaseCatalogue` reads bundled text. `Show-PFStartupNotice` claims an unread upgrade. `Show-PFWhatsNew` replays a range or one release offline. |
| `components/core/dependencies.ps1` | Core | `Get-RequiredTools`, `Get-OptionalTools`, `Initialize-Dependencies`, `Check-PowerShellUpdates` |
| `components/yubikey/catalog.ps1` | YubiKey | `Get-PFYubiCatalog` and `Show-PFYubiReference` supply the eight help, search and completion rows |
| `components/yubikey/command.ps1` | YubiKey | `yubi` and alias `yubikey`, strict input checks and the isolated reset workflow |
| `components/yubikey/setup.ps1` | YubiKey | Optional install, USB identity checks, status, setup and native PIN prompts |
| `components/yubikey/ssh.ps1` | YubiKey | Local pair selection, creation and signing walkthrough |
| `platform/{windows,linux}/adapters/yubikey.ps1` | YubiKey | Trusted tools, package sources, permissions and owner checks. Both import `platform/common/yubikey-native.ps1` for processes and ownership and `platform/common/yubikey-ssh.ps1` for files and OpenSSH |
| `components/core/recovery.ps1` | Core | `pwsh-recovery`, `powerflow-uninstall` |
| `components/shared/terminal.ps1` | Both | `Get-PFView`, `ConvertTo-PFVisibleText`, `Get-PFCells`, `Format-PFLines`, `Write-PFLine`, `Write-PFRun`, `Write-PFRule`, `Write-PFHeading`, `Write-PFPair`, `Write-PFInstruction`, `Write-PFField`, `Write-PFTable`, `Write-PFNativePreview`, `Format-PFCapacity` and `Format-PFUsedPercent`. [View rules](docs/terminal-views.md). |
| `components/proxmox/resource-readings.ps1` | Both | `ConvertTo-PmxReading`, `Get-PmxCapacityReading`, `Get-PmxInventoryView` and `Get-PmxStorageState` validate display evidence without changing the records used by commands. |
| `components/shared/strings.ps1` | Shared | `Convert-ToKebabCase`, `Convert-ToSnakeCase`, `Convert-ToPascalCase`, `Convert-ToCamelCase` |
| `components/shared/educate.ps1` | Both | `Register-PFEducation`, `Write-PFEducation`, `Split-PFEducateFlag`, `Test-PFEducationTopic`, `Get-PFEducationTopics` — the `--educate` footer. Analogy first, then one line per element on screen. Prints **after** the output, opt-in only, and a topic is registered beside the view it explains so the two move together |
| `components/shared/flags.ps1` | Both | `Invoke-PFParamCommand`, `ConvertTo-PFCanonicalFlags`, `Write-PFFlagDeprecation`, `Get-PFFlagSuggestion`, `ConvertTo-PFKebab` — **the one place the flag convention is enforced**¹¹. Loads early; every command may route through it |
| `components/shared/volumes.ps1` | Both | `Test-PFPathWritable`, `Get-PFStorageCandidate` — which volumes could hold what grows, and **why the others could not**¹⁵ |
| `components/shared/outcome.ps1` | Both | `Write-PFCancelled`, `Write-PFFailure`, `Write-PFWarning`, `Write-PFNothingFound`, `Invoke-PFNativeStep` — **the message names the outcome that actually happened, the marker names its severity, and both are read from a signal the code is holding.** ❌ is for a failure or a refused mutation; ↩ dim for a user decision; ⭕ for a query's truthful negative. Spend the red marker on someone who merely changed their mind and they learn to scan past it. `Invoke-PFNativeStep` ignores stale exits. Pass `-Output ([ref]$lines)` for a separate Boolean verdict — what success means differs per command¹⁶ |
| `components/shared/timerange.ps1` | Both | `Resolve-PFDayToken`, `ConvertTo-PFTimeRange`, `Add-PFClockTime` — `t@00:40 to 00:50` resolved to two exact instants. Shared because PF-FEAT-004 wants it on `pman events` and PF-FEAT-005 on `pman logs`. **Never rolls past midnight silently**, **never guesses between 05/03 and 03/05** (culture order, flagged for the caller to echo), and **each end carries the offset for its own date** — resolving yesterday with today's offset is an hour wrong across a DST change. `$Now` is injectable so the suite is not hostage to the clock¹⁷ |
| `components/shell/bash-compat.ps1` | Shell | `export`, `unset`, `source`, `alias`¹, `unalias`, `jobs`, `fg`, `bg` — the bash builtins PowerShell lacks |
| `components/shell/keys.ps1` | Both | `Get-PFEditingChords`, `ConvertTo-PFChordKey`, `Get-PFKeyBindingState`, `Set-PFEditingKeys`, `Show-PFKeyBindings`, `pwsh-keys` — word navigation/deletion/selection chords. **Additive only:** binds what is UNBOUND, never replaces a working binding (`--rebind` is the one explicit override). Emacs mode — the Linux default — leaves five of these unbound, which is the actual defect behind PF-UX-003; on Windows they were already bound, so that half is terminal delivery, which `pwsh-keys` says plainly rather than papering over with a remap. `ConvertTo-PFChordKey` exists because **PSReadLine normalises modifier order when reporting** (`Ctrl+Shift+X` → `Shift+Ctrl+X`), so a raw lookup reports a bound chord as unbound and then double-binds it | Same on both |
| `components/shell/history.ps1` | Shell | `history`, `Get-LastCommand`, `Get-LastArg` + PSReadLine handlers for **`!!`** and **`!$`** |
| `components/shell/lessons.ps1` | Shell | **`lesson`**, **`l`** (alias), `Show-LessonIndex`, `Get-LinuxLesson`, `Show-Lesson`, `Get-LessonTopics` — the **one source of truth** for every lesson. Tab-completes commands, brothers and topics. |
| `components/shell/teach.ps1` | Shell | `perms`, `linux-lessons`, `Show-PermissionBreakdown`, `Format-ModeColons`, `Get-LessonMode` |
| `components/shell/brothers.ps1` | Shell | `changemode`, `changeowner`, `changegroup`, `defaultmode`⁴, `whoamifull`, `mygroups`, `lookupentry`, `findfile`, `findtext`, `removefile`, `archive`, `listprocs`, `stopproc`, `service`, `systemlogs`, `listfiles`, `makelink`, `fileinfo`, `firstlines`, `lastlines`, `dirsize`, `diskfree`, `listdisks`, `listports`, `Get-UmaskResult` — each supports `-lesson` |

> ¹ **`alias` is a function, not `Set-Alias`.** PowerShell's `Set-Alias` maps a name to a
> single command and **cannot carry arguments**, so `alias ll='ls -la'` — the most common
> thing anyone does with an alias in bash — is impossible with it. PowerFlow compiles
> bash-style aliases into functions instead, which can.
>
> ¹² **`pc-name` changes two things because changing one is the bug.** `hostnamectl
> set-hostname web-prod` leaves `/etc/hosts` naming the old host, and the next `sudo` prints
> *"unable to resolve host web-prod"* — it still works, after a fallback timeout, so the cost
> shows up as every elevated command being slower rather than as an error anyone traces. So
> the rename previews **both** edits, backs `/etc/hosts` up, rewrites only the 127.x line that
> already names this host — an operator's own static entries are not a rename's business — and
> then *verifies* the new name resolves rather than assuming it. If the hosts edit fails after
> the rename succeeded it says so exactly, and hands over the command to finish: a partial
> change reported as a failure would send someone looking for a rename that already happened.

> ⁷ **`pc-cap` records before it changes — the order is the feature.** The prior plan and
> cap are written to `~/.powerflow-power-state.json` *before* anything is modified; a second
> `pc-cap` refuses while a record exists (100→85→70 must not make "restore" mean 85);
> restore verifies by re-querying and only then deletes the record; and `pc-whoami` banners
> for as long as the record exists, so an abandoned cap cannot go unnoticed. Born from a
> real incident where a "temporary" 85% cap was left behind with no record of the original.
> The gate now also forbids `powercfg`/`Get-CimInstance`/`Get-WinEvent` in `components/`.
>
> ⁶ **`mv` is overloaded by argument count, deliberately.** One argument **cuts** (the
> PowerFlow cut/paste workflow: `mv <file>` … `mv-t`). Two or more is a **real move**, because
> `mv a.txt b.txt` used to join its arguments into the filename `"a.txt b.txt"`, find nothing,
> and silently do nothing at all. The one ambiguous case — `mv my report.txt`, an unquoted name
> containing a space — still cuts, but only when that reading is unambiguous (the joined name
> exists *and* the first word does not). Overwriting prompts unless `-f`, matching PowerFlow's
> `rm` rather than GNU, which clobbers silently.
>
> ⁵ **`Split-GnuArgs` is why `rm -rf` works on Windows.** These functions take **no
> `param()` block**, deliberately. A `param()` block makes PowerShell try to bind `-r`,
> `-p` and `-f` as *parameter names* — it then either throws (*"the parameter name 'p' is
> ambiguous"*) or silently drops the flag into `$args`, where it is mistaken for a
> filename. That is the identical bug that made `ls -ld dir` list the wrong directory.
> Hand-parsing `$args` is the only way a PowerShell function can accept `rm -rf x`.
> It handles bundled shorts (`-rf`), long flags (`--recursive`), and `--` (so you can
> delete a file genuinely named `-rf`). None of it runs on Linux — bindings hands those
> names back to the GNU coreutils.
>
> ³ **`umask` is a shell builtin, not a binary.** There is no `/usr/bin/umask` to run, and
> `sh -c 'umask 022'` sets the umask of a subshell that then exits — changing nothing. It
> must be done in-process, so the Linux adapter P/Invokes libc's `umask(2)` (verified on
> both glibc and musl). Note that `umask(2)` has **no getter**: it always *sets*, returning
> the previous value, so `Get-Umask` sets `0`, captures the old value, and restores it
> immediately. Skip that restore and you have silently made every new file world-writable.
>
> ⁴ **`defaultmode` does not go through `Invoke-Brother`** for exactly that reason — there
> is no binary to exec. It calls the adapter, and prints what the mask actually *produces*
> (`022` → files `644`, dirs `755`), because a umask is **subtractive** and that is the
> part people get wrong.
>
> **PowerFlow does not wrap the real command names.** An earlier design defined a function
> per command so `chmod -lesson` would work; it was removed. A PowerShell function does not
> forward stdin, so a wrapped `grep` would make `cat f | grep x` **hang** — which meant
> `grep`/`rm`/`cp`/`cat` had to be denylisted, i.e. the commands a beginner most needs were
> the ones that could not have a lesson. `lesson <command>` shadows nothing, so it covers
> every command instead. See [components/shell/lessons.ps1](components/shell/lessons.ps1).
>
> ² **`nav` used to hardcode `~/Code`** — as the literal string `"$HOME\Code"`, which on
> Linux interpolates to `/home/you\Code` (a backslash is a legal *filename* character
> there, not a separator) and therefore matches nothing, ever. Roots are now a
> configurable list: `~/Code` on Windows, `~` on Linux, plus whatever you add.
> **The default is deliberately not `/`** — that walks `/proc`, `/sys`, `/dev` and `/run`,
> which are kernel-backed pseudo-filesystems, and throws permission errors across most of
> the rest. Add the real ones you want instead: `nav roots add /srv`.

> ¹³ **One anchor, several spellings — because the built-ins always had them.** `-pictures`
> and `-pics` have reached the same place since anchors existed; a user's own anchor could
> hold exactly one name, so wanting both `-projects` and `-pro` meant saving the directory
> twice and seeing two unrelated rows in `nav anchors` for one folder. The anchor file now
> stores `{ "projects": { "path": …, "aliases": ["pro"] } }` and **still reads the old flat
> `{ "name": "path" }` shape**, so nothing has to be migrated at profile load — a startup
> migration is a startup failure mode. Two properties are load-bearing: **the folder names
> itself** (`nav --anchor D:\Projects` needs no second word, because the directory's own
> name is what anyone would have typed), and **spellings accumulate rather than replace** —
> re-anchoring a directory to move it used to overwrite the alias list with whatever was on
> that command line, silently destroying names the user had deliberately chosen. A spelling
> that would shadow a built-in, or that another anchor already owns, is reported and dropped
> rather than made fatal; the anchor asked for is still worth creating.
>

> ¹⁵ **Drive type is not a safety signal, and one rule about hardware may not exist twice.**
> Windows reports a USB-attached external disk as `DriveType='Fixed'` — measured on a WD My
> Passport showing 481 GB free and `IsSystem` false, which is indistinguishable from an ideal
> second drive to any check based on `IsSystem` alone. Eligibility therefore joins against
> `Get-DiskInfo`, because the bus lives on the DISK; its `Letters` field is space-joined and
> holds drive letters on Windows and mount points on Linux, which is why a single join serves
> both platforms. Writability is **probed** with a create-and-delete, never inferred: a mount
> can be read-only or owned by another user while its permission bits look fine.
>
> It lives in `shared/` rather than beside `storage` because **`nav setup` asks the same
> question of directories that `storage root` asks of volumes**, and each had grown its own
> copy — the exact drift that put a hand-maintained CI list five names behind reality. It
> cannot live in `components/system/` either: the bootloader loads `navigation` FIRST, so the
> dependency would run backwards through the load order and trap whoever next reorders it.
> ¹⁴ **`nav setup` exists because nav's default roots are all on the system drive.**
> `~/Code` on Windows, `~` on Linux — so someone whose work lives on a second disk gets a
> nav that finds none of their projects, with nothing on screen to suggest the roots are
> why. Measured on the machine this was written for: the search roots were the home
> directory and one folder inside it while every repository sat on another drive. The
> command picks the directory, names it, and then **separately** offers to make it what a
> bare `nav` searches — separate because an anchor only buys `nav -pro <name>`, and the
> original complaint was that plain `nav <name>` found nothing. Second-drive detection is
> `Get-StorageVolume`'s existing `IsSystem` flag, not new enumeration. On Linux a volume is
> a mount, so `/boot`, `/snap`, `/var/…` and friends are skipped: they are machinery, and
> offering them would bury the one mount that matters.
| `components/navigation/roots.ps1` | Navigation | `Get-NavSearchRoots`, `Get-NavDefaultRoots`, `Add-NavSearchRoot`, `Remove-NavSearchRoot`, `Reset-NavSearchRoots`, `Show-NavSearchRoots`, `Format-NavPath` — **where `nav` looks**, persisted to `$POWERFLOW_DATA_HOME/.nav_roots.json` when configured and the legacy `~/.nav_roots.json` otherwise² · plus the **named-starting-point layer shared by `nav` and `ls`**: `Get-PFNamedRoots`, `Get-PFRootAliases`, `Resolve-PFRootAlias`, `Get-PFRootChoices`, `Resolve-PFRootedDirectory`, and user **anchors** `Get-PFUserAnchorTable`/`Get-PFUserAnchors`/`Get-PFUserAnchorAliases`/`Save-PFUserAnchorTable`/`ConvertTo-PFAnchorKey`/`Get-PFAnchorNameProblem`/`Add-PFAnchor`/`Remove-PFAnchor`/`Show-PFAnchors`¹³, the **code-root setup** `Get-PFCodeRootCandidate`/`Select-PFCodeRoot`/`Invoke-PFDevRootSetup`¹⁴, plus the OneDrive-vs-local folder preference `Get-PFFolderPreference`/`Set-PFFolderPreference`/`Repair-PFUserFolders`⁹ |
| `components/navigation/bookmarks.ps1` | Navigation | `Initialize-DefaultBookmarks`, `Get-Bookmarks`, `Save-Bookmarks`, `Add-Bookmark`, `Remove-Bookmark`, `Rename-Bookmark`, `Show-BookmarkList` |
| `components/navigation/projects.ps1` | Navigation | `Search-Projects` |
| `components/navigation/nav.ps1` | Navigation | `nav`, `nav roots`, `nav anchors`, `nav b .`, `z` (alias) — **hand-parses ``, no `param()` block**: a param block binds `-srv`/`-pics` as parameter NAMES, so `nav -srv complete` never reached the body (it just printed help). Same trap as `rm -rf`, footnote ⁵ |
| `components/navigation/directory.ps1` | Navigation | `here`, `..`, `...`, `....`, `.....`, `~`, `back`, `cd-` (alias), `copy-pwd` |
| `components/files/listing.ps1` | Files | `ls`, `la`, `ll`, `clr` (alias) — `ls -<anchor> <name>` lists a directory without typing its path (same resolver as `nav`); `-recurse`/`-depth N` accepted as the spellings PowerShell users already type. **`-r` is NOT aliased** — that is GNU reverse-sort |
| `platform/common/installation-inventory.ps1` | Both | Installation ownership, migration from the digests in `legacy-installation.json` and reversible file changes shared by both uninstall paths and the installer |
| `components/files/replacement.ps1` | Both | Private transfer policy shared by paste, move and rename. Revalidates identity, content and parent, and retains recovery files on partial completion |
| `components/files/operations.ps1` | Both | `del`¹, `mvf`¹ ⁶, `Invoke-GnuMove`, `mv-t`, `mv-c`, `Split-GnuArgs`⁵ — both report themselves as the name they were **invoked** as (`$MyInvocation.InvocationName`), so `rm -rf x` on Windows says `rm:` while `del -rf x` says `del:`. Neither is named after a coreutil, so neither needs unbinding anywhere |
| `components/files/rename.ps1` | Both | `rn`¹¹ (shim) + `Invoke-PFRenameFile` — interactive rename; `--chmod <mode>` applies a POSIX mode to the **new** path afterwards and verifies it. A failed chmod never rolls the rename back: it reports the partial success and prints the exact recovery command. Linux only — Windows refuses rather than mapping NTFS ACLs to a numeric mode | `rn` |
| `components/files/clipboard.ps1` | Files | `open-pwd`, `op`, `paste-file`¹¹, `pf`¹¹, `copy-file`, `cf`, `Invoke-PFPasteFile` — `pf` is the short name for the same implementation, not a forwarder to `paste-file` |
| `components/git/remote.ps1` | Git | `Create-RemoteRepository` |
| `components/git/commit.ps1` | Git | `git-a` — add, commit and push interactively. `git-a-plus` and its four one-line wrappers (`git-aa`, `git-aq`, `git-ad`, `git-am`) were **pruned** at the owner's request as unused; that also deleted DECISIONS 1.3's hazard rather than guarding it, since `git-a-plus -a` was the command whose `-a` bound to `-AmendLast` by prefix and rewrote the last commit |
| `components/git/branches.ps1` | Git | `git-branch`, `Invoke-DeleteBranch`, `git-b`, `git-cm`, `git-bd` (safe, `branch -d`), **`git-bd-force`** (`branch -D`), `git-c.sb` — the force variant is `git-bd-force` and NOT `git-bD`: PowerShell's function table is case-insensitive, so the two names were one function and the force-delete silently replaced the documented-safe one |
| `components/git/rollback.ps1` | Git | `git-rba`, `grba` (alias), `git-rb` |
| `components/git/interactive.ps1` | Git | `git-l`, `git-log`, `git-s`, `git-st`, `git-pick`, `git-p`, `git-stash`, `git-remote`, `git-sh`, `git-r` |
| `components/git/version-files.ps1` | Git | `Get-ProjectVersionSource`, `Get-ProjectVersion`, `Set-ProjectVersion`, `Update-ProjectVersion`, `Test-VersionDrift`, `Get-VersionFileDefinition`, `Read-TomlSectionVersion` — detects and rewrites `package.json` / `pyproject.toml` / `Cargo.toml` / `*.csproj` / `build.gradle` / `VERSION` / PowerFlow settings |
| `components/git/release.ps1` | Releases / Both | `release`, `Invoke-PFReleaseCommand`, `Invoke-PFRelease`, `Show-PFReleaseSetup`, `Show-PFReleaseHelp`, `Write-PFReleaseGuide`, `Get-PFReleaseDocs`, `Get-PFReleaseGuidePath`, `Write-PFReleaseMigration` — `release` prepares the version/commit/tag/push flow, `release setup` confirms the target before writing `docs/release-help.md`, and `release help` is read-only. An unconfigured project reports and points without writing; older `docs/git-release-help.md` guides remain recognized. `git-rl` and `git-release`¹¹ remain wrappers with their existing setup flags and once-per-session migration hints. A conflicting `release` command is preserved. Runtime documentation stays under `docs/git-rl/` for installation compatibility. Tests in `tests/git/` |
| `components/git/reset.ps1` | Git | `git-f`, `git-next` with interactive cleanup previews and protected lockfiles |
| `components/github/repositories.ps1` | GitHub / Both | `Get-PFGitHubToken`, `New-PFGitHubHeaders`, `Get-PFGitHubError`, `Get-PFGitHubRepositories`, `ConvertTo-PFGitHubDate`, `ConvertTo-PFGitHubRepository`, `Get-PFGitHubAgeCutoff`, `Select-PFGitHubRepositories`, `Set-PFGitHubPages`, `Get-PFGitHubListing`, `Format-PFGitHubText` — complete pagination, stable last-push order, and Pages evidence; unavailable details never erase enabled hosting |
| `components/github/browser.ps1` | GitHub / Both | `Show-PFGitHubBrowser`, `Show-PFGitHubRepositoryAction`, `Invoke-PFGitHubOrgBrowser`, `Format-PFGitHubRow`, `Show-PFGitHubDetails`, `Test-PFGitHubInteractive`, `_GhL-CommitCount` — picker/report, selected clone/open/copy, legacy three-confirmation deletion, organization clone-all |
| `components/github/review.ps1` | GitHub / Both | `Show-PFGitHubReview` — all owned repositories by oldest last push, optional age/Pages filters, no deletion/archive action |
| `components/github/command.ps1` | GitHub / Both | `github` (`stale`, `org`, `token status/reset`, `help`), `Invoke-PFGitHubCommand`, `Get-PFGitHubArguments`, `Show-PFGitHubHelp`, `Write-PFGitHubMigration`; legacy `gh-l`, `gh-l-org`, `gh-l-status`, `gh-l-reset` wrappers. Shared canonical flag translation; `gh` is unchanged; another `github` command is never silently shadowed |
| `platform/windows/adapters/github.ps1`, `platform/linux/adapters/github.ps1` | GitHub / Both | `Get-GitHubSavedToken`, `Set-GitHubSavedToken`, `Remove-GitHubSavedToken`, `Show-GitHubTokenStatus` — same contract; Windows keeps the existing credential key, Linux explicitly reports no saved-token store. Components resolve `GITHUB_TOKEN` first |
| `components/terminal/tabs.ps1` | Terminal | `send-keys`, `open-nt`, `close-ct`, `next-t`, `prev-t`, `open-t`, `close-t` |
| `components/help/names.ps1` | Both | Maps available task names, syntax and previous terms onto stable help records. The registry tracks actual bindings. |
| `components/files/command.ps1` | Both | Conditional `file` and `f` entry points for clipboard operations, held moves and immediate file actions. |
| `components/git/command.ps1` | Both | `pfw git` and conditional `pgit`, native ownership checks, stream guards and separate UI routes. |
| `components/system/pc.ps1` | Both | `pc` routes health, scheduling and settings to existing handlers. |
| `platform/common/storage-folders.ps1` | Both | Adapter-shared resolution and bounded measurement for `storage <volume> <folder>`. |
| `components/system/config-files.ps1` | System | `pwsh-profile`, `pwsh-starship`, `pwsh-settings` |
| `components/system/shutdown.ps1` | System | `shutdown`, `s` |
| `components/system/path.ps1` | System | `set-path` |
| `components/system/apps.ps1` | System | `installed-apps`, `i-a` (alias), `disk-big`, `d-b` (alias), `Get-SizeBands`, `Convert-ToBytes`, `Format-Size`, `Format-Age`, `Resolve-SizeRange`, `Show-SizeBandMenu`, `Show-AppPicker`, `Show-BandOverview`, `Invoke-AppAction` |
| `components/system/health.ps1` | System | `pc-whoami` (+ `--power`, `--crashes [--export]`, `--bios`, `-ram [level|<name>|-min N]`, `-days N`), `Show-RamIndex` (the level map), `Show-RamDetail` (one level, read-only), `Show-RamProcesses` (drill-in with command lines), `Stop-RamProcess` (one PID), `Stop-RamGroup` (whole program, harder warning), `Format-DriveSize`, `pc-cap`⁷, `pc-name`¹² (+ `pc-hostname`) — machine vitals, a CPU cap with guaranteed restoration, and the one command here that **mutates**: renaming the host and syncing `/etc/hosts` in the same step, so `sudo` does not start printing `unable to resolve host`. Design: [pc-whoami design](docs/plan-archive/pc-whoami/README.md) |
| `components/containers/containers.ps1` | Both | `dkr` (docker) and `pman` (podman), plus their `logs` / `inspect` (alias `show`) / `shell` / `up` / `down` / `restart` / `stop` / `start` verbs. **`logs` defaults to timestamps on, 30 lines, tidied, with a lifecycle footer.** Tidying is deliberately weak — only runs of *identical adjacent* lines collapse, never across a gap, never reordered — because shape-matching means calling two DIFFERENT messages equivalent, and the first time that is wrong it hides the line someone was looking for. Errors, warnings, exceptions, stack frames, OOM kills, auth failures, non-zero exits, signals, HTTP lines and 4xx/5xx never collapse. `--raw` opts out entirely, `-f` streams untouched (timing is the evidence). `inspect` reports the stop signal as **`(configured)`** and only calls an exit `clean` once the container has FINISHED — a running container also has exit code 0. **One implementation, two entry points** — the command NAME is the engine selector, so there is no `--engine` flag to remember, the same reasoning as `storage <volume>` being a word rather than `-D`. A switchable alias was rejected because it would make `dkr` mean different things on different machines, so help text, docs and muscle memory would all become machine-dependent. **No `param()` block**: PowerShell would bind `-a`/`-f` as parameter *names*, and prefix matching would make single letters ambiguous. Names resolve container → compose service → project → substring, so `dkr restart sonarr` works from any directory. Stopped containers are listed, not hidden. `dkr restart` is compose-correct — plain `restart` ignores an edited compose file. `down` can never reach `-v`. When zero containers come back it **re-probes engine health before claiming "no containers"**, because podman can report a usable version while unreachable and a confident wrong answer is worse than a slow one. | Design: [dkr plan](docs/plan-archive/docker/dkr.md); tests in `tests/containers/` |
| `components/system/storage.ps1` | Both | `storage` and its `apps` / `big` / `docker` / **`root`** verbs, plus `Format-StorageSize`, `Format-StorageBar`, `Get-StorageColour`. **One noun for "where did my space go", across every volume.** `installed-apps` and `disk-big` both answered that question under unrelated names, and neither could answer the one that comes first — *which drive is full* — because `Get-DiskHotspot` only ever returned system-drive locations. Measured on the author's box: four volumes, three unreachable, including a 1.8 TB external. Volumes and filesystem folders are **positional targets**: a flag per drive letter is an unbounded set, drive letters do not exist on Linux, and PowerShell's parameter **prefix** matching would make `-D` ambiguous with `-Detailed`/`-Depth`. Verbs are dispatched before volume resolution so `storage apps` cannot be eaten by a volume labelled "apps". `storage docker` defers to `docker system df` because a directory walk of the docker root double-counts shared overlay2 layers. Nothing is renamed — `installed-apps`, `i-a`, `disk-big` and `d-b` keep working, and the verbs delegate to them. | Shape follows [dkr](docs/plan-archive/docker/dkr.md); tests in `tests/storage/` |
| `components/proxmox/*.ps1` | Both (physical host/disk actions Linux-only) | Ordered domain: `shared`, `connection-state`, `config`, `resource-readings`, `host`, `physical-disks`, `evidence`, `disk-model`, `vm-read`, `vm-config`, `network-config-model`, `guest-network-model`, `network-view`, `network-read`, `clone-plan`, `vm-change`, `disk-grow`, `snapshots`, `guest-catalog`, `guest-operations`, `guest-connection`, `guest-change`, `guest-agent`, `guest`, `resource-pool-catalog`, `resource-pool-model`, `resource-pool-read`, `resource-pool-tree`, `console-inventory`, `console`, `id-catalog`, `id-model`, `id-change`, `id-live`, `id-read`, `resource-pool-change`, `zfs-model`, `zfs`, `help`, `command`. `zfs-model` verifies mirror partners, disk identities, alignment and preview. `zfs` handles the local numeric picker, status, review and verification. The four network components separately own configured adapters, VM-reported interfaces/addresses/stats, stable tables/JSON, and read-only orchestration. They match only by valid unique MAC, infer a primary address without claiming reachability, and reveal the fixed native VM-agent read only with `--show-native`. `disk-model` owns exact bytes, IEC displays, boot roles, eligibility, and the shared disk table. `clone-plan` owns per-disk placement/capacity and plan-versus-result JSON. `disk-grow` owns the three strict grammars, single-disk inference, byte/delta/capacity planning, and guarded execution. Remote transport failures and previews are alias-only. Mutations preview, confirm, revalidate, execute an allow-listed adapter operation, verify, and audit. **Escape is not a failure:** both resolvers (`Resolve-PmxManagedVm`, `Resolve-PmxDisk`) return one envelope carrying `Cancelled`, and every call site renders it through `Write-PmxResolveFailure` — so a cancellation is dim and unmarked while the four genuinely-actionable outcomes keep the red marker. `Test-PmxCanPick` is the single rule for whether a picker may open at all. **`pmx net status`** is the fleet reachability view: one row per VM (stopped ones retained), seven distinct SSH states that are never flattened, probing only agent-reported addresses — no ARP/DNS/DHCP/sweep of any kind — and `ready` means the TCP port answered, never that a login would succeed. **Unknown commands suggest, never run:** `Get-PmxKnownRoutes` derives the suggestion set from `Get-PmxCommandInventory` so it cannot drift from the command table, and `Write-PmxUnknownCommand` prints at most three prefix-first matches — there is no confirm-and-execute path, which is what makes a near-miss on a destructive word harmless. `Get-PmxHelpTopics` and `Show-PmxHelpFocus` share action IDs with the native reference. `Get-PmxFocusHeading` and `Get-PmxHelpGroupHint` supply headings and safety guidance. `ConvertFrom-PmxPoolOptions` validates literal tree options for both help and execution. The router only routes; `Show-PmxHelp` renders the offline reference from `Get-PmxCommandInventory`. | Design: [VM-management plan](docs/plan-archive/proxmox/pmx-vm-management.md), [network inspection](docs/plan/proxmox/pmx-vm-network-inspection.md), [disk/clone contracts](docs/plan-archive/proxmox/pmx-disk-and-clone-output-contracts.md); user syntax: `pmx help` |
| `components/proxmox/vm-config.ps1` | Both | Detailed settings including pending edits, filtered JSON and direct pool evidence. `clone-plan` verifies pool placement before configuration. | [VM guide](docs/proxmox.md) |
| `platform/common/proxmox-agent.ps1`, `components/proxmox/guest-agent.ps1` | Both | Fixed public fingerprint and Debian hostname operations, privileged confirmation, backup and independent verification. | [Guest setup](docs/proxmox-guest.md) |
| `components/proxmox/clone-deployment.ps1`, `first-boot.ps1` | Both | `Get-PmxDeploymentTarget` checks the clone between changes. `Invoke-PmxDeployment` starts and follows the matching job. `Invoke-PmxFirstBoot` reads status or cancels a pending job. | [Clone workflow](docs/proxmox.md#start-a-clone-and-verify-first-boot) |
| `platform/common/proxmox-first-boot.ps1` | Both | `New-PmxFirstBootTokens` restricts management requests to preflight, status, registration and cancellation. | [Management tests](tests/proxmox/adapter-contract.ps1) |
| `platform/linux/first-boot/install.sh`, `host.ps1`, `jobs.ps1` | Linux | Separately installed owner helper. `Start-FirstBootEvent` consumes the event and `Invoke-FirstBootWorker` verifies the guest. | [Owner installation](docs/proxmox.md#prepare-the-owning-node-for-one-time-setup) |
| `components/proxmox/guest-*.ps1`, `guest.ps1` | Both | Typed guest route catalog and help, fixed Debian operation templates, verified local associations, restricted agent read decoder, pure mutation plans, guest dispatcher and separate VM rename. | [Guest plan](docs/plan/v5.3.0/PowerFlow-Guest-Management-Plan.md), tests in `tests/proxmox/` |
| `components/proxmox/console*.ps1` | Both, local access on Proxmox only | `console-inventory` interprets current values, pending changes and deletions for the tree view. `console` handles validated selectors, eligible VM and port choice, identity checks and guest session guidance. | [VM consoles](docs/proxmox.md#vm-consoles) |
| `components/proxmox/id-*.ps1` | Both | Offline register catalogue, validation, guided edits and sparse lookups. Live comparisons verify the endpoint and cluster around a fresh pool snapshot. Suggestions use the existing targeted availability check. | [VMID register](docs/proxmox.md#private-vmid-register) |
| `components/proxmox/resource-pool-search.ps1` | Both | `Find-PmxPoolPath` and `Select-PmxPoolPath` resolve visible paths for status and move with explicit ambiguity handling. |
| `components/proxmox/resource-pool-metrics.ps1` | Both | `Add-PmxTreeMetrics` attaches requested guest and server readings with independent coverage. |
| `platform/common/proxmox-metrics.ps1` | Both | `Invoke-ProxmoxMetricBatch` runs bounded, allowlisted management reads for the resource tree. |
| `components/proxmox/resource-pool-*.ps1` | Both | Command catalog, ordinal cluster inventory, connected human tree, read views and confirmed creation or single-QEMU membership changes. Both adapters load the typed token builders and JSON parser in `platform/common/proxmox-resource-pools.ps1`. | [Resource pools](docs/proxmox-resource-pools.md) |
| `components/proxmox/vm-read.ps1` | Both | `Show-PmxVmAutostart`, `Get-PmxVmAutostart` and `ConvertFrom-PmxVmStartup` report next-boot settings and HA. Check the service only on the verified owner. | `pmx help` |
| `components/system/team-room.ps1` | Both | `team-room` (+ `start <name>`, `stop <name>`, `list`, `help`, `-All`), `Show-TeamRoomList`, `Show-TeamRoomDetail`, `Invoke-TeamRoomAction`, `Format-TeamRoomAge` — **see and stop the agent watchers you started.** Reports all three independent states separately (wake connector · boot-scoped arm stamp · live watcher process) because any one of them alone does nothing¹⁰ |
| `components/system/fonts.ps1` | System | `pwsh-font` — install the Nerd Font the prompt and `ls` need, then print the one manual terminal-config step. All OS work is in the fonts adapter |
| `components/system/login.ps1` | System | `pwsh-autologin` (Linux) — toggle "start PowerFlow on login" without re-running the installer; writes the same guarded hook as `install.sh --auto-login`. `pwsh-exit` (Linux) — drop to bash without closing the SSH session (`exec pwsh` login shell has no bash to fall back to) |
| `components/system/sysconfig.ps1` | Both | `pwsh-config`, `Complete-SysConfigChange` — one fzf-driven menu that **applies** OS settings (timezone/locale/hostname/time-sync, plus keyboard on Linux): systemd on Linux, native cmdlets on Windows. Replaces the Debian-only `dpkg-reconfigure`. Extensible: new settings are a row in the adapter |
| `components/system/startup.ps1` | Both | `start-folder` (alias `startup`), `Show-StartupList`, `Resolve-PFStartupChoice`, `Invoke-StartupAction` — one list of everything that runs at login. Picker-as-manager: Enter **toggles** (reversible), ctrl-d deletes (confirmed, name typed back), ctrl-o opens the folder. `start-folder add <path>` / `list` / `open` |
| `components/network/server-privacy.ps1` | Network | `Get-PFServerTarget`, `Format-PFServerPublicRow`, `Invoke-PFServerSsh`, `Test-PFServerInteractiveAuth`, `Show-PFServerAuthenticatedInfo` and `Update-PFServerSeen` check the saved endpoint after authentication before recording a sighting or revealing details. Ordinary UI and credential prompts get aliases; platform adapters alone receive endpoint tokens; `srv <name> info` reveals details only after successful authentication. Passwords travel only through the helper-to-OpenSSH askpass pipe and are never persisted. |
| `components/network/servers.ps1` | Network | `srv` (private alias/status picker: Enter connect · ctrl-d delete · ctrl-r rename), `srv <name> info`, `srv add`, `srv rm`, `srv rename`, `srv list`, `Show-PFServerPicker`, `Test-ServerOnline`, `Get-PFHostReachability`, `Get-PFServers`, `Save-PFServers` — named SSH connections in `~/.powerflow-servers.json`. Status = TCP probe of the ssh port with ICMP tiebreaker: `online` / `no-ssh` / `offline`. `Get-PFHostReachability` and `Test-ServerOnline` use the same adapter. Parallel workers load the installed file in their runspace and receive targets as data. An open port does not verify SSH login. |
| `components/help/registry.ps1` | Help | `Register-PFCommand`, `Get-PFCommandRegistry`, `Get-PFHelpSections`, `Get-PFHelpChapters` — the **one source of truth** for the command surface. Loads FIRST; every component registers its commands beside their definitions; sections fold into chapters (`$PF_HelpChapters`) for the printed manual; CI fails the release on an unregistered command |
| `components/help/catalog.ps1` | Both | `Get-PFHelpBrowserRows` expands registered commands and family actions on demand. `Get-PFHelpIndex` and `Get-PFHelpMatch` provide grouping and topic resolution. `Set-PFHelpTasks` enriches the active records with effects, warnings and syntax. `Get-PFHelpTasks` projects nonempty task groups. `Get-PFHelpNavigation` and `Complete-PFHelpTopic` reuse active names and literal topics. Registration invalidates the cached rows, navigation and finder selections. |
| `components/help/menu.ps1` | Both | `Show-PFTaskFocus` and `Write-PFHelpTaskRow` render module and task records. `Show-PFHelpModule`, `Write-PFHelpFooter`, `Write-PFHelpIndexRow` and `Write-PFHelpMiss` share page layout and recovery. `pwsh-h` (alias `pwsh-help`) — rendered from registered commands and action metadata. Default is `Show-PFManual`: a grouped, printed manual folded into a few chapters (`$PF_HelpChapters`); `pwsh-h -a` / `pwsh-help --advanced` is the `Show-PFHelpBrowser` fzf finder; `pwsh-h <topic>` filters a section/command/lesson via `Show-PFHelpSections` / `Show-PFCommandDetail` |

> ¹¹ **Flags are `--word` and `-x`, and one file enforces it.** `Invoke-PFParamCommand` is what
> makes `--long` bind at all. A PowerShell `param()` block cannot bind a double-dash flag — it
> *misbinds* it, landing `--force` in whichever value parameter comes next and displacing the
> real value — so twelve commands are now a one-line shim (`pc-whoami`, `pwsh-h`, `pwsh-font`, `disk-big`,
> `installed-apps`, `paste-file`, `pf`, `set-path`, `team-room`, `git-rb`, `git-release`,
> `powerflow-update`) over an unchanged Verb-Noun implementation that keeps its `param()` block,
> its case-insensitivity and its prefix matching. Legacy single-dash words still work and say so
> once per session. An **unknown** flag is refused with a suggestion rather than dropped, which
> is what closes DECISIONS 1.4 generally: `pwsh-font --status` used to install a font because the
> unbindable token vanished into `$args`. See [ETHOS.md](docs/plan/ethos/ETHOS.md); asserted by
> `tests/flags/`.
>
> ¹ **Never named after a coreutil.** PowerFlow's delete and move are **`del`** and
> **`mvf`** on *every* platform — they are not clones, and borrowing `rm`/`mv` would mean a
> Linux user's reflexes silently getting different behaviour. Windows additionally binds
> `rm`/`mv` to them, because there is no GNU tool there to hide. `cp` and `cat` are gone
> entirely (PowerShell already ships both as built-in aliases on Windows, so they were
> adding nothing there while hiding the real tools on Linux); `mkdir`/`touch`/`rmdir` moved
> to `windows-only/coreutils.ps1`, since Windows ships none of the three.
>
> ¹⁰ **A team room is three separate things, and `team-room` refuses to merge them.** A
> wake connector (a Scheduled Task) can be Ready while nothing is armed; an arm stamp can
> be present but belong to a *previous boot*; a watcher process can be running with neither.
> Collapsing these into one "on/off" is what made a room impossible to reason about — the
> owner could not tell whether anything would actually happen, and so could not tell
> whether stopping it had worked. The list shows all three per room and derives **Live**
> from them; `Live` is the honest answer to "will an agent wake up?".
>
> The arm stamp is deliberately **boot-scoped**: it records the boot instant (now minus
> uptime, so a clock change moves both together) and anything outside a 3-minute tolerance
> reads as *disarmed*. Unreadable, malformed and previous-boot stamps all **fail closed**,
> each with its own reason string. And `Stop-TeamRoomWatcher` re-verifies the process is
> still a `teamchat-wait` before signalling — a PID confirmed by a human seconds ago can be
> a different program by the time they answer.

---

## Windows-only

| File | Platform | Functions |
|------|----------|-----------|
| `windows-only/coreutils.ps1` | Windows | `mkdir` (`-p`), `touch`, `rmdir` — GNU clones for the one platform that ships none of them: Windows has no `touch` at all, its `mkdir` is a New-Item wrapper with no GNU flags, and its `rmdir` will not ask before taking a directory's contents with it. Never loads on Linux, where the real tools are better. |
| `windows-only/wsl.ps1` | Windows | `wslo`, optional typed expansion, `open-ubuntu`, `open-wsl-simple` — launch a WSL tab **from** Windows Terminal. WSL is a Windows concept; this never loads on Linux. |

---

## Installers

| File | Platform | Purpose |
|------|----------|---------|
| `install.ps1` | Both | **THE installer.** Copies the tree, installs deps via the packages adapter, writes `.powerflow-manifest.json`. |
| `uninstall.ps1` | Both | **Manifest-driven.** Removes only what PowerFlow placed. Never removes a dependency the user already had (`installedByPowerFlow: false`). |
| `install.sh` | Linux | Thin bootstrap: detect distro → install pwsh → hand off to `install.ps1`. Contains **no** install logic. |
| `install-gui.sh` | Linux | Graphical front-end (zenity → kdialog → yad → terminal fallback). Delegates to `install.sh`. |
