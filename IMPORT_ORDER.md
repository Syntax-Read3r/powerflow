# PowerFlow Import Order

The bootloader (`Microsoft.PowerShell_profile.ps1`) sources files in a specific order.
This document explains why each stage loads when it does.

As of v3.0.0 the profile is **platform-aware**: the same file is `$PROFILE` on Windows
and Linux, and it loads a different platform layer on each.

---

## Platform detection (before anything is sourced)

```powershell
$script:PowerFlowOS =
    if     ($PSVersionTable.PSEdition -eq 'Desktop') { 'windows' }   # Windows PowerShell 5.1
    elseif ($IsWindows)                              { 'windows' }   # pwsh 6+ on Windows
    elseif ($IsLinux)                                { 'linux' }
    ...
```

### ⚠️ Why the `PSEdition` check comes FIRST

**`$IsWindows` does not exist in Windows PowerShell 5.1.** It evaluates to `$null`,
which is *falsy*. A naive `if ($IsWindows) {...} elseif ($IsLinux) {...}` would classify
a 5.1 Windows box as **neither** — the platform layer would never load, no adapters
would exist, and every component call would fail.

PowerFlow supports 5.1+ (`install.ps1` declares `#Requires -Version 5.1`, and the README
advertises it). 5.1 is always `Desktop` edition and always Windows, so that check is
**mandatory**, not defensive.

---

## Stage 1 — Settings (`config/PowerFlow.settings.ps1`)

Loads first because it defines the script-scoped variables (`$script:POWERFLOW_VERSION`,
`$script:CHECK_*` flags, DB credentials, `$ProgressPreference`) that every later file may
read. Nothing behaves correctly without these.

## Stage 2 — Platform adapters (`platform/<os>/adapters/*.ps1`)

**Must load before `components/`.** This is the central rule of the architecture.

Components are platform-agnostic: they call `Copy-ToClipboard`, never `Set-Clipboard`.
Those adapter functions must already be defined by the time a component runs. Loading
adapters after components would leave every OS call unresolved.

Adapters are sourced alphabetically; they do not depend on each other, with two
exceptions that resolve naturally in that order:

- `env.ps1` calls `Assert-Admin` (from `elevation.ps1`) to gate System-scope PATH writes.
- `terminal.ps1` calls `Copy-ToClipboard` (from `clipboard.ps1`) for WSL path bridging.

Both callers only invoke those functions at *runtime*, not at load time, so alphabetical
ordering is safe.

Each platform adapter for `proxmox-management`, `container`, `ssh-session` and
`reachability` dot-sources the matching `platform/common/*.ps1` in its caller’s
scope. The Proxmox first-boot installer also packages the management helpers.
The reachability workers import their own copy per runspace. The updater checks
all four families before replacing the installed profile.

The installer and uninstaller load `platform/common/installation-inventory.ps1`
from their own distribution. The update adapter loads the release verification
functions in `install.ps1` on demand. Neither step runs during normal startup.

## Stage 3 — Platform paths (`config/paths.<os>.ps1`)

Configures the shell environment: PATH, the Starship prompt, and Zoxide. Must run after
the adapters (Linux's `paths.linux.ps1` calls `Get-PowerFlowConfigPath` to locate its
PATH fragment) and before any interactive function needs those tools.

Also removes Zoxide's default `z` alias so `components/navigation/nav.ps1` can define its
own `z`.

## Stage 4 — Components (`components/**`)

Load `help/names.ps1` alongside the registry and catalogue. Project names lazily after all registrations. Both apps adapters include `platform/common/storage-folders.ps1` before the storage component is loaded.

Shared domain logic, loaded in dependency order:

1. **core** — `version`, `dependencies`, `recovery`. Loaded early because the startup
   checks at the bottom of the bootloader call them.
2. **shared** — `strings.ps1` (`git/remote.ps1` calls its case converters), then
   `outcome.ps1`, `terminal.ps1` and `educate.ps1` before `flags.ps1`. Next load the core
   `whats-new.ps1` renderer and `powerflow.ps1` dispatcher, then `volumes.ps1`.
   Both platforms import `platform/common/powerflow-update.ps1` through their
   adapters. The standalone installer imports the same helpers from its source tree.

   `volumes.ps1` must precede **both** `navigation` and `system`: `nav setup` asks whether a
   volume could hold a code root, and `storage root` asks the same of every volume, and each
   had grown its own copy of the answer. `shared/` is the only place whose load order lets
   both depend on it forwards — putting it beside `storage` would have worked at runtime,
   because function bodies resolve at call time, while leaving a dependency running backwards
   through this list for whoever next reorders it.
3. **shell and navigation** — load `keys.ps1` for shell settings and `lessons.ps1` before `teach.ps1` and `brothers.ps1`. Navigation follows in the order `roots` → `bookmarks` → `projects` → `nav` → `directory`.
4. **files** — `listing` first (it replaces `ls`, so later files may safely call `ls`),
   then `replacement`, `operations`, `rename`, `clipboard`, `command`. The three handlers share file identity, collision checks and verified publication through the platform file adapters.
5. **git** — `remote.ps1` **before** `commit.ps1`, because `git-a` calls
   `Create-RemoteRepository`. And `version-files.ps1` **before** `release.ps1`, because
   `git-rl` calls `Get-ProjectVersion` to find the project's version file. Load `commit.ps1` before `rollback.ps1` for the shared
   commit-message, staging and push checks. Load `git/command.ps1` after the Git helpers.
6. **github** — after git; `repositories` → `browser` → `review` → `command`.
   Shared authentication/data precedes browser actions, review delegates to that browser,
   and the thin `github` dispatcher loads last. Legacy `gh-l` wrappers use the same flow.
7. **terminal** — after navigation, so `open-nt` reports the correct current directory.
8. **system** — load health, shutdown, storage and preference handlers before `system/pc.ps1`.
9. **containers** — the shared Docker and Podman router follows health. Remaining settings and `system/pc.ps1` load after the Proxmox components.
10. **network** — `server-privacy.ps1` before `servers.ps1`; the router delegates native SSH
    argument construction and authenticated endpoint display to that privacy boundary.
11. **Proxmox views** — load `resource-readings.ps1` after `shared.ps1` and `config.ps1`, before `host.ps1` and `vm-read.ps1`. The shared terminal functions use `Get-PFTerminalCapabilities` from the platform update adapter when loaded. Standalone first-boot jobs include `components/shared/terminal.ps1` and use its plain fallback.

    **Proxmox guest management** — after existing PMX shared, VM and mutation modules, load
    `guest-catalog`, `guest-operations`, `guest-connection`, `guest-change`, `guest-agent` and `guest` before
    `help` and `command`. The Windows and Linux `guest-ssh` adapters load the common transport
    from `platform/common/guest-ssh.ps1`. Saved `srv` helpers resolve at call time.
12. **Proxmox resource pools** — both management adapters load
    `platform/common/proxmox-resource-pools.ps1`, `platform/common/proxmox-metrics.ps1`
    and `platform/common/proxmox-agent.ps1`.
    Load `vm-config` after `vm-read`. Network and membership helpers resolve at call time.
    After `guest`, load `resource-pool-catalog`,
    `resource-pool-model`, `resource-pool-search`, `resource-pool-metrics`,
    `resource-pool-read` and `resource-pool-tree`. The renderer
    receives the in-memory model. Load `console-inventory` and `console` next so they
    can reuse the tree renderer, VM resolver, digest and guest UUID helpers. The
    `proxmox-console` platform adapter performs no discovery at import time.
    Load `id-catalog`, `id-model`, `id-change`, `id-live`,
    `id-read` and then `resource-pool-change`. The platform adapters load
    `platform/common/proxmox-register.ps1` before these modules. Only explicit register
    use or completion reads private data. The tree and help work without a register.
13. **Local ZFS** — load `zfs-model` and `zfs` after the resource pool components.
    The platform loader supplies `proxmox-zfs` and the Linux-only `proxmox-zfs-store`.
    Importing them performs no inspection and creates no records.
    Load `help` and `command` last so offline topics and dispatch share the catalog.

14. **YubiKey** — the platform loader sources `adapters/yubikey.ps1` and its
    shared `platform/common/yubikey-native.ps1` and `yubikey-ssh.ps1` helpers.
    Load `components/yubikey/catalog.ps1`, `setup.ps1`, `ssh.ps1` and `command.ps1`
    after the registry and before the menu. The alias and completion are passive.
    Neither server configuration nor optional software is needed to import them.

## Stage 5 — Windows-only (`windows-only/*.ps1`)

Loaded **only** when `$script:PowerFlowOS -eq 'windows'`.

`wsl.ps1` (`wslo`, `open-ubuntu`, `open-wsl-simple`) launches a WSL tab *from* Windows Terminal.
WSL is a Windows concept and these functions must never exist on Linux — the Linux CI job
explicitly asserts they are absent.

## Stage 6 — Platform bindings (`platform/<os>/bindings.ps1`)

**Optional, Windows only, and it may only ADD names.** It loads after `components/` because
it binds names alongside the ones components have just defined.

- **Windows** — adds `rm` → `del`, `mv` → `mvf`, plus `grep`, `less`, `pwd` and `which`,
  which Windows lacks. Safe here because there is no GNU tool underneath to hide.
- **Linux — there is no bindings file, deliberately.** `components/` claims no coreutil
  name, so there is nothing to unbind. Two CI gates keep it that way, one of which fails
  the release if `platform/linux/bindings.ps1` ever reappears.

### This used to work the other way round, and that was the bug

`components/` once claimed `rm`, `mv`, `cp`, `cat`, `mkdir`, `touch`, and
`platform/linux/bindings.ps1` unpicked them all afterwards. PowerShell resolves
`Alias → Function → Cmdlet → native binary`, so PowerFlow's `rm` *function* beat
`/usr/bin/rm` from the moment components loaded, and only the later undo restored it.

**The shadowing was unconditional and the undo was conditional** — fail-dangerous. Anything
that stopped that file running left a Linux user with a silently substituted `rm`, and the
difference is not cosmetic: PowerFlow's `rm somedir` recursively deletes a tree after one
prompt, while GNU `rm somedir` *refuses* without `-r`. That file's own header recorded the
bug having shipped once already.

The rule is now structural rather than corrective: **never claim the name**. PowerFlow's own
file commands are `del` and `mvf` on every platform, and the GNU clones Windows lacks live in
`windows-only/coreutils.ps1`. Adding names is the only operation, and its worst failure is a
missing convenience on Windows.

## Stage 7 — Help (`components/help/menu.ps1`)

The profile loads `components/help/catalog.ps1` immediately after the registry.
It defines functions only. The first help request expands the loaded providers
and later registrations invalidate the cached list.

Loads last because its static text references every command defined above.

---

## Startup checks

The bootloader dot-sources each file at profile scope and records missing files
or load errors. Only a complete interactive load can claim an upgrade notice.
It rechecks the manifest under an exclusive lock and writes a receipt after
rendering. Scripts, redirected input or output, CI and remote automation leave
the notice unread. An interactive SSH login can display it.

A notice replaces the welcome and defers routine startup checks to the next
launch. An ordinary interactive launch runs the following checks.

```powershell
if ($script:CHECK_PROFILE_UPDATES) { Check-PowerFlowUpdates }
if ($script:CHECK_DEPENDENCIES)    { Initialize-Dependencies }
if ($script:CHECK_UPDATES)         { Check-PowerShellUpdates }
```

Toggle these flags in `config/PowerFlow.settings.ps1` to speed up profile load.

---

## The invariant CI enforces

> **No file under `components/` may call an OS API directly.**

`release-validate.yml` greps for `Set-Clipboard`, `scoop`, `wt`, `WindowsPrincipal`,
`shutdown.exe`, `$env:TEMP`, `winget`, … under `components/` and **fails the release** on
any hit.

A second gate verifies that every adapter function a component calls exists on **both**
platforms. It is **derived, not a hand-kept list**: it computes the contract as the set of
adapter-defined functions that `components/` (and `config/`) actually call, and additionally
fails on any Verb-Noun call that resolves nowhere.

That distinction matters, and it was learned the expensive way. The gate used to match a
hardcoded alternation of ~120 contract names, and it drifted — two container functions
shipped uncovered because a human had to remember to extend it. The release checklist item
guarding it *said in as many words* that the list was manual, and it was still missed.
**A rule that depends on remembering is a rule that eventually fails**, which is why the gate
now derives its own inputs.

One consequence worth knowing before you add an adapter call: **`config/` is scanned exactly
like `components/`**. Calling a Windows-only adapter function from `config/paths.windows.ps1`
makes that name part of the cross-platform contract and fails the release for want of a Linux
twin.

That check is the machine-checkable definition of the architecture. Without it, Windows
could keep working while Linux silently broke — which is exactly how the previous Ubuntu
port rotted.
