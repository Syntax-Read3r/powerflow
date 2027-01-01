# Changelog

All notable changes to PowerFlow will be documented in this file.

## [5.10.3] - Unreleased

### Restore the full machine health report

- `pc status` and `pc-whoami` now finish the report on machines that expose motherboard slot information. You can see the firmware, uptime, power and stability sections after the drive list.
- On Linux, ZFS virtual volumes (`zd` followed by digits) no longer appear as physical SSDs. Separate drives with the same model still get their own rows.

## [5.10.2] - 2026-12-28

### Fix numbered tab switching in Windows Terminal

- `tab go 2` and `open-t 2` now request the second tab directly from Windows Terminal. Numbered navigation no longer depends on an Alt+number shortcut.
- Use numbers 1 through 9 in the most recently active Terminal window. If the launcher is missing or rejects a request, PowerFlow explains what to check. An accepted request cannot confirm that the tab exists or received focus.
- `tab new`, `tab next`, `tab prev` and Linux tmux navigation keep their existing behaviour. On Windows, select the intended tab and close it manually.

## [5.10.1] - 2026-12-27

### Clear command names and reliable repository selection

- Use `pfw help tab` to find five tab actions. `tab new` opens PowerShell here, `tab go 3` selects a target and `exit` leaves the current shell. Invalid numbers are refused. Windows Terminal users must close tabs manually because the target cannot be verified.
- Find tasks under `pc`, `file` or `f`, `here`, `nav bookmark`, `room`, `teach`, `shell` and `terminal`. Existing names remain searchable. New names are available only where free.
- Run Git through `pfw git` or `pgit`. Use `pgit ui status` for the interactive manager. Installed Git aliases take precedence over shorthand. Use native `git` for binary data and redirection.
- Fix GitHub repository and organisation pagination, separate Pages hosting from build availability and reject incomplete or ambiguous picker selections before any action.
- Inspect a folder with `storage d SteamLibrary` or `storage /mnt/data Projects/Builds`. Follow Next and Up without leaving the working directory. Browse installed programs with `storage apps browse`.
- On Windows use `wslo` to request an Ubuntu tab. Use `wslo --shortcut on` to opt in to the typed `wsl open` shortcut where supported.
- Review verified removal with `pfw uninstall`. Installation ownership, confirmation and separate dependency choices still apply.

### Breaking change

`create-next` and `create-n` have been removed. Update scripts that invoke them. PowerFlow leaves existing projects, credentials, templates outside the retired component and `git-next` maintenance intact.

## [5.9.91] - 2026-12-27

### Focused help and clearer command results

Run `pfw update`, review the proposed version and confirm with `y`. Reopen PowerShell and try `pfw help pmx console`, `pfw help git branches` or `pfw new 5.9.91`.

- Find console prerequisites, read-only checks, session examples and safe exit instructions together in `pfw help pmx console`. `pfw -h pmx` links the eleven topics to the complete `pmx help` reference.
- Help completion now uses available commands and literal actions. A misspelt Proxmox topic offers a nearby topic without running it. The finder includes action safeguards.
- Read how many running guests supplied each requested resource measurement. Narrow displays wrap guidance and preserve warnings.
- Explore `pfw -h pfw update`, `edit`, `startup` and `system`. See which actions check status, open an editor or change login behaviour. The update check states when nothing was installed. The startup picker rejects an invalid selection before it can toggle an entry.
- Explore focused guides across containers, servers, YubiKey, machine health, storage, team rooms, Git, GitHub, releases, projects, navigation, files, lessons, shell jobs and terminal controls. Try `pfw help git branches` or `pfw help lesson files`. Help stays offline and examples do not run.
- Docker and Podman help now distinguish supported stores. Human inspect output explains unbound ports while preserving structured output.
- Server, room and storage help skip live lookups. Server information stays hidden if the saved endpoint changes during authentication. Failed connections leave the previous last-seen time alone.
- Room actions separate watcher and scheduler results. Process termination requires a verifiable start time. Disk scans flag inaccessible locations, and crash exports report missing evidence.
- Git distinguishes local commits, pushed changes and incomplete publication. Project setup checks the generated manifest. Background job status reflects the actual state.

## [5.9.6] - 2026-12-26

### Command help, resource trees and pool moves

**Upgrading from v5.9.5?** Run `pfw update`, review the proposed version and confirm with `y`. Reopen PowerShell and try `pfw help` or `pfw new 5.9.6`.

- Browse the compact manual by module, expand it with `pfw help --all` or jump to one action with `pfw -h pmx console`. Quoted topics, `pwsh-h`, `pfw find` and the single `pmx help` reference remain available offline.
- Find editor, keyboard, PATH, font and startup controls under `pfw` or `powerflow`. Existing commands remain available. On Linux, `pfw autostart` checks status and `pfw autostart on` enables PowerShell after Bash login.
- Add disk, memory and CPU readings with `pmx -tsmc` or choose only the columns you need. Guest measurements, missing data and the selected host's own samples are labelled separately. Plain `pmx tree` retains its original read path and JSON schema.
- Preview `pmx pool mv 205 Web/Demo --dry-run`. Both `move` and `mv` can resolve a short pool name and offer to create a missing destination with verified visibility. Review the full path and backup implications. A failed assignment can leave an empty pool for inspection.

## [5.9.5] - 2026-12-26

### Resource readings and terminal views

**Upgrading from v5.9.4?** Run `pfw update`, review the proposed version and confirm with `y`. Open a new PowerShell session and try `pmx status` and `pmx storage list` on a configured connection.

- `pmx status` and `pmx node status` separate memory and root disk usage, reported availability, totals and percentages. Use `pmx storage list` for VM image storage.
- Failed or incomplete inventories show what is unknown. A missing reading can no longer appear as zero, an active storage device, free capacity or a guest with ID 0.
- Node, storage, guest, disk and network views adapt to narrower terminals and keep long identifiers visible. Existing JSON, command names and confirmation rules are preserved.
- The local Proxmox dashboard reuses cluster status. If a console inventory ends early, the remaining guests appear as `Unknown`. A configured socket still requires a guest login check.
- Storage, application and health views label binary sizes in KiB, MiB, GiB, TiB and PiB. Existing size selectors still work. Missing disk space and memory counters stay unknown.

## [5.9.4] - 2026-12-26

### Command discovery and reliability

**Upgrading from v5.9.3?** Run `pfw update`, review the proposed version and confirm with `y`. Open a new PowerShell session and use `pfw new` to replay the update summary offline. Your existing command names still work.

- `pwsh-h` groups listing presets, storage commands and Git shortcuts. Search and `pfw help` completion include short names. An existing `op` command remains available alongside `open-pwd`.
- `back` and `cd-` use session history in PowerShell 7. Linux help includes the existing tmux commands. WSL launchers check the chosen profile and report tab and clipboard failures separately.
- `git-a` and `git-rba` stop when the message picker is cancelled or staging fails. A failed push is diagnosed from that attempt. The branch picker asks separately before deleting from origin. Type `REMOTE` only if you intend to delete the remote branch.
- Proxmox network views skip the guest query when the active agent setting is unclear. CPU and memory changes check locks, identity and configuration again after confirmation.
- Server status checks share bounded TCP and ping probes. Linux shutdown resolves the native application even when running as root. Lesson-only mode remains read-only with extra arguments.
- `unalias` verifies removal, restores a previous function and preserves any function that replaced the alias.
- The installer checks shared adapter files before replacing a profile. Earlier release notes remain available offline.

## [5.9.3] - 2026-12-26

### File, installation and Git safety

**Upgrading from v5.9.2?** Run `pfw update`, review the version and confirm with `y`. Open a new PowerShell session and run `pfw new`. If the installer reports edited files, save your changes before restoring the matching release copies.

- `pf`, `paste-file`, `mvf`, `mv-t` and `rn` check the files you selected, stage replacements and verify the result before retiring an original. Failed transfers explain what remains. A failed held move stays available for retry.
- The rename picker keeps exact filenames, including spaces and brackets. Move rejects conflicting overwrite flags. Clipboard errors are reported separately from a successful command.
- `create-next` generates empty local environment templates, ignores private files and references CI secrets. Existing projects stay unchanged. See [setup and recovery](https://github.com/Syntax-Read3r/powerflow/blob/v5.9.3/docs/installation-safety.md).
- Updates check the selected version, archive size, SHA-256 and layout before running the bundled installer. Installation and removal check file ownership, preserve edits and record recoverable changes. Recovery option 5 opens a clean shell.
- `git-f` previews the exact cleanup and protects ignored files and lockfiles by default. `git-next` now requires an existing lockfile and uses `npm ci`. `git-cm` verifies the selected local branch. `git-pick` copies the chosen commit hash.

## [5.9.2] - 2026-12-25

### Short commands and What’s new

**Upgrading from v5.9.1?** Run `powerflow-update`, enter `y` and open a new
PowerShell session after installation. Type `pfw` to see your new shortcuts.

- Run `pfw` for a quick overview, `pfw check` for a read-only release check
  and `pfw update` to review and install a release. Both `pfw` and `powerflow`
  accept `update`, `-u` and `--update`. Existing commands keep their names,
  including `pf` for pasting files and `powerflow-update` for older shells.
- The first successful interactive launch after an upgrade shows up to six
  commands. `pfw new` replays the complete upgrade offline, including skipped
  releases. `pfw new 5.9.1` reads just the console release. History starts
  at v5.9.0. Linux-only examples include host and privilege requirements.
- Use `pfw version`, `pfw status`, `pfw help`, `pfw find`, `pfw reminders`
  and `pfw recovery` to reach familiar tools. `pwsh-help pfw` lists shortcuts.
- Manual updates accept yes or no and default to cancellation. Invalid answers
  reprompt. Explicit false values, repeated flags and extra arguments cannot
  approve installation. Recovery option 8 checks availability only.
- The installer checks the selected release against the downloaded tree and
  verifies the installed version. The updater reports incomplete installations
  and advises when to open a new shell. Automated and redirected sessions
  leave the notice unread.

## [5.9.1] - 2026-12-25

### Proxmox VM console access

- From an existing root session on the owning Proxmox node, use `pmx console` to
  pick a running VM, `pmx console 102` to open by ID, or `pmx console lab-web`
  to open by full name. PowerFlow rechecks the VM and current port before opening
  the native terminal. The guest handles authentication. Sign out of your own
  session before pressing Ctrl+O.
- Use `pmx console --check` to see configured, pending, missing and unknown serial
  sockets, including scheduled replacements and removals. A configured socket alone
  cannot confirm a login prompt. The check includes stopped VMs and templates.
  Pending-only sockets stay unavailable until the VM restarts.
- Read both configuration states in one request per guest with up to three simultaneous
  local reads. The check never starts a VM, opens a console or changes a setting.
- Find all four forms and recovery guidance on the single `pmx help` page.

## [5.9.0] - 2026-12-20

### Plan VMIDs offline and compare them with Proxmox

- Start with `pmx id add` to record a range, server, template or hold. Look up a number,
  interval or project to see assigned, planned and held IDs alongside gaps.
- Keep separate private registers for different environments. Preview edits, export a
  private JSON backup and review a restore before replacing local records.
- Add `--live` to compare recorded details with a verified Proxmox environment.
  `pmx id next <project>` checks a candidate against current inventory and allocation
  policy. It makes no reservation. Check retained backups before reusing a number.
  Live checks require a trusted target and a verified Proxmox `cluster-id`. Offline
  planning works without either.
- `pmx tree` now connects child pools and guests, aligns power states and counts
  templates separately. Use `--explain` for raw states, owners and branch counts.
  Existing schema v1 JSON and pool list and status views stay compatible.
- `pmx help` includes all 14 register forms and the tree options on one offline page.

See the [register walkthrough](https://github.com/Syntax-Read3r/powerflow/blob/v5.9.0/docs/proxmox.md#private-vmid-register),
[tree example](https://github.com/Syntax-Read3r/powerflow/blob/v5.9.0/docs/proxmox-resource-pools.md#reading-the-tree)
and [verification results](https://github.com/Syntax-Read3r/powerflow/blob/v5.9.0/docs/plan/v5.9.0/verification.md).

## [5.8.0] - 2026-12-20

### Set up a YubiKey on Windows or Linux

Start with `yubi setup` in PowerShell 7.4 or newer. PowerFlow checks YubiKey
Manager CLI, asks before installing it and offers to set a first FIDO PIN
through Yubico’s own prompts. Existing PINs stay in place.

- Open `yubi` or `yubikey` for the complete reference. All eight actions appear
  together in `pwsh-help` and are searchable with `pwsh-h -a`.
- Use `yubi list` and `yubi status` to identify the connected key and check its
  firmware and PIN state. Use `yubi pin` to set or change a known PIN.
- Use `yubi ssh` to check an existing pair or create a hardware-backed SSH key.
  Choose a local handle or a resident credential, then test signing on this
  computer. Server access stays unchanged and untested.

**Before resetting**, review `yubi reset --dry-run` and check your account
recovery options. A reset invalidates FIDO sign-ins, including hardware-backed
SSH. Guided reset requires a supported USB key and YubiKey Manager CLI 5.9.2.

See the [YubiKey guide](https://github.com/Syntax-Read3r/powerflow/blob/v5.8.0/docs/yubikey.md)
and [verification results](https://github.com/Syntax-Read3r/powerflow/blob/v5.8.0/docs/plan/v5.8.0/verification.md).
Device operations and SSH signing were simulated. Physical hardware remains unverified.

## [5.7.0] - 2026-12-20

### Clone and start a Proxmox VM with one confirmation

Use `--start` with any `pmx vm clone` form to start the newly verified VM.
Clones stay stopped by default. Neither option changes host autostart.

```powershell
pmx vm clone 900 lab-web --pool Web/Demo --start --dry-run --show-native
```

- Review placement, hardware and power together. PowerFlow verifies the
  owner, UUID, configuration and requested pool before starting the clone.
- Conflicting target IDs are rejected. `--grow-by` now selects an eligible
  disk, checks available capacity and sends the correct size increase.
- Terminal and JSON output separate clone, power and guest outcomes. If a
  reply is lost, PowerFlow checks the VM without repeating the write.

### Experimental Debian first-boot setup

`--first-boot-setup` registers a one-time job on the stopped clone. Combine
it with `--start` to wait for hostname and Ed25519 host key verification.
Use `pmx vm first-boot status <vmid>` after reconnecting. A pending job can
be cancelled with confirmation.

Setup requires a [separate administrator installation on the owning node](https://github.com/Syntax-Read3r/powerflow/blob/v5.7.0/docs/proxmox.md#start-a-clone-and-verify-first-boot).
The [offline tests](https://github.com/Syntax-Read3r/powerflow/blob/v5.7.0/docs/plan/v5.7.0/verification.md)
used simulated Proxmox operations. A live deployment and second boot remain
unverified. Test on a disposable lab VM before using this feature on a workload.

## [5.6.0] - 2026-12-20

### Proxmox VM configuration, cloning and Debian setup

- `pmx vm config` shows CPU layout, memory, startup, boot devices, networking,
  storage and resource pool membership. It includes pending edits by default.
  Use `--current` to exclude them or `pmx vm show` for the brief summary.
- `pmx vm clone` accepts `--pool` on all three forms. It keeps source storage,
  creates one full clone and checks direct membership before further changes.
  Uncertain replies trigger inspection without automatic retries.
- `pmx guest <vm> ssh fingerprint --via agent` reads the public Ed25519 fingerprint.
  `pmx guest <vm> hostname sync --via agent --dry-run` previews Debian setup
  before SSH. Confirmed changes back up both files and check the result.
  Bare sync still requires a verified guest SSH association.

### Compatibility

- `pmx help` and inline help flags now display one complete offline reference.
  Help subgroups are retired. Operational shortcuts and pickers remain available.
- VM config, show and status JSON filter sensitive fields and nested options.
  See the [operator guide](https://github.com/Syntax-Read3r/powerflow/blob/v5.6.0/docs/proxmox.md) for output fields and examples.

The [guest setup guide](https://github.com/Syntax-Read3r/powerflow/blob/v5.6.0/docs/proxmox-guest.md)
explains permissions, preview, recovery and host key checks. Testing used
simulated Proxmox and guest responses. No live VM or storage operations were performed.

## [5.5.0] - 2026-12-20

### Local ZFS mirror planning

PowerFlow can now preview adding two-disk mirrors to a healthy ZFS mirror pool.
Start with `pmx help zfs`. Run the storage commands in PowerShell on the Proxmox node.

- `pmx zfs status <pool>` shows the mirror tree, error counters, last recorded scan and pool capacity.
- `pmx zfs candidates <pool>` lists physical disks and explains why a disk is blocked.
- `pmx zfs plan <pool>` lets you choose both disks in each pair. Save a protected local plan after the native preview matches the complete proposed layout.
- `pmx zfs verify <plan-id>` checks the original partitions, new partners, health and capacity, even after the 15-minute approval window expires.

**Live additions are disabled.** `pmx zfs apply <plan-id>` reviews the saved change without adding disks.
Planning, review and verification require local root. Tests used simulated ZFS responses.
Live changes still require validation on a disposable Proxmox node.

[Operator guide](https://github.com/Syntax-Read3r/powerflow/blob/v5.5.0/docs/proxmox.md#local-zfs-mirrors) · [Example session](https://github.com/Syntax-Read3r/powerflow/blob/v5.5.0/docs/plan/v5.5.0/verification-output.txt) · [Verification report](https://github.com/Syntax-Read3r/powerflow/blob/v5.5.0/docs/plan/v5.5.0/verification.md)

## [5.4.0] - 2026-12-20

### Proxmox resource pools and VM startup

Run `pmx tree` to see the pools and guests already in your cluster. Empty groups stay visible,
and each guest appears once with its VMID, owner node, kind and current power state.
Use `pmx pool list` for full paths or `pmx pool status Web` to compare direct members with the entire branch.

### Preview a change

- `pmx pool create Web/Reports --dry-run` previews one empty pool under an existing parent.
- `pmx pool move 205 Web/Demo --dry-run` previews the assignment or transfer of one QEMU VM
  or template. Review inherited permissions and pool-based backup selection before confirming.

Replace the sample names and IDs with your own. Remove `--dry-run` to request confirmation.
PowerFlow rechecks the plan, submits at most one change and reads the result back. Uncertain
membership blocks changes. LXC containers remain read-only. The existing `pmx pools` command
continues to show storage and ZFS.

### Check the next boot

`pmx vm autostart 102 --explain` shows the VM's start-at-boot setting, start order, delay,
shutdown timeout, high availability and owning host's startup service. Omit the VM to use the picker.
This check is read-only.

Windows and Linux tests used simulated Proxmox responses. Live cluster and boot behaviour remain
unverified. See the [operator guide](https://github.com/Syntax-Read3r/powerflow/blob/v5.4.0/docs/proxmox-resource-pools.md)
and [sample output](https://github.com/Syntax-Read3r/powerflow/blob/v5.4.0/docs/plan/v5.4.0/verification-help.txt).

## [5.3.0] - 2026-12-19

### Manage Debian 13 guests from PowerFlow

Use `pmx guest <vm> <action>` on Windows or Linux to manage a Debian guest by VM name or ID.
Start with `pmx help guest` and `pmx guest <vm> access`.

- **Check names after cloning.** Compare the Proxmox display name with the Debian hostname
  using `pmx guest --all hostname check`. Preview a fix for one guest with
  `pmx guest <vm> hostname sync --dry-run`. Use `pmx vm rename` to change the Proxmox label separately.
- **Diagnose Docker port problems.** `pmx guest <vm> docker diagnose <container>` compares
  configured ports with active bindings, even when the container reports healthy.
- **Manage everyday tasks.** Inspect health, networking, storage and logs. Control systemd
  services and Docker containers, manage local accounts, and preview Debian package upgrades.

### Access and safeguards

Guest SSH uses a separately verified `srv` alias. Changes require confirmation and revalidation.
PowerFlow reports when it cannot verify the result. Six read operations also support explicit
`--via agent`. Existing guest inventory commands remain available, and the `guest` shortcut
is enabled only when the name is free.

**Validation scope.** Windows and Linux tests used simulated guest operations. Live Debian 13
authentication, privileged changes and recovery remain unverified. Review the
[guest setup guide](https://github.com/Syntax-Read3r/powerflow/blob/v5.3.0/docs/proxmox-guest.md)
and try changes on a disposable VM first.

## [5.2.1] - 2026-12-11

### Fixed

- `pmx vm clone <template> <name>` accepts a template name or VMID and previews a full clone
  on the source disks’ storage. The shorthand honors an explicit `--vmid` when supplied.
  After confirmation, changing free space is safe as long as each pool can still fit the clone.
  PowerFlow rechecks the target availability, template configuration, and disk placement and size.
- `pmx vm start` and `pmx vm shutdown` verify power state directly on the VM’s node. If the
  state takes time to change, PowerFlow retries the read and reports when the result is still
  unconfirmed.
- `pmx storage list` displays available capacity on large pools without integer overflow.
- Confirmation previews skip empty warning lines.

## [5.2.0] - 2026-10-14

### Added

- `release` command family: `release` prepares the version/commit/tag/push workflow,
  `release setup` confirms a target before delivering `docs/release-help.md`, and
  `release help` / `--help` / `-h` show read-only usage. The old `git-rl` and `git-release`
  commands retain their setup flags with once-per-session migration hints; old generated
  guide names remain recognized. Release commands have their own `pwsh-h` chapter.
- `github` command family: browse and clone repositories, browse organizations, inspect token
  sources, and show executable help. `gh` remains the GitHub CLI; the existing `gh-l` commands
  remain compatibility wrappers with a once-per-session migration hint.
- `github 50 --oldest` sorts by oldest last push before limiting results. `github stale`
  reviews all accessible owned repositories with optional `--older-than 180d|6m|1y` and
  `--pages` filters. Unknown push dates remain explicitly unknown; age is not a redundancy verdict.
- GitHub Pages evidence for account sites, project sites, and custom domains: site URL, build
  status, and source when available. Failed metadata requests retain known Pages-enabled
  state. Review offers inspect/open/copy/clone actions without deletion or archiving.
- Readable reports without fzf or with redirected output, explicit incomplete-list reporting,
  stable repository-ID selection, and mocked GitHub regressions in release validation.

### Changed

- Release helpers now use `Invoke-PFRelease`, `Show-PFReleaseSetup`, `Get-PFReleaseDocs`,
  and `Write-PFReleaseGuide`. Documentation uses the release family; installed runtime
  document paths remain compatible. A successful tag push reports preparation, with
  publication confirmed separately through CI/CD.
- Shared GitHub fetching, sorting, and Pages enrichment replace duplicate browser logic.
  Review avoids per-repository commit-count requests. Credential storage calls now use matching
  platform adapters; Windows retains the existing saved-token key and Linux supports session tokens.

## [5.1.0] - 2026-08-19

### Added

- 🗄️ **`storage root` — which drive could hold what grows, and what is still on the system
  one.** Read-only: it reports and points, and moves nothing.

  Every volume is annotated with whether it could hold a development tree and **why not**,
  because a drive silently missing from a list is a puzzle while a drive labelled
  "removable disk" is an answer.

  **Drive type is not a safety signal.** Windows reports a USB-attached external as
  `DriveType='Fixed'` — measured on a WD My Passport showing 481 GB free and `IsSystem`
  false, indistinguishable from an ideal second drive to any check based on `IsSystem`
  alone. Eligibility joins against the *disk's* bus instead. Writability is **probed** with
  a create-and-delete, never inferred: a mount can be read-only, or owned by another user,
  while its permission bits look perfectly fine.

  A second section lists what is still on the system drive and the variable that would move
  each one — or "needs a link" where the tool offers none, which is the difference between
  a report and a to-do nobody can action. **A junctioned path is not a straggler:** it still
  exists and still measures full size through the link, so a naive scan reports finished
  work as outstanding.

- ⏱️ **A shared human time-range grammar.** `t@00:40 to 00:50` resolved to two exact local
  instants, or refused with a message you can act on. Shared because PF-FEAT-004 wants it on
  `pman events` and PF-FEAT-005 on `pman logs`.

  Three rules, each a refusal to guess. It **never rolls past midnight silently** —
  `yd@00:40 00:30` looks like a forty-minute window and is ten minutes backwards, so it is
  refused with the two-day spelling printed. It **never guesses between 05/03 and 03/05** —
  a slash date is read in the culture's order and flagged so the caller echoes the reading.
  And **the offset belongs to the date, not to now**: resolving yesterday with today's UTC
  offset is an hour wrong across a DST change, twice a year, in exactly the window someone
  is reading events to work out what happened.

- 📁 **`POWERFLOW_DATA_HOME` — nav's state follows where you keep data.** Bookmarks, search
  roots and anchors move together, or stay under `$HOME` if you have configured nothing.
  Splitting one command's state across two locations is the sprawl this exists to end.
- 🧭 **`nav setup` — find the drive your code is actually on, name it, and search it.**
  nav's default roots are `~/Code` on Windows and `~` on Linux, and both sit on the
  **system** drive. Anyone who keeps their work on a second disk therefore got a nav that
  found none of their projects, with nothing on screen to explain why. Measured on the
  machine this was written for: the search roots were the home directory and one folder
  inside it, while every repository lived on another drive entirely.

  `nav setup` picks the directory, names it, and then **separately** offers to make it what
  a bare `nav` searches. The separation is the point — an anchor only ever buys you
  `nav -pro <name>`, and the complaint was that plain `nav <name>` found nothing, so doing
  one without the other is the half-fix that leaves the original problem standing.

  Second-drive detection reuses `Get-StorageVolume`'s existing `IsSystem` flag rather than
  adding a second way to enumerate disks. On Linux a volume is a mount, so `/boot`,
  `/snap`, `/var/…` and friends are skipped — they are machinery, and offering them would
  bury the one mount that matters. On a single-drive machine the command still runs and
  still names what you have, which was an explicit requirement.

  It never prompts on a redirected stdin: `nav setup <path> [name] [more names]` is the
  non-interactive route, and the bare form says so rather than reading EOF and answering
  itself.

- 🏷️ **One anchor can answer to several names.** The built-ins always could — `-pictures`
  and `-pics` reach the same place — but a user's own anchor held exactly one name, so
  wanting both `-projects` and `-pro` meant saving the directory twice and then seeing two
  unrelated rows in `nav anchors` for one folder.

  ```powershell
  nav --anchor D:\Projects pro          # -projects  and  -pro
  nav --anchor D:\DevTools devt devtool # -devtools, -devt  and  -devtool
  nav anchors rm devt                   # removes the anchor by any of its spellings
  ```

  **The folder names itself.** `nav --anchor D:\Projects` needs no second argument, because
  the directory's own name is the word anyone would have reached for; anything you supply
  is an *additional* spelling rather than a replacement. Where the folder's name is already
  a built-in, your word becomes the canonical one instead.

  The anchors file gained a richer shape and **still reads the old flat one**, so nothing
  has to be migrated — a migration that runs at profile load is a startup failure mode
  nobody asked for.

- ⌨️ **Word navigation and selection keys work on Linux, and `pwsh-keys` shows what is
  bound (PF-UX-003 b2).** Reported as `Ctrl+Left`, `Ctrl+Del` and `Ctrl+Shift+Arrow` not
  behaving like a text editor.

  **The investigation mattered more than the fix.** PowerFlow binds exactly two chords
  (`!` and `$`) and never sets `EditMode`, so it was not breaking anything — and on Windows
  every chord in the report was *already bound*. The real gap is **Emacs mode, the default
  on Linux**, where word navigation, word deletion and word selection are unbound outright:

  ```
    chord              EditMode Windows     EditMode Emacs (the Linux default)
    Ctrl+Left          BackwardWord         UNBOUND
    Ctrl+Right         NextWord             UNBOUND
    Ctrl+Del           KillWord             UNBOUND
    Shift+Ctrl+Left    SelectBackwardWord   UNBOUND
    Shift+Ctrl+Right   SelectNextWord       UNBOUND
  ```

  PowerFlow now fills those in **additively**: a chord already bound to something else is
  left exactly as it is, because it may well be deliberate. On Linux that means five chords
  gained, and `Ctrl+Backspace` — which Emacs binds to delete a *character* — reported rather
  than quietly replaced. `pwsh-keys --rebind` takes those over, and only because it was
  typed.

  `pwsh-keys` shows every editing chord, what it does, and **who bound it** (default /
  PowerFlow / other / unbound). It also names the half PowerFlow cannot fix: if a chord is
  bound and still does nothing, the terminal never sent it — some terminals and layouts emit
  no distinct sequence for a modified arrow, and no remap here can change that. That is
  exactly the "risky global remap" the item warned against installing blind.

  One trap worth recording: **PSReadLine normalises modifier order when it reports a
  binding.** Write `Ctrl+Shift+LeftArrow` and it comes back as `Shift+Ctrl+LeftArrow`, so a
  raw-string lookup calls an already-bound chord "unbound" — and then binds it a second time
  under the other spelling. This produced a wrong "2 chords unbound" claim on Windows before
  it was caught; every lookup now goes through one normaliser.

- 📜 **`pman logs` you can actually read, and `pman inspect` without Go templates
  (PF-FEAT-005 b2).** The native sequence being replaced is four questions behind several
  flags and three template property paths:

  ```bash
  podman logs --tail 30 --timestamps web-test
  podman inspect web-test --format 'Exit={{.State.ExitCode}} Finished={{.State.FinishedAt}}'
  podman inspect web-test --format 'StopSignal={{.Config.StopSignal}}'
  ```

  `pman logs web-test` now defaults to **timestamps on, 30 lines, tidied**, and ends with a
  lifecycle footer so the last log lines can be correlated with how the container ended
  without a second command:

  ```
    10:48:47  nginx 1.31.3 starting
    10:48:47  worker processes started   · x5
    10:48:47  GET / HTTP/1.1 200
    10:48:47  ERROR /favicon.ico missing 404
    10:48:47  ERROR /favicon.ico missing 404
    10:48:47  SIGTERM received

    ────────────────────────────────────────────
    Container     web-test
    State         exited
    Exit          0 · clean
    Finished      10:48:47
    Stop signal   SIGTERM  (configured)
  ```

  **"Tidied" is deliberately weak.** Runs of *identical, adjacent* lines collapse to one row
  with a count — nothing is reordered, nothing unique is dropped, and nothing collapses
  across a gap. Shape-matching ("these two nginx worker lines are the same *kind* of line")
  was rejected: it means deciding two **different** messages are equivalent, and the first
  time that is wrong it hides the line someone was reading the log to find. Note the two
  identical `ERROR` lines above, which stayed two lines.

  **The never-collapse list**, however often a line repeats: errors, warnings, fatals,
  panics, exceptions and stack frames, OOM kills, authentication and permission failures,
  non-zero exits, signals, HTTP request lines, and 4xx/5xx statuses. Writing the test for
  that list found two real holes in it — `(exception)` never matched
  `NullPointerException` (no word boundary inside CamelCase), and the exit pattern did not
  allow *"exited **with** code 137"*.

  Escape hatches: `--raw` prints exactly what the engine printed, `-a` reads all history,
  `--tail 100` or the positional `pman logs web-test 100` sets the depth. Not `-n` — podman's
  own `logs -n` means `--names`, so borrowing it would build a habit that silently means
  something else natively. **`-f` streams untouched**: timing and order are the evidence
  while tailing, and a grouping pass cannot group what has not arrived without holding lines
  back. The final state prints after the stream ends.

  `pman inspect <name>` (or `pman show`) renders image, state, exit verdict, start/finish,
  error, stop signal and ports; `--json` keeps the structured form. Two claims it refuses to
  make: the stop signal is labelled **`(configured)`** — podman does not report which signal
  actually stopped the container, so anything stronger invents a causal link out of a default
  — and `0 · clean` only appears once the container has *finished*, because a running
  container also has exit code 0 and calling that a clean exit describes something that has
  not happened yet.

  The human time-range grammar (`t@12:35`, `yd@23:50`) is **not** here. The item asks for it
  to be the *shared* podman time parser rather than an event-specific one, and that parser
  arrives with PF-FEAT-004 — writing a second copy now is the exact duplication the item
  warns against.

- 🌐 **`pmx net status` — which VMs can I actually get into, in one table (PF-FEAT-008 b2).**
  The question is asked constantly on a Proxmox box and answering it by hand is `qm list`,
  then `qm guest cmd <vmid> network-get-interfaces` once per VM, then an ssh attempt per
  address.

  ```
    VMID   NAME                   VM        AGENT              ADDRESS              SSH
    100    debian13-base          stopped   stopped            —                    stopped
    101    debian13-lab           running   available          192.168.1.111        ready
    102    docker-host            running   available          192.168.1.112  +2    ready
    104    no-agent-vm            running   not-responding     —                    agent-unavailable
    105    silent-vm              running   available          —                    no-address
    900    debian13-base-v2       running   available          192.168.1.120        closed
  ```

  `pmx net <vm> status` drills into one VM and lists every interface, with the primary
  candidate marked. `pmx network` is the same command; `-a`/`--all` is accepted, though bare
  `pmx net status` already means the fleet — nobody should need a flag for the obvious answer.

  **Three things it deliberately does not do:**

  - **It never flattens a failure.** `stopped`, `agent-unavailable`, `no-address` and
    `closed` are four different answers with four different fixes — start the VM, start the
    agent, look inside the guest, look at sshd. Collapsing them into "failed" sends someone
    to debug the wrong layer, and the item called that out by name.
  - **It never scans.** No ARP, no DNS guessing, no DHCP leases, no ping sweep, no port scan
    across the subnet. It probes exactly the addresses the guest agent reported and nothing
    else; if PMX does not know an address the answer is `no-address` and that is the end of
    it. A test stands in for the prober and asserts *what was probed*, so this is verified
    rather than promised.
  - **`ready` does not overclaim.** It means the TCP connection to the port succeeded — not
    that the host key was trusted, credentials were accepted, or a login would work. The
    human view says so under the table and the `--json` payload carries it as a field, so a
    consumer cannot read `ssh: ready` as "authentication would succeed".

  It reuses what already existed rather than growing a parallel copy: guest-interface parsing
  and the primary-address choice come from the existing PMX network layer, and the TCP probe
  is `srv`'s. That last one meant extracting `Get-PFHostReachability` — `srv` had the parallel
  probe inlined (a `ForEach-Object -Parallel` runspace cannot see local functions), and a
  third copy of a socket timeout is a third place for the timeout to be wrong. `--no-probe`
  renders the whole table with no connections at all.

- 🔎 **`pmx list`, `pmx status`, and a typo that tells you what you meant (PF-UX-001 b2).**
  `qm list` muscle memory reaches for `pmx list`, which answered *"Unknown pmx command
  'list'"*. Both new spellings call the **same function** as their canonical form —
  `pmx list` ≡ `pmx vm list`, `pmx status` ≡ `pmx node status` — so they are another door
  into one view rather than a second view that can drift from it.

  And a mistyped command now says what it probably was:

  ```
  ❌ Unknown pmx command 'lis'.
     Did you mean:
       pmx list
  ```

  **It never runs the suggestion.** There is no *"did you mean … [Y/n]"*, which is exactly
  what makes a near-miss on a destructive word safe: printing is all it can do.

  The suggestions are read from the help catalogue rather than a second hand-kept list,
  because a suggestion is a promise that the thing suggested exists — sending someone to
  type a command that does not run teaches them to distrust the tool instead of the typo.
  A test cross-checks every suggestible route against the router and fails the build if one
  is a phantom. It is also deliberately stingy: a prefix ranks first, otherwise the edit
  distance must be small *relative to the word* (a flat threshold of 2 makes `vm` and `ip`
  look like near-misses for half the catalogue), at most three are offered, one letter is
  not treated as a prefix, and `pmx zzzz` gets no guess at all — just `Run: pmx help`, as
  before. A guess offered with no confidence is noise wearing the costume of help.

  `pmx list --help`, `pmx status --help`, `pmx start --help` and `pmx shutdown --help` now
  work too: those four were real routes the catalogue had never been told about.


- 🖥️ **`pc-name web-prod` — rename the machine without breaking `sudo` (PF-FEAT-005).**
  The read-only `pc-whoami` finally gets its one mutating sibling. It replaces:

  ```
  sudo hostnamectl set-hostname web-prod
  sudo nano /etc/hosts
  ```

  **The second line is the whole feature.** Setting the hostname alone leaves `/etc/hosts`
  naming the *old* host, and the next `sudo` prints `unable to resolve host web-prod: Name or
  service not known`. It still works — sudo falls back after a timeout — which is exactly why
  it goes unfixed: the cost shows up as every elevated command being a bit slower, not as an
  error anyone traces back to a rename they did last week.

  Because it mutates, it is guarded the whole way: validate, preview **both** edits, confirm,
  back up, apply, then *verify* the new name resolves rather than assuming it.

  ```
    🖥️  RENAME HOST
    ────────────────────────────────────────────
    Current       old-box
    New           web-prod

    /etc/hosts  (line 2)
      127.0.1.1	old-box.example.lan old-box
            ↓
      127.0.1.1	web-prod.example.lan web-prod
  ```

  Details that are decisions, not defaults:

  - **Only the line naming this host is rewritten.** `/etc/hosts` routinely holds an
    operator's own static entries for other machines; a rename has no business touching them.
    A commented-out line is not an entry, and a host with no `127.0.1.1` line is simply told
    there is nothing to sync — rather than having one invented for it.
  - **A domain suffix survives.** `old-box.example.lan` becomes `web-prod.example.lan`, not
    `web-prod`.
  - **The file is backed up before it is touched**, and the backup path is printed.
  - **A partial change is reported as a partial change.** If the rename succeeds and the hosts
    edit fails, it says the hostname *is* now the new one and hands over the exact command to
    finish. Reporting a flat failure would send someone hunting for a rename that has already
    happened.
  - **Underscores are refused with the reason.** `web_prod` is legal in a Windows NetBIOS name
    and illegal in DNS, so the message says *underscore*, not *invalid*.
  - **A redirected stdin is never read as consent** — in a script it refuses and names
    `--force` instead of taking EOF for a yes.
  - **No systemd required.** Alpine and Arch-without-systemd are both in the Linux CI matrix
    and have no `hostnamectl`; there it sets the running name and `/etc/hostname` — doing only
    the first is the same class of half-change this feature exists to avoid.
  - **Windows renames and says so honestly:** `Rename-Computer`, reported as taking effect on
    restart. There is no `/etc/hosts` analogue to sync, so that half is absent rather than
    faked.

  `pc-name --educate` explains what a hostname, `/etc/hosts` and `127.0.1.1` each are.
  Covered by `tests/linux/hostname-rename.ps1` — which really renames a container, verifies
  resolution, and puts the machine back.

- 🔐 **`ls --perms` — a permission view, not another `ls -l` (PF-FEAT-002).** GNU's long
  listing already works; a second copy would earn nothing. This answers a different question —
  *who can do what to these files* — by putting the mode first in both notations and saying
  nothing else:

  ```
    PERM        MODE  NAME
    drwxr-xr-x  755   scripts/
    -rwxrwxrwx  777   deploy.sh   ⚠ world-writable
    -rw-------  600   wg-home.conf
  ```

  The ⚠ is marked **only** where it is earned — world-writable, setuid, setgid. Marking
  everything unusual would train the reader to ignore the column; the point is that a mark
  here is worth stopping for. Three commands now sit on permissions without overlapping:
  `ls -l` (GNU long listing), `ls --perms` (just the modes), `perms <path>` (one file,
  explained in full).

- 🔐 **`rn <file> --chmod 600` — rename and set the mode as one step (PF-FEAT-001).** The mode
  is applied to the **new** path; using the old one would chmod a file that no longer exists,
  and silently, since chmod on a missing path is an error nobody reads.

  **A failed chmod does not roll the rename back.** The rename is what was asked for and it
  worked; undoing a completed action because a second one failed destroys work. It reports the
  partial success and hands over the exact command:

  ```
  ❌ Renamed, but could not set permissions to 600
     chmod reported success but the mode is 755, not 600 — this filesystem may be
     mounted with fixed permissions

     Run:
       chmod 600 '/mnt/share/wg-home.conf'
  ```

  That case is real rather than defensive: on a filesystem mounted with fixed permissions
  (vfat, ntfs-3g, many network mounts) **chmod exits 0 and changes nothing**. So the new
  `Set-FileMode` adapter reads the mode back and compares it numerically — telling someone
  their key file is 600 when it is world-readable is the one direction a permissions command
  must never be wrong in.

  **Windows refuses rather than translating.** NTFS ACLs are a different model, and the
  plausible mappings are dangerous in the direction that matters: "600" read as "remove Users"
  leaves Administrators and SYSTEM with full control, so someone who ran it on a private key
  would believe it was locked down. Both commands say what Windows actually uses instead.

- 🖥️ **`pc-whoami --system` — who and what this machine is (PF-FEAT-004).** Replaces
  `hostname` + `hostnamectl`, and answers the question a `pc-whoami` on an unfamiliar box is
  really asking: **where am I, and is this thing real?**

  ```
  🖥️  DEBIAN13-BASE
  ──────────────────────────────────────────────────────────────
     Hostname        debian13-base
     OS              Debian GNU/Linux 13 (trixie)
     Kernel          Linux 6.12.94+deb13-amd64
     Architecture    x86_64
     Virtualization  kvm
  ```

  `hostnamectl` is deliberately **not** used: it needs systemd, is absent from container
  images, and prints a localised label/value block that would have to be scraped. Reading the
  files it reads (`/etc/os-release`, `/proc/sys/kernel/*`, `/sys/class/dmi/id`) is more
  portable and needs no root. Virtualization prefers `systemd-detect-virt` where present and
  falls back to the DMI vendor/product strings, and a **container is reported as distinct from
  a VM** — which is usually the actual question.

  **`pc-whoami --storage` delegates to `storage report`** rather than reimplementing it. The
  report asked for a storage half here; `storage report` already renders volumes, memory, swap
  and layout from the same adapters, and a second implementation would be two things to keep in
  step — with this one, the less-used route, drifting first.

- 🎓 **`--educate` now works on every command, not just hand-parsed ones.** It is
  cross-cutting, so no command declares it as a parameter — which meant every `param()`-based
  command rejected it as an unknown option. `Invoke-PFParamCommand` now strips it centrally,
  records the request, and lets the **view** choose which topic to print: a command like
  `pc-whoami` has several views and each wants a different explanation. The flag is cleared in
  a `finally`, because a leaked one would make the *next* command print a lesson nobody asked
  for — and that would be blamed on the innocent command.

  The footer also learned to omit what is not on screen. `Write-PFEducation -Only` filters to
  the rows actually rendered, so a container — which exposes no DMI, and therefore no Firmware
  row — no longer gets a lesson about firmware. A reader who cannot find the thing being
  explained learns to distrust the whole footer.

- 🗄️ **`storage report` — one read-only view instead of five commands.** The sequence an admin
  runs on a fresh box to answer a single question ("how is this laid out, and is anything under
  pressure?") was:

  ```bash
  lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINTS
  sudo fdisk -l /dev/sda
  swapon --show
  free -h
  cat /etc/fstab
  ```

  `storage report` is all of it: mounted volumes fullest-first, RAM with cache called out,
  swap (or the pagefile on Windows) with each area listed, and the physical disk/partition
  layout. **It needs no sudo** — everything comes from `/proc` and `lsblk --json` on Linux and
  from CIM on Windows, which is deliberate: a diagnostic that asks for a password is one people
  stop running.

  It is not a wrapper that shells out to those five. Each section is built from the adapter
  contract (`Get-StorageMemory`, `Get-StorageLayout`, `Get-StorageVolume`), so the same view
  renders on both platforms and neither `procps` nor `lsblk` needs to be installed for the rest
  to work — a missing tool degrades that section and says why, rather than failing the command.

  Cache gets its own line because it is the most misread number on the screen: it looks like
  consumed memory and is handed straight back the moment anything asks for it.

- 🎓 **`--educate` — a plain-English footer explaining what you are looking at.** Modelled on a
  walkthrough the owner wrote for `ss -tulpn`: an analogy first, so there is somewhere to put
  the facts, then one line per element actually on screen.

  ```
  ─── what you are looking at ─────────────────────────────────
  Think of the machine as a building: the volumes are rooms and how full they are, memory
  is the desk space being worked on right now, and the layout is the floor plan underneath.

  MOUNTED   Filesystems you can actually write to, fullest first.
  cache     Memory holding recently-read files. It counts as used but is given back on demand.
  swap      Disk standing in for RAM — swap on Linux, pagefile on Windows.
  ```

  Four rules the mechanism enforces, because the goal is a reliable teaching voice rather than
  occasional prose: the footer comes **after** the output (so an expert ignores it by not
  reading down, instead of scrolling past a lesson to reach their data), it is opt-in, every
  line is one sentence under ~130 characters, and it explains what is **on screen** rather than
  drifting into theory — that is what `lesson <command>` is for.

  Available on `storage` and `storage report` today; `Register-PFEducation` sits beside the
  view it explains, so a topic moves with its code instead of rotting in a doc nobody edits in
  the same commit.

### Fixed

- 🛑 **Three file operations reported success after failing — and one lost data.** All three
  shared a cause: `Move-Item`, `Copy-Item` and `Rename-Item` fail **non-terminatingly**, so
  without `-ErrorAction Stop` the failure never reaches the surrounding `catch` and execution
  walks straight into the green banner beneath it. Every "did it work" check written as
  `try/catch` around those cmdlets was answering a question it never asked.

  **`rn` — the approved-overwrite path failed every single time.** It asked *"Overwrite
  existing file? (y/n)"* and then called `Rename-Item`, which **cannot overwrite even with
  `-Force`** (measured: `IOException`). A user who said yes was told `RENAME COMPLETED`, the
  original still sat there under its old name, and the file they had agreed to replace was
  untouched. With `--chmod`, the permission half then applied itself to the file the rename
  had *failed* to replace. Overwrites now go through `Move-Item -Force`, which can.

  **`mv-t` — a failed move lost the cut as well.** It printed `MOVE COMPLETED` and then
  cleared the held file, so the user lost what they were holding too. The `catch`'s own
  advice — *"The file is still held. Try mv-t again"* — was accurate only in the single case
  where it could not print. The move is now verified by reading the destination back before
  anything is cleared.

  **`paste-file` — a false success that corroborated itself.** It printed `Pasted`, then
  stat'd the destination and printed its size; where the destination already existed,
  `Get-Item` found the **old** file and reported a plausible number beside a green tick,
  describing a file that was never written. A false success carrying evidence is far harder
  to disbelieve than a bare one.

- 🔀 **`git` commands stopped claiming success they had not verified — seven sites.**
  `push`, `stash apply`, `stash pop`, `fetch`, `switch`, `checkout -b` and `npm install` all
  printed a success line without reading `$LASTEXITCODE`.

  The dangerous one is **`git switch`**: it refuses on a dirty tree, and announcing the new
  branch anyway leaves you believing you are somewhere you are not — so the next commit lands
  on the old branch, which is the exact mistake the command exists to prevent. Branch
  operations now report where `HEAD` actually is. **`git stash pop`** matters for the
  opposite reason: it *drops* the stash on success and *keeps* it on failure, so "popped"
  after a failure tells you your work is gone when it is not.

- ↩ **A cancellation stopped being an error — 35 sites.** Pressing Escape, answering `n` or
  declining an overwrite is a **decision**, not a fault, and it now reads as a dim
  `↩ Cancelled.` rather than a red cross. Spend the red marker on someone who merely changed
  their mind and they learn to scan past it — and the next time it means something, they
  will. Three refused repository deletions in the GitHub browser were printed in **green**;
  they now say plainly that *nothing was deleted*.

- 🎯 **Every `fzf` call now reads its exit code — 26 sites.** fzf exits **0** on a selection,
  **1** when nothing matched and **130** on Escape. Testing only whether the result string is
  empty collapses two opposite outcomes into one branch — which is how `nav zovoya`, a typo
  for a real directory, came to answer `❌ Cancelled` for a name that simply did not exist.
  A miss now says what missed, where it looked, and offers the nearest real name.

  No-match requires a **positive** exit-1 signal; anything else falls back to cancelled,
  which is the conservative reading.

- 📦 **PowerFlow could not see a relocated Scoop.** Scoop resolves its root as `$env:SCOOP`,
  then `root_path` in its own config, then `~\scoop` — and relocating with the installer's
  `-ScoopDir` writes `root_path` and sets **no variable at all**. PowerFlow read only the
  variable, in four places, one of which hardcoded `~\scoop`. On a relocated machine that
  meant zero Scoop apps reported and no shims added, while Scoop itself worked perfectly.
  One resolver now answers for all four.

- ⚙️ **An upgrade stopped silently undoing the settings you changed.** `install.ps1` replaces
  `config/` wholesale, and `pwsh-reminders` persists your answer **into that very file** — so
  turning update reminders off and then upgrading turned them back on, with nothing on screen
  to say why. Changed values are now carried across, with the names **derived** from both
  files rather than hand-listed, and `POWERFLOW_VERSION` explicitly release-owned.
- 📦 **PowerFlow no longer overwrites a relocated Scoop root.** Scoop's root is
  relocatable — its installer takes `-ScoopDir`, and the chosen root is persisted as the
  `SCOOP` environment variable. Both adapters already honoured that. `config/paths.windows.ps1`
  did not: it **assigned** `$env:SCOOP = "$env:USERPROFILE\scoop"` behind a guard that tested
  the whole of `PATH` for the substring `scoop`. Measured in an isolated `pwsh -NoProfile`,
  three of four cases were wrong:

  ```
  relocated, PATH already updated      SCOOP survives  -- but only because the folder
                                                          happened to be named "scoop"
  relocated to a folder named "Tools"  CLOBBERED to the C: path
  relocated, PATH not yet propagated   CLOBBERED to the C: path
  unrelated D:\Projects\scooper\bin    left EMPTY, and no shims added at all
  ```

  The middle two are ordinary: a persisted variable reaches a new shell before a PATH
  update does. In both, the shell silently repointed at a C: directory that did not exist,
  and every Scoop-managed tool — `git`, `fzf`, `starship`, `lsd`, `zoxide` — became
  unreachable with no error to explain it.

  It now **reads** the variable and never writes it, matches PATH entries exactly instead of
  scanning for a substring, and skips a shim directory that does not exist yet rather than
  putting a dead path on PATH. Regression at `tests/windows/scoop-root-resolution.ps1`,
  which fails on the first assertion against the old code.

- ↩ **Escaping a PMX picker is no longer an error (PF-UX-002 b2).** Pressing Escape ended
  the command with a red `❌ cancelled`. The red marker is the one piece of output that has
  to stay trustworthy — spending it on a user who simply changed their mind teaches them to
  scan past it, and the next time it means something, they will. It now reads:

  ```
  ↩ Cancelled.
  ```

  dim and unadorned. Five outcomes reached the same renderer and **only one of them is
  neutral**, so they are now told apart rather than flattened:

  | | |
  |---|---|
  | Esc pressed | neutral — nothing to fix |
  | no VMs / no disks | a state worth reporting |
  | fzf unavailable | an instruction — nobody was *asked*, so nobody declined |
  | invalid selector | an error |
  | ambiguous selector | an error |

  Fixed at the shared boundary, not per command: nine call sites rendered the failure by
  hand, and a convention enforced in nine places is one that drifts in one of them. They now
  route through `Write-PmxResolveFailure`, and a test fails the build if a tenth appears.

  Two smaller things fell out of it. The **disk** picker had the same bug wearing different
  clothes — it answered `$null` to both *cancelled* and *no picker available*, and the caller
  reacted by re-printing the entire disk list, so escaping a picker of those same rows looked
  like the Escape had not registered. And the *"may we open a picker at all"* rule, which was
  duplicated inline in two files with slightly different spellings, is now one named
  predicate (`Test-PmxCanPick`) — which is also what makes the interactive path testable at
  all, since a test harness always runs with output redirected.

## [5.0.2] - 2026-08-14

### Fixed

- 🔐 **`srv` no longer echoes your password in cleartext (PF-BUG-006).** Reported from a real
  connection: the typed password appeared on screen — and therefore in scrollback, screenshots
  and any recorded session — with the masking asterisks arriving afterwards on their own line.

  A Windows console handle arrives with `ENABLE_ECHO_INPUT` and `ENABLE_LINE_INPUT` already on,
  and `platform/windows/helpers/powerflow-ssh-askpass.cs` never cleared them. The first flag
  made the *console* print each keystroke; the second made `ReadConsole` block until Enter, so
  the helper's own per-character masking arrived in a block afterwards. Both observed lines are
  explained exactly by those two flags.

  The helper now saves the mode, clears both flags before printing the prompt, and restores the
  original in a `finally` — the same three steps the Linux sibling has always done with
  `stty -g` / `stty -echo` / a trap. The restore is guarded on the save having succeeded and
  runs before the handle closes, because a helper that exits with echo still disabled hands
  back a console that looks dead. The compiled helper is cached and rebuilt when the source is
  newer, so this applies on the next connection with no manual step.
  Regression: `tests/network/askpass-echo.ps1` (23 assertions, both platforms).

- 🐧 **PowerFlow replaced your entire `PATH` on Linux — a shipped bug found while fixing
  PF-BUG-007.** In an interpolated string a colon after `$env:NAME` is read as part of the
  *variable name*, so `"$env:PATH:$dir"` asks for an environment variable literally called
  `PATH:`, gets nothing, and evaluates to just `$dir`. Measured:

  ```powershell
  $env:PATH = '/usr/bin:/bin'
  $env:PATH = "$env:PATH:/home/you/.local/bin"
  $env:PATH   # -> /home/you/.local/bin      ← everything else gone
  ```

  `config/paths.linux.ps1` had appended `~/.local/bin` in exactly that form. It escaped notice
  because the guard only fires when the directory exists AND is missing from `PATH`: on a fresh
  machine `~/.local/bin` is created by the dependency install, which runs *later* in the load
  than that file — so the first session, the one people test, never triggers it. Every
  assignment now braces the name (`${env:PATH}`), and a check in
  `tests/linux/sbin-path.ps1` fails if the unbraced form returns.

- 🔧 **`swapon`, `fdisk`, `blkid` and friends now resolve on Linux (PF-BUG-007).** Reported as
  *"swapon: The term 'swapon' is not recognized"* while `sudo /sbin/swapon --show` worked fine.
  The tool was never missing: it lives in `/sbin`, which Debian keeps off a normal user's
  `PATH`. In bash this is easy to miss because `sudo` runs with root's own `secure_path`; under
  pwsh it is not, because PowerShell resolves the command name against *your* `PATH` before
  sudo runs at all — so it fails at the resolution step with a message that reads "not
  installed" rather than "not on your PATH", and you go looking for a package that is already
  there.

  `/usr/local/sbin`, `/usr/sbin` and `/sbin` are now appended when they exist. **Appended, never
  prepended:** a same-named binary earlier on your `PATH` must keep winning. Distros that merge
  these into `/usr/bin` (Arch, recent Fedora) are unaffected — a directory that does not exist
  is not added. Verified in a container against the reported condition, including that the
  pre-existing `PATH` keeps its exact order and that a second profile load adds no duplicates.

## [5.0.1] - 2026-08-14

Two field reports on `git-rl`, both about **what it said rather than what it did** — the
command was correct each time and the sentence was not. A tool that does the right thing while
describing it badly is, from the user's side, indistinguishable from one that does the wrong
thing.

### Fixed

- 🗣️ **`git-rl -h` now says the walkthrough is already in your project, in those words.** The
  command worked — answering "yes" wrote `docs/git-release-help.md` every time — but the
  messaging led with the clipboard ("paste the prompt into your AI assistant"), which read as
  though some paste step was still needed to get the file into the repo. Reported from a real
  run. The message now leads with `✅ Done — the walkthrough is in your project`, puts the
  route with an assistant open **in** the repo first ("tell it: follow docs/git-release-help.md"
  — nothing to paste), keeps the clipboard as the web-chat route, and spells out that paste
  means Ctrl+V. Regression in `tests/git/release-setup.ps1` drives the real flow headless and
  asserts the wording.

- 🎯 **`git-rl` in a project that was never set up now says so and points at `git-rl -h`,
  instead of lying.** With no version file and no `v*` tag it used to warn, open the bump
  picker anyway, and — when the user escaped a release that could never have worked — print
  `❌ Release cancelled`. False twice: no release was possible, and the message blamed the
  user for backing out. Now it reports what is missing and hands over to `git-rl -h`, which
  already owns delivering the setup walkthrough **and asks "are you in your project folder?"
  before writing a byte**. Bare `git-rl` deliberately writes nothing: it may be run in any
  repo — a clone, a scratch checkout — and creating files there as the side effect of a
  status report would assume it is the project the user wants a pipeline in. If the
  walkthrough is already present (`docs/git-release-help.md`), it points at the file instead.
  Reported from a real machine; regression at `tests/git/release-setup.ps1`, with tripwires
  asserting the picker never opens, nothing prompts, and nothing is written.

- 📝 **Corrected a false claim in the v5.0.0 notes: the Linux CI job does exist.** v5.0.0 said
  `CLAUDE.md` documented a Linux job that did not, and that the workflow "has only ever had
  one, on `windows-latest`". Wrong. `release-validate-linux.yml` runs a `distros` matrix
  (Alpine, Arch, …) that installs PowerFlow, loads the profile, and asserts
  `rm`/`mv`/`cp`/`cat`/`grep` resolve to `Application` and that `del`/`mvf`/`nav`/`git-a`/
  `pwsh-h` exist — precisely what `CLAUDE.md` describes. Only one of the seven workflow files
  had been searched before generalising about all of them. Corrected in `CHANGELOG.md`,
  `CLAUDE.md`, the session log, `tests/linux/README.md`, `tests/files/command-names.ps1` and
  the gate comment in `release-validate.yml`. The two static gates added in v5.0.0 are
  unaffected and stay — they fail on the offending *name*, in the file that defines it, before
  the Linux leg installs anything.

- 🔒 **`.claude/settings.json` is now git-ignored, not merely untracked.** It was swept into the
  tree by a `git add -A` that ran *after* the release privacy scan, carrying machine-absolute
  paths with the real username. Untracking it was not enough: the tool AUTO-WRITES permission
  grants into that file as they are approved, so it regenerated and was caught by the scan a
  second time while preparing this release. A file that rewrites itself with local paths cannot
  be a shared file, whatever it is named, so `.gitignore` now covers it alongside
  `settings.local.json`. Entries moved to the already-ignored local file.

- 📰 **A release can no longer publish generic boilerplate as its notes.** The release body is
  extracted from the CHANGELOG section matching the tag; if that section was missing,
  `release-generate-scripts.yml` silently substituted *"Enhanced terminal profile — smart
  navigation, Git workflows..."* with no warning and no failure. A new gate fails the release
  when the CHANGELOG has no section for the tag, when the section carries no ISO date, or when
  an `[Unreleased]` header is still present at tag time — the last being the exact condition
  that let a failed v3.3.2 sit unnoticed for three days.

### Fixed (documentation accuracy)

An audit of the tree before this release, run with independent reviewers and every finding
verified against the code, turned up eleven documented claims that contradicted it. All are
corrected here.

- **The v5.0.0 correction had missed a file.** `tests/linux/coreutil-resolution.ps1` still
  carried the false *"there has never been a Linux job"* — and it is the file `CLAUDE.md` tells
  the reader to run, so the correction had landed everywhere except its own destination.
- **`README.md` documented `git-mrb`, a command that has never existed** in any commit on any
  branch. It was listed between two working commands in the Git table since v1.0.0. The
  help-registry gate cannot catch this: it checks defined→registered, so a name that was never
  defined is invisible to it.
- **`docs/release-checklist.md` still told the maintainer to update a hardcoded adapter regex**
  that no longer exists — the gate was rewritten to derive the contract in v5.0.0. The item now
  says there is nothing to update by hand, and keeps the incident as resolved history.
- **The intake index disagreed with itself:** the header said "14 of 17 closed" above a table
  showing 12 closed and 5 open. And PF-BUG-002's section still asked for an evidence run,
  months after its root cause was found and fixed.
- **`git-bD` was still named in `COMPONENTS.md` and in `branches.ps1`'s own header** — the very
  file that renamed it to `git-bd-force`. That name must never come back: PowerShell's function
  table is case-insensitive, so `git-bd` and `git-bD` were one function and the force-delete
  silently replaced the documented-safe one.
- **The `git-rl` setup docs described behaviour that changed in this release** — that `-h`
  "prints the prompt" (it writes a guide into the project, after confirming the folder), and
  that a project with no version source "falls back to 0.0.0 with a warning" (it now stops and
  points at `-h`).
- **Two historical CHANGELOG dates were wrong**: `[1.0.4]` carried the file's only non-ISO date
  and `[1.0.5]` was six months early. Both now match their tags.

### Added

- 🧪 **`tests/git/` — 19 assertions over the `git-rl` setup path,** wired into the release
  workflow. Built around **tripwires** rather than assertions alone: stubs for `fzf`,
  `Read-Host` and `Write-GitReleaseGuide` all *throw*, so the suite fails loudly if bare
  `git-rl` ever opens the picker, prompts, or writes a file again. A separate probe drives the
  real `git-rl -h` flow headless and asserts the delivered-first wording; a fourth check proves
  a **set-up** project still reaches the picker, so the fix cannot have over-corrected.

## [5.0.0] - 2026-08-11

### Changed

- 🏷️ **One flag convention across the whole shell: `-x` short, `--word` long.** PowerFlow's
  flags were written command by command, and it showed. Measured before the change: `help` had
  **four spellings** across seven commands and only `pmx` accepted all four — `pwsh-h --help`
  printed *"Nothing called '--help'"*, from the command whose entire job is help. `-f` meant
  three different things (force, *follow*, "a filename follows"). "Skip the prompt" had **six
  spellings, two of which were silently ignored.** `-v` was accepted by nine commands, meant
  four things, and in two meant nothing at all. And **54 of 301 dashed tokens were never
  implemented**, so they could not appear in any help text.

  The rule is now the one every other command-line tool uses: **one dash for a short form (one
  or two letters), two dashes for a word**, kebab-case. A verb stays a word (`srv list`, never
  `srv --list`), and a target stays positional (`storage D:`, never `storage -D`).

  **Nothing breaks.** Every legacy single-dash word still binds, and mentions its new spelling
  once per session — not once per run, because the person who asked for this types these daily.

  Getting there needed one non-obvious thing. A PowerShell `param()` block **cannot** bind
  `--word`; worse, it *misbinds* it — `T --name bob` sets `Name='--name'` and drops `bob` into
  `$args`. The obvious fix, rewriting twelve commands as hand-parsers, would have destroyed
  case-insensitivity and prefix matching (`-Stat`, `-status`, `-STATUS` all stop working). So
  the spelling is translated **at the door** by `Invoke-PFParamCommand` and each implementation
  keeps its `param()` block untouched. Twelve commands became a one-line shim each. `pmx` gained the same treatment by hand: its `--full`/`--write`/`--destroy` are normalised onto the allow-listed keys, since it parses its own arguments.

- ❌ **An unknown flag is now refused, with a suggestion — never silently dropped.** This is
  DECISIONS 1.4 fixed in general rather than in one command. `pwsh-font --status` **installed a
  font**: the unbindable token fell into `$args`, the switch stayed `$false`, and the default
  action ran. Now:

  ```
  ❌ pwsh-font: unknown option '--stauts'
     did you mean --status ?
     accepts: --status
  ```

  The suggestion handles transpositions, which is the most common typo there is and needs its
  own case — it produces *two* differing characters, so an "at most one difference" test misses
  it entirely.

- 🐧 **`components/` no longer claims a single GNU coreutil name, and Linux needs no bindings
  file.** PowerShell resolves `Alias → Function → Cmdlet → native binary`, so a function named
  `rm` hides `/usr/bin/rm`. The old arrangement created that shadowing unconditionally and
  undid it conditionally, in `platform/linux/bindings.ps1` — fail-dangerous, and that file's own
  header recorded the bug shipping once already.

  PowerFlow's delete and move now carry PowerFlow's names on **every** platform: **`del`** and
  **`mvf`**. They are not clones — `del` drives an fzf picker and confirms, `mvf` treats a single
  argument as a *cut* — so borrowing `rm`/`mv` meant a Linux user's reflexes silently getting
  different behaviour. Both report themselves as the name they were **invoked** as, so `rm -rf x`
  on Windows says `rm:` while `del -rf x` says `del:`.

  `mkdir`, `touch` and `rmdir` moved to `windows-only/coreutils.ps1` (Windows ships none of the
  three). `cat` and `cp` are **gone entirely** — PowerShell already provides both on Windows, so
  they added nothing there while hiding the real tools on Linux. `platform/linux/bindings.ps1` is
  deleted. Adding names is now the only operation, and its worst failure is a missing convenience
  on Windows rather than a substituted `rm` on Linux.

- 🦭 **`pdm` is now `pman`.** `pdm` is a widely used Python package manager; a shell that
  shadows it would be a poor guest on any machine doing Python work.

### Removed

- ✂️ **`git-a-plus`, `git-aa`, `git-aq`, `git-ad`, `git-am` — 228 lines.** Unused, on the
  owner's word. `git-a` covers the add-commit-push path; what goes with them is `--dry-run` and
  `--amend-last`, which can return as flags on `git-a` if ever wanted. The prune also **closes
  DECISIONS 1.3 by deletion**: `git-a-plus -a` bound to `-AmendLast` by prefix match and rewrote
  the last commit behind nothing but an fzf message box. That was guarded by declaring a second
  A-parameter so `-a` errored as ambiguous; a deleted command cannot be mis-bound at all, and
  the guard could have been removed by anyone who mistook it for a redundant switch.

### Fixed

- 🧪 **Two new static gates, and one local gate that lied.** The coreutil rule is now checked
  *statically* as well as at runtime: `components/` may not define a name belonging to a GNU
  coreutil, and `platform/linux/bindings.ps1` may not come back. Both run on the Windows job, so
  they fail on the offending name in the file that defines it — before the Linux leg installs
  anything. A third gate checks flag spelling in registered help text.

  **Correction to an earlier draft of this entry:** it claimed these gates did not previously
  exist anywhere. That was wrong. `release-validate-linux.yml` already runs a `distros` matrix
  (Alpine, Arch, …) which installs PowerFlow, loads the profile, and asserts `rm`/`mv`/`cp`/
  `cat`/`grep` all resolve to `Application` and that `del`/`mvf` are present — exactly what
  `CLAUDE.md` describes. Only `release-validate.yml` had been searched, and "no Linux job in
  this file" was generalised to "no Linux job at all". The new gates are additive, not a
  replacement.

  Separately, the local gate script was a hand-written **copy** of the CI checks and had drifted
  five adapter names out of date, reporting "clean" on a tree the real gate would reject.
  `tests/gates.ps1` now parses `release-validate.yml` and runs the real steps, so it cannot
  disagree with CI. It immediately caught `dkr` and `pman` failing the help-registry gate:
  registrations built from a loop variable are invisible to a regex looking for
  `-Name '<literal>'`.

### Added

- 🐳 **`dkr` — Docker without the flags (P0: the daily loop).** The command this replaces,
  typed several times a day:

  ```
  sudo docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
  sudo docker stop qbittorrent radarr sonarr jellyfin
  ```

  `dkr` is that table, grouped by compose stack. With fzf present it then opens one
  `--multi` picker — **Tab marks several containers**, Enter picks one action for all of
  them — so the second line becomes four keystrokes instead of four typed names.

  Eight verbs ship in P0: `dkr`, `dkr up`, `dkr down`, `dkr restart`, `dkr logs`,
  `dkr shell`, `dkr stop`, `dkr start`. Every one of them accepts `--show-native` and
  prints the real docker command it is about to run, so it teaches rather than hides.

  **Names resolve through the compose labels**, not just container names: `dkr restart
  sonarr` matches the container, the compose *service*, or the whole *project*, and works
  **from any directory**. Compose's biggest friction is that it otherwise makes you `cd`
  first. A miss suggests near-matches instead of docker's bare `No such container`.

  Three behaviours are deliberate and are held by tests:

  - **Stopped containers are listed, not hidden.** When the table holds only what is
    running, "it is not there" and "it is dead" look identical — and the second is the one
    worth knowing about.
  - **`dkr restart` is compose-correct.** Plain `docker restart` on a compose-managed
    container restarts the container but ignores an edited compose file — the classic
    "I changed the yml and nothing happened". When the labels are present, the compose
    form is used.
  - **`dkr down` can never delete your data.** Verified against Compose v5.3.1: plain
    `down` removes containers and networks and leaves named volumes alone; `-v` is what
    deletes them, and `-v` is not reachable from anywhere in the adapter. It still
    confirms before running, and says that volumes are safe.

  **It never silently elevates.** The docker socket is root-equivalent — anyone who can
  reach it can start a privileged container that mounts the host filesystem — so `dkr`
  detects whether the socket is usable and *says so*, rather than quietly prepending
  `sudo` and prompting halfway through a listing. The engine state is a four-way answer
  (`missing` / `unreachable` / `needs-sudo` / `ready`), because each needs different
  advice, and the `usermod` line means nothing on Windows.

  Built on research: a six-lens pass produced 123 findings, of which 21 went through
  adversarial verification against a live Docker 29.6.2 / Compose v5.3.1 host. **14 were
  refuted** — including the claim that lazydocker has no ports column (it has had one for
  about four years) and several that *overstated* prune and `down -v` risk. What shipped
  is what survived. Findings and refutations are recorded in
  [the plan](docs/plan/docker/dkr.md).

  New `adapters/docker.ps1` on both platforms (10 functions, full parity). Windows talks
  to Docker Desktop over the `npipe://./pipe/docker_engine` named pipe and never elevates,
  because access there is a `docker-users` group question rather than a per-command one.

- 🗄️ **`storage` — one noun for "where did my space go", across every volume.**

  `installed-apps` and `disk-big` both answered that question under unrelated names, and
  **neither could answer the one that comes first: which drive is full.** `Get-DiskHotspot`
  only ever returned system-drive locations, so on a machine with data drives everything but
  the system volume was invisible. Measured on the author's own machine: four volumes, three
  of them unreachable, including a 1.8 TB external.

  ```
  storage            every volume, fullest first
  storage D:         what is on one volume     (Windows)
  storage /mnt/data  the same word on Linux
  storage apps       installed apps by size band
  storage big        large folders and files
  storage docker     reclaimable container space
  ```

  **The volume is a positional target, never a flag.** A flag per drive letter is an
  unbounded set (`-C -D -E -F …`), which is the "memorise flags" trap; drive letters do not
  exist on Linux, so `-D` could not mean the same thing there; and PowerShell resolves
  unambiguous parameter **prefixes**, so a `-D` switch would silently compete with
  `-Detailed` and `-Depth`. A word works on both platforms and cannot collide.

  Two behaviours worth stating. Volumes are coloured by **headroom, not percentage** — 10% of
  a 4 TB disk is 400 GB and fine, while 10% of a 128 GB SSD is trouble, so both a ratio and an
  absolute floor must be crossed before it warns. And `storage docker` defers to the daemon's
  own accounting rather than walking the filesystem, because overlay2 layers are shared
  between images: summing directory sizes double-counts and reports a number that corresponds
  to nothing you can free. On the author's machine the daemon reported 14.2 GB of reclaimable
  images and 5.7 GB of reclaimable volumes.

  **Nothing is renamed.** `installed-apps`, `i-a`, `disk-big` and `d-b` keep working; the new
  verbs delegate to them, so no muscle memory breaks.

  New adapter contract on both platforms: `Get-StorageVolume`, `Resolve-StorageVolume`,
  `Get-StorageNativeCommand`. On Linux the **pseudo-filesystem filter** is the load-bearing
  part — an unfiltered mount list is mostly snap squashfs loops and per-session tmpfs, which
  would bury the mounts that matter. 140 assertions in `tests/storage/`.

- 🦭 **`pman` — the same command surface, driving podman.** `dkr` drives docker, `pman` drives
  podman, and they are **one implementation** rather than two. Podman is a deliberate drop-in
  for the docker CLI, so the adapter takes an engine descriptor and everything above it is
  engine-agnostic. **The command name is the engine selector**, which is why there is no
  `--engine` flag — the same reasoning that makes `storage D:` a word rather than `-D`.

  A single switchable alias was considered and rejected: it would make `dkr` mean different
  things on different machines, so help text, documentation and muscle memory would all become
  machine-dependent. Someone with docker at work and podman at home wants both names present,
  each meaning exactly one thing.

  **`dkr` now tells you when it is not actually talking to docker.** Measured on the author's
  own host: podman can register its API on the standard `npipe:////./pipe/docker_engine`, so
  the `docker` CLI's default context resolved to **podman**, and `docker version` reported
  Server 6.0.2 on platform `fedora-44` — a version Docker has never shipped on an OS it does
  not run on. Without a check, `dkr` would print "docker 6.0.2" and act on podman's containers.
  The adapter now records which engine actually answered and says so.

  The adapter contract was renamed `*-Docker*` → `*-Container*` (12 functions) while it was
  still unreleased, which is the cheapest that rename will ever be.

  Three podman/docker differences were measured rather than assumed, and each would have failed
  silently:

  - **`--format '{{json .}}'` diverges.** Podman keys the id `Id` not `ID`, and returns `Names`,
    `Labels` and `Ports` as an array, an object and an array of objects where docker returns
    strings. Replaced with an explicit tab-delimited go-template, which renders identically on
    both — and is better anyway, since it states exactly which fields are consumed.
  - **Podman reports a usable version while unreachable.** It prints its *client* version to
    stdout and exits 125, so `state=ready` for a stopped machine. The probe now gates on
    `$LASTEXITCODE`, read **before any pipeline** — because `| Select-Object -First 1`
    short-circuits and leaves `$LASTEXITCODE` at 0, which would have silently defeated the fix.
  - **Podman announces its compose provider** with an ANSI-wrapped banner ahead of the JSON,
    making it unparseable in a way that returns "no projects" rather than an error.

  Podman is **never elevated**: it is rootless by design, and `sudo podman ps` queries root's
  *separate* container store — a different set of containers, not the same ones with more
  rights, so elevating would show the wrong set and report success.

### Fixed

- 🐳 **Two `dkr` bugs found by its own tests before release.** A `` `t `` inside a
  single-quoted PowerShell string never becomes a tab — PowerShell does not expand escapes
  there, so the engine received a literal backtick-t, emitted **zero real tabs**, and the
  parser would have skipped **every container**. And `TrimEnd()` on each row ate the trailing
  tab of a container with **no labels**, leaving six fields instead of seven and silently
  dropping it — so every plain `run` container without compose labels would have vanished from
  the table. Neither showed up in live testing, because the containers on hand happened to
  have labels.
- 📐 **Table columns could collide when a value exactly filled its width.** A cell
  padded to precisely the column width leaves no separator, so the next column butts
  straight against it and the two read as one word. A live daemon produced exactly that:

  ```
  dkrverify-keycloak-1  Restarting (1) 40 seconds.-      <- status, then ports
  ```

  This is the same defect `team-room` shipped as `no-repo-pathtask:Ready`. The last
  character of every column is now reserved as a gutter and never written to, and six
  representative status strings plus the exact-fit case are held under test.

### Planning
- Additional database providers
- Testing framework integration
- `dkr` P1: `dkr stack`, `dkr clean` (bare = a read-only report that deletes nothing),
  `dkr doctor`, `dkr why <name>` for restart loops, `dkr update`, and `dkr ui` / `dkr top`
  hand-offs to lazydocker / ctop

## [4.4.0] - 2026-08-07

### Changed

- ⬆️ **The documented PowerShell floor is now 7.0.** Windows PowerShell 5.1 was advertised in the
  README badge, the prerequisites table, the installation guide and `#Requires` — but the claim
  was never testable, and nothing in the pipeline ever exercised it. The source tree is UTF-8
  **without** a BOM, which 5.1 decodes as the legacy ANSI code page and then fails to parse
  wherever a file contains non-ASCII text — which is most of them, since the output uses
  box-drawing characters and emoji throughout. At least one adapter also uses PowerShell 7's
  null-coalescing operator.

  **No working configuration loses support.** Every supported install path and both CI legs
  already run `pwsh`, and a 5.1 host could not have parsed the profile in the first place. This
  documents reality rather than removing a capability. `pwsh` installs alongside Windows
  PowerShell; it does not replace it.

  The bootloader's defensive 5.1 detection is deliberately kept — it costs nothing, and a clear
  failure on an unsupported host beats an obscure one.

### Verified

- 🔐 **Issue 16 (SSH/PMX endpoint disclosure) confirmed fixed and closed** — 24 assertions.

  Both platform SSH adapters force `SSH_ASKPASS` **and** `SSH_ASKPASS_REQUIRE`, so OpenSSH cannot
  fall back to its own terminal prompt — which is the thing that printed the endpoint. Both
  askpass helpers prompt with `Password for '<alias>':` and interpolate no `user@host` anywhere;
  the Linux cache is `chmod 700`; nothing is persisted.

  The disconnected state validates the alias against `^[a-z0-9][a-z0-9_-]{0,63}$` **before**
  printing it, so a malformed alias degrades to the literal "saved server" rather than echoing
  whatever it contained. It is wired at all 17 session-failure sites — it was 1 of 17 until
  v4.2.0, which is what let raw errors reach the dashboard.

  Checked end to end: a disconnected `pmx vm list` and `srv list` contain no dotted-quad and no
  `user@host` anywhere in their output. `tests/network/` keeps all three claims under test on
  every release.

## [4.3.0] - 2026-08-07

Completes the convenience review of the Proxmox surface. Every item below came from that
review, was adversarially verified before being acted on, and is additive — no existing
invocation stops working.

### Added

- 🖥️ **A missing VM name opens a picker instead of a usage line.** Thirteen VM-taking commands
  answered `pmx vm show` with *"supply one VM name or VMID after the action"* while a working
  fzf picker sat forty lines away, wired to physical disks only. Now `pmx vm show`,
  `pmx vm ip`, `pmx disk list`, `pmx snapshot list` and the rest let you pick — VMID, name,
  status and node in the list. Done at the resolver, so every caller gained it at once.

  Safety is untouched: whatever is picked goes through the same validate → confirm →
  revalidate → verify chain, and non-interactive sessions fall back to a message naming what
  they need rather than hanging on fzf.

- 🧬 **`pmx vm clone <template> <name>`** — the everyday form. Cloning is the most common
  Proxmox task and had the worst ergonomics in pmx: four flags, three flag names, and the magic
  value `auto` — which was the only value the tool accepted anyway. The VMID is now resolved
  automatically and the amber preview prints it before you confirm. The three-positional and
  fully-named forms still work.

- 🧭 **Bare `pmx vm net` lists the fleet**, mirroring bare `pmx vm`. It previously threw a raw
  binding exception.

- ➡️ **`pmx vm list` ends by naming the next step** — `pmx vm show <name> · pmx vm ip <name> ·
  pmx snapshot list <name>` — the way every `srv` and `pc-whoami` view already does.

### Fixed

- 💥 **`pmx vm net` with no VM threw `Cannot bind argument to parameter Arguments`** — a raw
  .NET binding failure before any parsing, because the parameter was Mandatory with no default.
- 🧹 **`--full` on `pmx vm clone` never did anything.** It was registered as a switch, read
  nowhere, and the clone call hardcodes `Full = $true`. Removed from the help; still accepted
  so no existing script breaks.
- 🧹 **`vmid-policy` and `clone-mode` were dead configuration.** Neither was read outside
  `config.ps1`, each accepted exactly one value, and `pmx config set` advertised "clone mode"
  as something you could change. Removed. A saved `pmx.json` carrying them is ignored, not
  rejected.
- 📖 **A generic parser error now teaches.** `pmx vm clone a b c d` answered *"expected at most 3
  positional value(s)"* with no hint of the right shape; it now names the invocation to use.
## [4.2.0] - 2026-08-07

**This release also delivers v4.1.0.** That tag was pushed but its CI run was cancelled, so it
never published — the pmx network layer has been stranded since. Everything below ships together.

### Added

- 🧭 **`nav`, redesigned from the bottom up — named starting points on both platforms.**
  `nav` searched one place (`~/Code` on Windows, `~` on Linux), which made it useless for
  everything else you own:

  ```
  ❯ nav downloads
  ❌ No directories found in: /home/you
  ```
  …when the thing wanted was `/srv/docker/downloads`.

  ```
  nav -srv downloads        search from /srv
  nav -pics screenshots     search from your Pictures folder
  nav -docs                 go straight there, no argument needed
  ```

  Starting points use the **same names on both platforms** — `home code documents downloads
  pictures videos music desktop config tmp`, plus Linux's `srv opt www etc log mnt` — with
  shorthand `-pics -docs -dl -vids -desk -cfg`. Only ones that exist on the machine are offered.

  `/dev`, `/proc`, `/sys` and `/run` are deliberately absent: there is nothing in a
  kernel-backed pseudo-filesystem for a person to navigate to.

  **The picker is the one you already know.** An anchor SCOPES the existing search rather than
  getting a search of its own, so `nav -srv downloads` gives the identical fzf experience as
  `nav ai` — every candidate, live filtering, the `126/171` counter, arrow keys — just narrowed.

- ⚓ **Anchors — your own starting points.**

  ```
  nav --anchor . mon        anchor the directory you are in
  nav -mon <destination>    …then search from it, forever
  ls  -mon <destination>    the same anchors, the same resolver
  nav anchors               a table: built-in vs yours, with paths
  nav anchors rm mon        remove yours; built-ins refuse, and say why
  ```

  Built-ins cannot be deleted because they are derived from the machine — there is genuinely
  nothing stored to delete, and the error says that rather than just "no". A user anchor can
  never shadow a built-in or its alias, so `nav -code` cannot quietly change meaning.

- 📑 **`nav b .` — bookmark the directory you are in**, named after its leaf, or
  `nav b . <name>` to choose. `.` cannot collide with a real bookmark, so the intent is
  unambiguous.

- 📂 **`ls -<anchor> <name>` — list a directory without typing its path.**
  `ls -srv complete` finds it and lists it. Ambiguity opens an fzf picker; piped or without
  fzf it falls back to naming the candidates.

- 🗂️ **`ls -recurse` and `-depth N`** — the spellings a PowerShell user already types.
  `ll -recurse -depth 2` replaces `Get-ChildItem … -Recurse -Depth 2` with permissions, owner,
  size and date, grouped and readable. **`-r` is untouched** — that is GNU reverse-sort, and
  lsd honours it.

- ⚙️ **`pwsh-config` → User folders — choose OneDrive or local, and create what is missing.**
  Some people deliberately keep files off OneDrive. Choosing `local` and finding the folder
  absent now offers to create it rather than silently falling back to the redirect, which
  would ignore the preference you just set.

### Fixed

- 🪟 **`nav -docs` landed in the WRONG folder on Windows, and `nav -pics` did not exist.**
  `Join-Path $home 'Documents'` is wrong on a modern install: OneDrive Known Folder Move
  redirects Documents/Pictures/Desktop to `~\OneDrive\…`, leaving the local path an empty stub
  or absent entirely. Measured on a real machine: `~\Pictures` did not exist at all, and
  `~\Documents` existed but was not the live folder.

  New adapter contract **`Get-UserFolderPath`** on both platforms — Windows consults the Known
  Folder registry and follows the redirect; Linux has the same trap in a different shape (XDG
  user dirs can be relocated or localised — `~/Documentos`) and uses `xdg-user-dir(1)`, falling
  back to parsing `~/.config/user-dirs.dirs`.

- 🔍 **`--show-native` was ON by default in pmx**, so native `qm`/`pvesh` vocabulary —
  including `qm … --digest <sha1>` — reached users who never asked for it. That is the exact
  inversion of the rule the flag exists to enforce. Now off, as documented.

- ❓ **`pmx <anything> --help` errored on 15 paths.** `--help` was honoured only at token zero,
  so `pmx vm show --help` fell through to the command — whose own help check sat *below* its
  parse-failure gate, meaning asking for help failed arity validation first and answered
  "supply one VM name or VMID after the action". Hoisted into the router; every path now
  answers, and `-Full`/`--dry-run` are still not mistaken for help.

- 🔌 **The most-hit error in pmx was a dead end 16 times out of 17.**
  `Write-PmxDisconnectedState` — which names the recovery command — was written, handles all
  three failure cases, and was called from exactly one of seventeen session-failure sites. Now
  all seventeen: `🟡 Not connected … Sign in first: srv proxmox`.

- 🧹 **`pwsh-h` listed 11 pmx entries on machines with no Proxmox**, where every one answers
  "not connected" — a menu of things that error. Collapsed to **one**, handing off to
  `pmx help`, which owns the full 37-invocation catalogue and works everywhere.

- 📏 **`pmx disk grow 101 50G` was rejected.** The parser demanded `MiB/GiB/TiB` or `MB/GB/TB`,
  case-sensitively — so the obvious invocation, and the one `qm resize` itself takes, failed
  with a lecture about IEC units. Bare `M`/`G`/`T` and any casing now work.

- 💥 **`pmx disk grow 101 ""` leaked a raw `ParameterBindingException`.** The `--size` flag form
  was guarded; the positional form was not. Fixed at the root so every caller gets a readable
  error.

- 🎚️ **`pmx vm memory set 101 --size 8G` was the odd one out.** `pmx disk grow 101 50G` already
  reads naturally, so the same kind of operation carried twice the ceremony. `set` is now
  optional and the value may be positional — `pmx vm memory 101 8G`, `pmx vm cpu 101 4` — with
  every longer spelling still working. Their usage errors now name the command.

- 🌐 **`srv help` told you to create a server called "help".** `help` was reserved as a name
  (proving it was meant to be a subcommand) but had no dispatch case, so it fell through to
  "connect by name". `pmx help` and `team-room help` both worked; `srv` now matches them.

- 🔒 **A real LAN address was committed in a test fixture** (`tests/proxmox/network-contracts.ps1`)
  and pushed. Replaced with the documentation placeholder. One commit deep; no published
  release ever carried it.

### Changed

- 🛡️ `Get-PowerFlowDataPath` and `Get-UserFolderPath` added to the CI adapter-parity regex,
  which is hand-maintained — **0 of 89** referenced adapter functions now ship unchecked.
- 📖 `ls` and `ll` synopses rewritten. Neither mentioned `--depth`, and nothing revealed that
  `ll` is `ls -lh` or that it composes with `--tree` — which is why a PowerShell user falls
  back to `Get-ChildItem`.
- 📋 Docker design plan (`docs/plan/docker/dkr.md`) reconciled: named `dkr`, picker-first with
  multi-select, one table, `--show-native`, eighteen verbs kept and staged.

## [4.1.0] - 2026-08-06 (tag published with 4.2.0)

### Added

- 🌐 **PMX now has a source-separated VM networking layer expressed in user goals.**
  `pmx vm network <vm>` combines configured virtual adapters with interfaces and addresses
  reported from inside the VM. Focused forms—`pmx vm nic <vm>`, `pmx vm ip <vm>`, and
  `pmx vm net stats <vm>`—show hardware, addresses, or exact traffic counters, while
  `pmx vm net list` summarizes the QEMU VM estate. Strict `-t`, `-j`, `-4`, and `-6`
  conveniences are supported.
- 🔎 **Network output matches sources only through a valid unique MAC address.** It never assumes
  that `net0` is `ens18`, silently falls back to host/DNS/scan data, or calls an inferred primary
  address an SSH endpoint. Stable JSON retains explicit nulls, exact counters, agent state, and
  independent configured/VM-reported sources.
- 💽 **Virtual-disk output is now an exact interface contract.** PMX keeps configured integer
  bytes as the source of truth, labels binary values with `KiB`/`MiB`/`GiB`/`TiB`, and adds
  boot/data role, boot priority, exact MiB/GiB values, and a stable display field without
  removing the existing disk JSON properties. Boot roles come from Proxmox's modern boot order
  or legacy `bootdisk`, never a guessed slot.
- ⚡ **Disk growth now has concise, fail-closed syntax.** Use `pmx disk grow <vm> <size>` when a
  VM has exactly one eligible disk, or `pmx disk grow <vm> <slot> <size>` when selecting one.
  The original `--vm/--disk/--to` form remains for scripts. Multiple eligible disks produce a
  role/size/storage/backing table and copy-ready retries without confirmation or mutation.
- 📦 **Full-clone plans show storage placement per disk.** Previews include source and target
  storage, provisioned virtual capacity, and current storage availability for every disk.
  Clone JSON separates the requested plan from the verified result and retains exact byte fields.

### Changed

- 📖 **Native VM-agent vocabulary stays behind PowerFlow's translation layer.** Main help and
  normal output teach `network`, `adapters`, `addresses`, and `stats`; the fixed native read is
  revealed only by an explicit `--show-native` request. The implementation is split into four
  responsibility-focused network components plus matching Windows/Linux adapter allow-lists.
- 📖 **`pmx help` and `pmx help disk grow` document every accepted growth grammar and safety
  rule.** Help explains final-size semantics, exact IEC arithmetic, automatic-selection limits,
  storage availability, native delta calculation, and the separate guest filesystem step.
- 🧩 **PMX disk work is split into responsibility-focused components.** `disk-model.ps1` owns
  disk identity/role/size, `clone-plan.ps1` owns placement and clone contracts, and
  `disk-grow.ps1` owns parsing and guarded growth. The existing adapter allow-list and shared
  amber mutation boundary remain unchanged.

### Fixed

- 🔐 **`srv <name>` now keeps the saved SSH username and address out of password prompts.**
  Matching Windows and Linux askpass adapters display only `Password for '<alias>':`, pass the
  hidden value directly to OpenSSH, and keep successful interactive shells attached. Passwords
  are never persisted, logged, echoed, exported, or placed on a process command line; failures
  remain alias-only and fail closed if the private prompt cannot start.
- ⚡ **Bare `pmx` now reports an alias-only disconnected state instead of printing raw SSH
  authentication errors.** Remote query/change failures are categorized at the adapter boundary,
  endpoint-bearing diagnostics are withheld, and `--show-native` previews use the saved alias.
  Password-only users are directed to `srv <alias>` and then to run PMX inside that Proxmox
  session.

## [4.0.0] - 2026-08-06

### Changed

- 📖 **`pmx help` is now a complete executable command map.** The overview includes every
  routed configuration, discovery, VM read/change, snapshot, virtual-disk, local-host, guest,
  update, and physical-disk operation with its required arguments. Detailed family topics such
  as `pmx help vm`, `pmx help disk`, and `pmx help snapshot` now resolve, supported positional
  and named forms are documented, and a dependency-free inventory regression prevents drift.
- ⚡ **Commands already inside `pmx vm` now take the VM directly.** Use
  `pmx vm start debian13-lab`, `pmx vm show 101`, `pmx vm cpu set 101 --cores 4`, and the same
  VM-first pattern for status, memory, and shutdown. The redundant `--vm` option has been
  removed from this namespace. It remains on `pmx disk` and `pmx snapshot`, where it
  legitimately identifies the VM that owns a different resource.

### Breaking

- `pmx vm show|status|start|shutdown --vm <vm>` and
  `pmx vm cpu|memory set --vm <vm> ...` are no longer accepted. Move the VM name or VMID
  directly after the action. This deliberate command-language simplification requires the
  v4.0.0 major version.

## [3.18.1] - 2026-08-06

### Fixed

- 🌐 **Interactive `srv` connections keep their terminal attached after password
  authentication.** The SSH helper no longer pipes the native session into `Out-Null`, so the
  remote shell remains visible and usable. The server picker also uses a taller layout and a
  compact ASCII instruction line to prevent controls from wrapping into the server list.

## [3.18.0] - 2026-08-06

### Added

- 🔐 **`srv <name> info` reveals a saved SSH endpoint only after successful SSH
  authentication.** The authentication probe opens no remote shell, stores no password, and
  keeps connection details hidden when authentication fails, is cancelled, or cannot run
  interactively.

### Changed

- 🌐 **Normal `srv` use is now alias-first and endpoint-private.** Lists, picker rows,
  connection handling, save/rename/remove messages, and reachability warnings identify a saved
  server only by alias and live status. The native OpenSSH client still owns its credential
  prompt and may display its own target while asking for a password.

### Fixed

- 🎨 **Windows no longer reports that FiraCode Nerd Font Mono failed after Scoop
  successfully installed it.** Scoop registers filename-derived names such as
  `FiraCodeNerdFontMono-Regular`, while PowerFlow looked only for the spaced family label.
  Detection now normalizes both forms, `pwsh-font` preserves the real failed command when
  something genuinely goes wrong, and a Windows regression covers the actual registry shape.
- 🧰 **Scoop is now an explicit Windows prerequisite.** The installer verifies or bootstraps
  it even under `-NoDeps`, activates its shim in the current process, and refuses to continue
  dependency setup without it. Interactive uninstall asks separately whether to remove Scoop;
  only after yes does it explain that every Scoop-managed application, bucket and shim is at
  risk, and Scoop retains its own final confirmation. Automated `-Yes` always keeps Scoop.

## [3.17.0] - 2026-08-06

### Added

- ⚡ **`pmx` grows from a Proxmox host dashboard into guarded VM management.** The v3.16
  command could inspect the node and investigate physical drives; v3.17 keeps that entire
  surface and adds the day-to-day VM workflow, locally on a Proxmox shell or remotely through
  a saved `srv` SSH alias:

  ```powershell
  pmx config set host proxmox
  pmx config validate
  pmx discover
  pmx vm list
  pmx vm clone --source debian-base --new-vmid auto --name docker-host --full --dry-run
  pmx vm cpu set --vm docker-host --cores 4
  pmx vm memory set --vm docker-host --size 8GiB
  pmx disk grow --vm docker-host --disk scsi0 --to 100GiB
  pmx snapshot create --vm docker-host --name pre-docker
  pmx vm start --vm docker-host
  ```

  Discovery reports real nodes, VM storage, bridges, templates and authoritative VMIDs before
  a plan is made. Reads cover inventory, status, configuration, virtual disks and snapshots;
  changes cover independent full clones, CPU, memory, final-size disk growth, start, graceful
  shutdown and snapshot creation. `pmx help <topic>` explains both the PowerFlow command and
  the native Proxmox operation it represents.

- 🛡️ **Every PMX mutation crosses one explicit amber safety boundary.** There is no
  `pmx run` escape hatch and no user text is passed to a shell. PowerFlow resolves names to
  authoritative VMIDs, validates the requested end state, shows the exact plan, refuses a
  redirected confirmation prompt, and then re-reads identity and configuration in case the VM
  changed while the operator was deciding. Only fixed allow-listed `qm` operations execute;
  the result is read back and a secret-free JSONL audit record is written. `--dry-run`,
  `--show-native`, `--explain`, `--json` and `--table` keep the workflow inspectable.

- 🧩 **PMX is a component system, not another oversized shell function.** Configuration,
  shared parsing, host views, physical disks, evidence, VM reads, VM changes, snapshots and
  educational help live in responsibility-based components behind a thin command router.
  Matching Windows and Linux adapters own local/SSH transport, while the component layer stays
  platform-neutral and testable. The existing physical-disk, SMART, evidence-bundle and
  destructive capacity-test behaviour is preserved.

- 🧪 **Dedicated PMX regression suites now run on both release platforms.** Dependency-free
  tests cover strict option parsing, one-token routing, virtual/physical disk separation,
  adapter token parity, hostile-input rejection, VM and disk resolution, dry-run and
  cancellation, time-of-check/time-of-use revalidation, execution, postcondition verification,
  physical descendant safety and audit output. A separate Linux test pins authenticated,
  retried GitHub release downloads.

### Fixed

- 🐧 **Ubuntu 24.04 no longer loses Starship during release validation.** The unpublished
  v3.16.2 tag failed because Ubuntu's apt repositories did not provide Starship and the binary
  fallback ignored the workflow's `GITHUB_TOKEN`. Parallel jobs exhausted GitHub's anonymous
  API allowance, then the adapter swallowed the HTTP failure; the later dependency check could
  only report that `starship` was missing. GitHub release requests now authenticate when a
  token is available, retry bounded transient failures, and preserve the actionable request or
  download error. Starship remains required, and the same hardened path benefits real Linux
  installations outside CI.
- 💽 **Physical-disk idle checks include every descendant device identity.** Mount namespaces
  and open handles are checked for partitions and mapped descendants, and missing identities
  fail closed before the destructive capacity workflow.
- 🧭 **Strict PMX routing and identifiers.** One-item token tails remain arrays, short-option-
  shaped values are rejected, and VMIDs with leading zeroes no longer pass the component only
  to be rejected later by the platform adapter.
- 📦 GitHub releases attach `RELEASE_NOTES.md` as a downloadable asset, and the maintainer
  guide now states plainly that `git-rl` runs `git add .` and commits the whole working tree.

## [3.16.1] - 2026-08-04

### Fixed

- 🧱 **`team-room` columns collided when an arm reason was long.** Reported from real output:
  `no-repo-pathtask:Ready` and `armed-in-previous-boottask:Ready`. The arm slot was `{0,-9}`,
  which — as with `Capacity test` in v3.16.0 — is a **minimum** width that .NET never
  truncates, so a 12- or 22-character reason emitted no padding and ran straight into the next
  column. Arm reasons are diagnostic strings, not column values, so the list now shows a short
  tag (`disarmed`, `prev-boot`, `bad-stamp`, `no-repo`) and the **detail view keeps the full
  reason**. Every column now carries an explicit trailing space, and `no task` was one
  character wider than `task:Ready`, so the rows did not line up either.

- 🕰️ **"0 live" beside a moving "ran 2m ago" read as a contradiction.** It was not one — a
  disarmed connector still fires on schedule, and the wake script checks the arm stamp
  *first* and returns `dormant-unarmed` without observing anything — but the list never said
  so, and that explanation existed only in the detail view. A connector that fired while
  disarmed is now labelled **`ticked 2m ago · no-op`**, and when any such room is listed the
  legend explains why the timestamps move while nothing is live. An armed room, or one with a
  live watcher, still reads a plain `ran 2m ago`.

  *Both were found by the repo owner reading real output, not by the test suite — which had
  no assertion that two adjacent columns stay separated. It has one now, over every arm
  reason the adapters can emit plus an unknown future one.*

## [3.16.0] - 2026-08-04

### Added

- 🖥️ **`team-room` — see the agent watchers you started, and stop them.** Until now a team
  room could only be shut down by *asking the agent to shut itself down*. If the agent was
  not listening, was not running, or was the thing you wanted stopped, there was nothing to
  type. `team-room` is the missing control.

  ```
  🖥️  TEAM ROOMS — 2 live of 5

     ●  powerflow       armed · 1 watcher                      live
     ●  zavoya          armed · connector Ready                live
     ○  belief-index    connector Ready · not armed
     ○  Hutano          connector Running · not armed
     ⚠  Hutano-360      connector only — no config in this repo
  ```

  **A room is three independent things, and this command refuses to merge them:** a wake
  connector (a Scheduled Task), a boot-scoped arm stamp, and a live `teamchat-wait` process.
  Any one alone does nothing. Collapsing them into a single "on/off" is precisely why a room
  was impossible to reason about — you could not tell whether anything would happen, and so
  could not tell whether stopping it had worked. **Live** is the derived, honest answer to
  *"will an agent actually wake up?"*, and the detail view shows all three states with the
  reason for each.

  `team-room stop <name>` disarms **and** ends the watcher. `team-room start <name>` re-arms
  a room you set up earlier — arming is boot-scoped by design, so a room armed yesterday is
  correctly inert today and has to be re-armed deliberately.

  **Everything fails closed.** An unreadable stamp, a malformed stamp and a stamp from a
  previous boot all read as *disarmed*, each with its own reason. Rooms whose scheduled task
  exists but whose config does not are surfaced with a warning rather than hidden — an
  invisible orphan is the state that started this. And `Stop-TeamRoomWatcher` re-verifies the
  process is still a `teamchat-wait` immediately before signalling: PIDs are reused, and this
  runs after a confirmation a human may have taken time over.

- ⚡ **`pmx` — Proxmox VE as a PowerFlow command (Linux).** The node dashboard, physical
  disks, ZFS pools, guests, pending updates and SMART, without remembering which of `pvesh`,
  `lsblk -J`, `smartctl -j`, `zpool` or `journalctl -k` answers which question.

  ```
  pmx                     # node: uptime, load, memory, storage, guests, updates
  pmx disks               # every physical disk, health, and what is using it
  pmx disk sdg            # one disk in full — stable IDs, SMART, what would be destroyed
  pmx disk sdg report     # is this drive genuine?
  ```

- 🔎 **`pmx disk <sel> report` — an evidence-based answer to "is this drive fake?"** Built
  against a real counterfeit: a "4 TB SSD" whose model string was literally `SSD 4TB`, whose
  serial was six digits, whose WWN was all zeros, and which dropped off the bus twice.

  The report does not guess. It states which signals fired and what each means — zero WWN,
  generic model, short/absent/numeric serial, a drive that refuses SMART, a size that
  disagrees with itself, reallocated/pending/uncorrectable sectors, media errors, kernel I/O
  errors. **`-Write` saves the bundle** (`report.md`, raw SMART, kernel log, identity JSON,
  tarballed), because a refund request should be a file you attach, not a story you tell.

### Fixed

Six defects below were found by **executing** the Proxmox code rather than reading it. The
component layer never touches an OS API — that is PowerFlow's architecture rule — so all 626
lines of it run on Windows against a faked adapter; and the Linux adapter reaches the OS
through `& smartctl` / `& lsblk`, which PowerShell resolves to a *function* before a binary,
so its parsers run against recorded tool output. The first two were **total failures of the
entire `pmx` subsystem on a real host**, and both had passed a green static-check suite.

- 💥 **`pmx` could not list a disk at all — `$matches` was used as a local.** `Get-PmxStableIds`
  did `$matches = @()` and then ran `-match` inside its loop. `$matches` is a PowerShell
  **automatic** variable that every `-match` overwrites with a Hashtable of capture groups, so
  the next `$matches += $path` threw *"A hash table can only be added to another hash table"*
  and aborted `Get-ProxmoxDisks` — and with it `pmx`, `pmx disks`, `pmx disk <x>`, everything.
  It fired on any host whose `/dev/disk/by-id` contains a `*-partN` link, which is all of them.
- 💥 **`Get-PmxBlockDescendants` recursed forever.** `lsblk` omits `"children"` entirely for
  every leaf partition and every unpartitioned disk, and **`@($null)` is a one-element array,
  not an empty one** — so the loop ran once with `$child = $null`, recursed on `$null`, and
  ended in *"The script failed due to call depth overflow"*. Same blast radius: every disk view.
- 🏷️ **Every `pmx disk` view printed `Capacity testblocked`.** `'{0,-12}'` is a *minimum* width
  and .NET never truncates, so the one label longer than 12 characters emitted no padding and
  no separator. The format string now carries an explicit trailing space, so a long label
  stays readable instead of merging into its value.
- 📛 **The destructive prompt documented the wrong token.** Two user-facing strings promised
  *"typed serial confirmation"* while the gate demands `DESTROY <by-id leaf>` — and the serial
  was printed two lines above the prompt, so the wrong token was the one under the user's eyes.
  A serial names a *product*; the by-id leaf names *this device*. The prose now matches.
- ⌨️ **Pressing Enter to back out of the destructive prompt threw a raw .NET exception.**
  `Read-Host` returns `''`, which a `[Parameter(Mandatory)][string]` refuses, so the most
  likely way to abort produced `ParameterBindingValidationException` instead of the designed
  refusal. It failed closed — but mid-destructive-flow it reads as a malfunction, and the
  reflex when a tool looks broken is to run it again. Now it cancels and says so.
- 🔐 **The last gate was culture-sensitive, not ordinal.** PowerShell's `-cne`/`-ceq` are
  case-sensitive but *culture*-sensitive, and culture comparison gives zero weight to
  characters like `U+00AD` soft hyphen and `U+200B` zero-width space — so a pasted phrase
  containing one compared **equal** to the real one. Confirmed on pwsh 7.5 for three separate
  zero-width characters. The phrase check and all five identity re-checks (serial, size,
  major:minor, diskseq, WWN) now use `[StringComparison]::Ordinal`.
- 🎨 **`ls` broke end-anchored pipelines on Linux.** PowerFlow forced `lsd`'s colour and icons
  on unconditionally, so an invisible ANSI reset was appended after every filename. The
  listing *looked* right — but `ls -l /dev/disk/by-id | grep -E 'sdg$'` found nothing, and
  failed by reporting no such entry rather than by looking broken. Both call sites now pass
  `--icon=auto --color=auto`: full decoration at an interactive prompt, plain text into a pipe
  or a file, which is what GNU `ls` has always done. Covered by a Linux CI regression test
  that lists a **directory** — lsd colours those, so the test genuinely fails on the old code.
- 🧨 **The Proxmox capacity test could never run.** It asked the user to type one phrase and
  the adapter compared against a different one, so the confirmation never matched and the
  probe was unreachable. Both sides now use the same `DESTROY <by-id-leaf>`.
- 🛡️ **The capacity test's identity guard always tripped.** The expected WWN was not passed
  through, so the pre-flight re-check compared the disk's real WWN against nothing and
  reported *identity changed* every time. Now passed — the guard protects instead of blocking.
- 🐛 **`$matches` used as a local variable in two Proxmox renderers.** `$matches` is a
  PowerShell *automatic* variable that every `-match` overwrites; the disk resolver and the
  guest list were reading whatever the last regex had left behind. Renamed to `$hits`.
- ✅ **CI could not see the Proxmox or team-room contracts.** The adapter-parity gate matches
  contract names from a hardcoded list, so a function present on only one platform would have
  shipped and exploded at runtime on the other. All 13 Proxmox and 4 team-room names added.
- 🧹 Dead node lookup removed from `Get-ProxmoxUpdates`.
- 🔒 `pmx help` now works **before** the Proxmox check, so the help text is readable on the
  laptop you are reading about the host from.

- 📄 **f3probe's own verdict was printed and thrown away.** `"Bad news: The device is a
  counterfeit of type limbo"` and the *Usable* vs *Announced* size block are the artefacts the
  whole refund workflow exists to produce; they are now captured and returned as `Output`,
  matching `Start-ProxmoxSmartTest`. Also pinned `$PSNativeCommandUseErrorActionPreference`
  for that call — a counterfeit exits 102, which is a *success* here, and a user whose session
  sets `ErrorActionPreference = 'Stop'` would otherwise be told "device state is unknown"
  about a probe that completed correctly.
- 🧹 **The evidence bundle asserted `"Health":"UNKNOWN"` next to a `smart.txt` reporting
  PASSED.** The disk list is fetched with `--skipsmart 1`, so Proxmox never runs smartctl for
  it and returns the literals `UNKNOWN`/`N/A` for every disk, forever. Both fields had zero
  consumers and are gone; real health comes from `Get-ProxmoxSmartInfo`.

### Changed

- 🛡️ **New CI gate: no automatic variable may be used as a local.** This class produced four
  separate bugs in this repository, one of which shipped past a green test run. Assigning to
  `$matches`, `$args`, `$input`, `$error`, `$host`, `$PID` and friends now fails the release;
  *reading* `$matches` straight after a `-match` is correct and stays allowed. Two pre-existing
  `$input = Read-Host` locals (in `git/release.ps1` and `navigation/bookmarks.ps1`) were
  renamed so the gate can be strict.
- 🧪 **New CI gate: the Proxmox adapter parsers run against recorded `smartctl`/`lsblk`
  output.** CI is not a Proxmox node, but the parsers are pure once the tool output is in
  hand, so the external commands are shimmed as functions and the real adapter bodies execute.
  Both total-failure bugs above are pinned by name. `f3probe` is never defined there, so the
  destructive path cannot run even by accident.
- 📖 The `ls` pipeline CI check no longer claims to prove more than it does: it exercises the
  piped path only, so its message now says exactly that.
- `docs/proxmox.md` and the new design notes carry placeholder addresses only — no real host
  IP appears in the repository. `docs/plan/proxmox/powerflow-pmx.md` is marked **superseded**,
  since it still describes the serial-based confirmation that was deliberately replaced.

### Known limits

- `pmx guests` counts guests **cluster-wide** (`/cluster/resources`) while the dashboard's
  storage line is node-scoped. Invisible on a single node, wrong on a cluster.
- `pmx disk <dev>` enumerates disks three times and walks `/proc/*/mountinfo` for one
  read-only view. Slow on a many-disk or LXC-heavy host, not incorrect.
- `Get-PmxMountNamespaceCheck` compares a whole-disk `major:minor` against mountinfo's
  *partition* `st_dev`, so it cannot fire; the case it would catch is already refused a line
  earlier. It is redundant rather than fail-open — but it is not a safety layer.

## [3.15.0] - 2026-07-29

### Added

- 🎚️ **Memory levels — `pc-whoami -ram` is now a map, not a list.** Listing every program at
  once meant 167 rows, which is unreviewable; an unreviewable list is exactly what should not
  sit near a kill action. The bare command now answers *"where is my memory?"* in five rows:

  ```
  🧠 MEMORY — 167 programs, 24 GB in use of 32 GB

     huge    1 GB and up        5 programs     13 GB   ██████████████████████
     large   250 MB – 1 GB     10 programs      6 GB   ██████████
     medium  50 – 250 MB       28 programs      3 GB   █████
     small   10 – 50 MB        69 programs      2 GB   ███
     tiny    under 10 MB       55 programs    239 MB
  ```

  Then `pc-whoami -ram huge` opens that level — six rows, and it holds 13 of the 24 GB in use.

  **The boundaries were measured, not guessed.** Equal-count bands were tried first and the
  real distribution rules them out: memory is extremely concentrated — the top 5 program groups
  (3% of the list) held 56% of all RAM, while 76 groups under 25 MB held 2.6% between them.
  Five equal slices of ~33 would have put a 6 GB editor and an 86 MB helper in one band, and
  left the bottom two bands as dozens of sub-18 MB entries. Scale bands keep the levels people
  act on — `huge`, `large` — short enough to read at a glance, which is precisely what limits
  blast radius. Levels are half-open `[min, max)` so every program lands in exactly one, and
  the level totals reconcile to the whole population.

  `-min N` remains as the custom cut-off in GB, for when a preset is not the cut you want.

### Removed

- 🔁 **`--ram` is retired**, one release after it shipped. The named levels say the same thing
  more precisely: `-ram small` (10–50 MB) and `-ram tiny` (under 10 MB) replace "everything
  below 0.5 GB", and two overlapping ways to ask one question is clutter. Running `--ram`
  prints what to use instead rather than failing.

## [3.14.0] - 2026-07-29

### Added

- 🔍 **`pc-whoami -ram <name>`** — drill into one program and see its processes individually,
  each with **its command line**. That is the whole point: eight rows all called `java` are
  useless, and only the command line says which one is the runaway.

  ```
  🧠 java — 8 processes · 5 GB total

     31284       1 GB   3.1%   up 2d 4h
                 java -Xmx4g -jar build/libs/service.jar --port 8081
     18220     742 MB   2.3%   up 6h 12m
                 java -Didea.paths.selector=… gradle-daemon
  ```

  From here you can close things, with the scope you choose:
  - **Enter** closes the selected **process**; the confirmation is that PID typed back —
    specific to the one process, where a program name would be equally true of the others.
  - **ctrl-a** closes the **whole program**, warned harder because the blast radius is every
    window at once. Protected processes and your own shell are **filtered out** rather than
    blocking the action, so "close all pwsh" closes the other shells and leaves yours running,
    and it says so before you confirm. Results report per-PID ("Closed 6 of 8").

- 🔎 **`pc-whoami --ram`** — the inverse: programs using **less** than the threshold. A double
  dash means "below", a single dash means "at or above". The list is long by nature, so it is
  sorted biggest-first, capped at 25, and the remainder is **counted** rather than silently
  dropped. `--ram <name>` drills in exactly like `-ram <name>`.

### Changed

- 🧠 **The `-ram` overview is now read-only.** v3.13.0 let you close a whole program straight
  from that list — one keystroke ended 48 VS Code processes, which is far too blunt to sit
  against a list that long. Closing now lives only in `pc-whoami -ram <name>`, where you have
  already seen every process and its command line before choosing.

### Security

- 🔒 **A wildcard could have turned the drill-in into a whole-session kill.** `Get-Process -Name`
  is wildcard-enabled, so `pc-whoami -ram *` listed **all 529 processes** on the test machine —
  **428 of them killable**, including `explorer`, `dwm` and the terminal itself — and `ctrl-a`
  then offered to end them behind a confirmation of *"type the program name"*, where the program
  name **is `*`**. One asterisk, the same character just typed as the argument. Patterns are now
  refused with an explanation, and both adapters match the name **literally** so the contract
  cannot glob even when called directly. (This also removes a crash: an unbalanced `[` threw a
  terminating `WildcardPatternException` that `-ErrorAction SilentlyContinue` does not suppress.)

### Fixed

- 🐛 **`pc-whoami -ram java` used to crash.** With no positional parameter, `java` bound to
  `[int]$days` and the command died with *"Cannot convert value 'java' to type System.Int32"*.
  It now takes a program name. A second positional slot exists because PowerShell has no
  double-dash switch syntax: it parses `--ram` as the literal string `"--ram"` and hands it to
  position 0, which previously left `--ram java` with nowhere to put `java` (*"a positional
  parameter cannot be found"*).
- 🐛 **A recycled PID could have been killed.** Rows are captured before the picker and the
  prompt, so a listed process could exit and the OS reuse its number in that window. Identity
  (name **and** start time) is now re-verified immediately before every kill, in both the single
  and group paths — a reused PID never has the original's start time.
- 🐛 **Truncation made the drill-in useless in its main case.** Command lines were cut from the
  head, and `java` processes share a long identical prefix (JVM path, `-classpath` blob) — so
  eight genuinely different processes rendered as eight byte-identical rows, in exactly the
  situation the view exists to solve. It now trims from the **middle**, keeping the tail where
  the jar, main class and port live.
- ⏱️ **Uptime was rounded up.** `[int]` rounds rather than truncates, so a process up 1d 18h
  printed as `2d 18h`.
- 🔢 **`ctrl-a` promised more than it does.** The header counted every row ("closes ALL 8") while
  the action filters out system-critical processes and your own shell; it now states what will
  actually be closed ("closes 6 of 8 — system-critical and this shell stay"). The success line
  likewise reports only the memory of processes it **actually** closed, not the whole group's.
- 🐧 **Linux session processes are protected**, for the same reason `svchost` is on Windows:
  `Xorg`, `Xwayland`, `gnome-shell`, `plasmashell`, `kwin_*`, `mutter`, `sway`, `Hyprland` and
  the display managers hold real memory, sort high in a memory list, and killing one takes the
  desktop down rather than freeing anything.
- ❓ **Two-word program names** (`Memory Compression` is a real one) were silently split by the
  second positional slot; PowerFlow now shows the quoted form instead of reporting "not running".
  A bare `pc-whoami java` — no `-ram` — used to print the full dashboard and ignore the word
  typed; it now drills in.

## [3.13.0] - 2026-07-27

### Added

- 🧠 **`pc-whoami -ram`** — what is actually holding your memory, and a way to close it:

  ```
  🧠 MEMORY — programs using 0.5 GB or more

     Code                     6 GB   18.4%   48 processes
     java                     5 GB   14.4%   8 processes
     msedgewebview2           2 GB    4.9%   32 processes
     svchost                  1 GB    3.3%   86 processes   🔒 system-critical
     pwsh                   638 MB      2%   6 processes   ← this shell
  ```

  **Grouped by program, not by PID** — that is the whole point. VS Code runs 48 processes on
  this machine, each far under any sane threshold while the app holds 6 GB; a per-process list
  would print "Code 180 MB" forty-eight times and bury the answer. Rows show the share of
  installed RAM and sort biggest-first. `-min N` moves the threshold (default 0.5 GB).

  At a terminal with fzf it then offers a picker to close one. Three safeguards, because this
  is a kill and not a polite close:

  - **System-critical programs are refused outright.** Ending `lsass`, `csrss` or `wininit`
    bugchecks Windows instantly; `svchost` is refused too — 86 processes holding ~1 GB sorts
    it high in a memory list, right next to a kill action, and ending it takes down networking,
    audio and update at once. On Linux, PID 1 is protected *whatever it is called*, along with
    kernel threads and the systemd/dbus plumbing.
  - **The shell you are typing in is refused**, and marked in the list.
  - **Confirmation is the program's name typed back**, after showing the process count, the
    memory and every PID — and the result reports per-PID ("Closed 3 of 4"), because a group
    can partially fail when a process exits on its own or belongs to another user.

  The picker never opens unless there is a human at a terminal — piped, scripted or CI runs
  print the table and stop, so a destructive prompt can never appear where nothing can answer.

## [3.12.1] - 2026-07-27

### Changed

- 🔌 **`pc-whoami`: the storage headroom row is labelled `Ports`, not `Bays`.** A *bay* is a
  mounting position in the case; that row counts connectors on the **motherboard**, so
  "Bays … SATA 6 of 6 free" read as "six places I can put a drive" — which the board cannot
  promise, since you also need a free bay and a spare PSU lead. Two limits SMBIOS genuinely
  cannot express are now documented beside the code rather than implied away: many boards
  **mux M.2 against specific SATA ports** (populating an M.2 can switch a SATA port off), and
  the declared connectors are what physically *exist*, not what is currently *enabled* —
  the board manual's storage table remains the authority.

### Fixed

- 💾 **Zero-size block devices are no longer listed as drives.** Hypervisors and empty card
  readers expose placeholder devices; a Linux run surfaced `Virtual Disk · 0 GB`. A device
  that holds nothing does not get a row, on either platform.
- 💾 **Sub-gigabyte drives no longer render as "0 GB".** The drive-size formatter had no MB
  branch, so a 107 MB volume displayed as `0 GB`. Small drives are still real drives — a USB
  stick belongs in the list, correctly sized (`388 MB`).

## [3.12.0] - 2026-07-27

### Added

- 💾 **`pc-whoami` now reports your drives** — one row each, with what the drive *is*, how
  big it is, and how much is left:

  ```
  Disk     Samsung SSD 970 EVO Plus 1TB · 932 GB · M.2 NVMe SSD · 131 GB free on C:
  Disk     WD My Passport 25E1 · 1.8 TB · USB HDD · 686 GB free on E: · external
  ```

  SSD vs HDD comes from the OS itself (Windows `MediaType`; on Linux the kernel's
  rotational flag), and the **interface** — NVMe / SATA / USB — is what actually separates a
  modern M.2 from an old 2.5" SATA drive. A spinning disk shows its **RPM** when the drive
  reports one. Form factor is *inferred from the bus and labelled as such* (NVMe ⇒ M.2,
  SATA SSD ⇒ 2.5"), because `Get-PhysicalDisk.FormFactor` is blank on real hardware — there
  is no API answer to read, and a spinning SATA disk could be 3.5" or 2.5" with no way to
  tell, so it gets its RPM instead of a guess.

  The boot drive leads, external drives are marked and sort last, free space is attributed
  per drive (via partitions, not a machine-wide total), and a drive under 10% free earns a
  warning pointing at `installed-apps`. Drives are keyed by device ID, never by name — this
  machine has two identically-named NVMe SSDs that grouping by name would have merged.

- 🔌 **Upgrade headroom, read from the motherboard.** How many ports and slots are actually
  free, from the board's own SMBIOS records rather than a hardcoded database of models:

  ```
  Bays     M.2 2 of 4 free · SATA 6 of 6 free
  Slots    PCIe 2 of 3 free · RAM 0 of 4 slots free (max 128 GB)
  ```

  M.2 sockets and SATA ports come from SMBIOS Type 8 port connectors — Wi-Fi/CNVi M.2 keys
  are excluded (they take a radio, not a drive), and SATA connectors are counted from their
  paired designators, since vendors label them `SATA6G_12` for ports 1 *and* 2. PCIe slots
  come from Type 9, which carries a real Available/In-Use flag. Occupancy is counted from the
  drives actually attached, because SMBIOS describes the board, not what is plugged into it.
  On Linux this needs `dmidecode` (hence root, or `sudo -n` which never prompts) and says so
  when it has no access; the drive list itself needs no root.

## [3.11.0] - 2026-07-27

### Added

- 🎮 **`pc-whoami` now reports your GPU** — every real display adapter, on its own row, with
  its full product name. A machine with both an integrated chip and a card shows both,
  labelled apart, because they are different hardware:

  ```
  GPU      NVIDIA GeForce RTX 4080 · 16 GB
  iGPU     Intel UHD Graphics 770
  ```

  Two details that took real hardware to get right. `Win32_VideoController.AdapterRAM` is a
  **uint32, so it wraps above 4 GB** — a 16 GB RTX 4080 reports ~4.29 GB — so VRAM is read
  from the display-class registry key, which is 64-bit. And that same field reports *shared
  system memory* on an integrated chip, which would both invent VRAM the chip doesn't have
  and make the iGPU look discrete; only dedicated memory counts. Streaming/virtual display
  drivers (Virtual Desktop, Parsec, RDP, DisplayLink…) are filtered out, and a card whose
  driver is unhealthy is kept and **flagged** rather than hidden.

- 🧠 **RAM is a spec sheet, not just a number** — type, real speed and stick layout:

  ```
  RAM      32 GB · DDR4-3600 · 4x8GB
  ```

  The speed shown is what the modules are *running* at, not what they are rated for; when
  those differ the row warns that XMP/EXPO may be off — a real and normally invisible
  performance loss. `SMBIOSMemoryType` is used for the type because
  `Win32_PhysicalMemory.MemoryType` reports 0/"Unknown" on essentially every modern board.
  Mixed types or capacities are shown as they are rather than averaged away.

- 🔧 **Motherboard row.** `Get-FirmwareInfo` had carried the board vendor and model since
  v3.4.0 — it was simply never displayed, so `pc-whoami` could tell you your BIOS version
  without telling you which board it was for:

  ```
  Board    ASUS ROG STRIX Z690-A GAMING WIFI D4
  ```

  On Linux this needs no root (`/sys/class/dmi/id` is world-readable). Serial numbers are
  deliberately not read or shown.

  Linux gets the same three rows: GPUs via `nvidia-smi` (authoritative name and VRAM) then
  `lspci`, preferring the bracketed product name (`Navi 31 [Radeon RX 7900 XTX]` →
  "AMD Radeon RX 7900 XTX"). Integrated vs discrete is decided by **PCI topology**, not
  vendor — AMD ships both APUs and cards, so "AMD ⇒ discrete" would mislabel every Ryzen
  iGPU; bus 00 is the root complex where integrated graphics live. RAM type/speed comes from
  `dmidecode`, which needs root, so it is attempted as root or via `sudo -n` (never
  prompting) and otherwise reports the size with a plain reason why there is no more.

### Changed

- 🖥️ **`pc-whoami`: uptime moved to its own row** (`Up`), since RAM now carries type, speed
  and layout. Vendor names are shortened (`ASUSTeK COMPUTER INC.` → `ASUS`) and `(R)`/`(TM)`
  are stripped from CPU and GPU names.

## [3.10.0] - 2026-07-27

### Added

- 🚀 **`start-folder`** — one list of everything that runs at login, and one place to
  change it. The Startup folder is buried (`shell:startup`, or six levels into AppData)
  and it is only *part* of the story: on Windows most autostart entries live in the
  registry `Run` keys. On the machine this was built against, the folder held **one** item
  while the Run keys held **thirteen**.

  ```
  start-folder              # picker: Enter toggles · ctrl-d deletes · ctrl-o opens
  start-folder list         # plain print (also what pipes get)
  start-folder add <path>   # add a program to your Startup folder
  ```

  **Enter toggles rather than deletes**, because "stop this starting up" is what people
  actually want and it is completely reversible. Windows keeps the entry and flips the
  `StartupApproved` flag — the same mechanism Task Manager uses; Linux keeps the
  `.desktop` file and clears `Hidden=true`. Deleting is a separate confirmed key that
  shows the full command first, since a removed registry `Run` value cannot be restored.

  Crucially the list tells the **truth about state**: an entry can sit in `Run` yet be
  disabled by flag, so reading the key alone would report it as starting up when it does
  not. Every row is joined against `StartupApproved` (Linux: `Hidden`). Linux entries are
  XDG autostart; a system entry is shadow-copied into your autostart directory rather than
  edited, because the package owns the original.

### Changed

- ⚙️ **`pwsh-config` now works on Windows — it applies the change instead of telling you
  what to run.** Previously the Windows path printed "change these in Settings, or with
  cmdlets like `Set-TimeZone` / `Rename-Computer`", which is a printed man page, not a
  tool. Timezone, regional format, hostname and network time sync are now read from the
  machine and **set** by PowerFlow, with a single UAC prompt for the machine-wide ones
  rather than a refusal. Keyboard stays Linux-only on purpose: a Windows layout is a
  property of the input-language list, and a wrong value can leave you unable to type.
  Per-setting caveats (e.g. a hostname needing a restart) now come from the adapter and
  are printed after the change.

### Fixed

- ⚙️ **`pwsh-config` refuses a value that isn't on its own list.** `Set-Culture` accepts an
  unknown culture name instead of failing — during testing it wrote a bogus `zz-ZZ`
  regional format — so both the adapter and the menu now validate against the offered
  choices before applying anything.

## [3.9.1] - 2026-07-23

### Fixed

- 🔧 **The "disable update checks" option (Windows) now actually works.** Choosing `4` on
  the PowerShell-update prompt silently did nothing since the v3.0.0 split:
  `Disable-PowerShellUpdateCheck` rewrote `$PROFILE` looking for
  `$script:CHECK_UPDATES = $true`, but that flag moved into `config/PowerFlow.settings.ps1`,
  so the replace matched nothing and the prompt returned every session. It now edits the
  settings file — matching the Linux adapter, which was already correct — so the choice
  persists.
- 🪟 **Store/MSIX PowerShell installs get honest update guidance.** winget lists MSIX
  packages, so a Microsoft Store install was misclassified as "winget-managed" and told to
  "restart your terminal" — but an MSIX package can't be swapped while any of its processes
  are running, so `winget upgrade` only *stages* the new version. PowerFlow now detects the
  Store install, explains the update applies once **every** PowerShell window is closed (or
  after a reboot), and offers the Microsoft Store as an alternative.
- ⌨️ **`pwsh-config` keyboard now works on Debian/Ubuntu.** Those distros ship no vconsole
  keymaps and manage the keyboard through console-setup / X11 layouts, so `localectl
  list-keymaps` returned nothing and the setting dead-ended with "No choices available (are
  locales generated?)" — a message that also wrongly blamed locales. PowerFlow now detects
  which model the machine uses — vconsole keymaps on Fedora/Arch (`list-keymaps` /
  `set-keymap`), X11 layouts on Debian/Ubuntu (`list-x11-keymap-layouts` / `set-x11-keymap`)
  — reads the current layout from the X11 line when the VC keymap is unset, and gives a
  per-setting hint when a list genuinely is empty.

## [3.9.0] - 2026-07-23

### Added

- ⚙️ **`pwsh-config`** — one menu to change OS settings, replacing `dpkg-reconfigure`.
  Browse every setting (with its current value shown) and pick what to change — you don't
  have to know the setting's name:

  ```
  pwsh-config          # menu: keyboard · timezone · locale · hostname · time-sync
  pwsh-config kb       # jump straight to one (kb/tz/loc/host/sync also work)
  ```

  Each pick opens an fzf list (or a prompt), and the change is applied with `sudo`. Built
  on **systemd** (`localectl` / `timedatectl` / `hostnamectl`), so it behaves the same on
  Fedora, Debian, Ubuntu, Arch and openSUSE — unlike `dpkg-reconfigure`, which is
  Debian-only and silently does nothing when debconf has no dialog frontend (the original
  "I ran it and nothing happened"). Adding a new setting later is a single row in the
  adapter — the menu picks it up automatically.

  On Windows there's no systemd; the command says so and points at Windows Settings /
  `Set-TimeZone` / `Rename-Computer`.

- 📖 **`pwsh-h` is now a manual you read**, with the searchable browser one flag away.
  Plain `pwsh-h` prints a quiet, grouped reference — the whole command set folded into a
  handful of chapters (Navigation · Files · Git & GitHub · Learn Linux · System & Disk ·
  Setup & Config) — meant to be scrolled top to bottom like a page. The interactive fzf
  finder that used to be the default moved to **`pwsh-h -a`** (and **`pwsh-help -advanced`**,
  a new long alias). Filtering is unchanged: `pwsh-h git`, `pwsh-h chmod`. Both views still
  render from the command registry, so neither can drift from the code.

### Changed

- 🌐 **`pwsh-config` locale** now shows the bare value (`en_US.UTF-8`) instead of
  `LANG=en_US.UTF-8`, matching every other setting and the picker's own choices.

### Fixed

- 🌐 **`pwsh-config`** no longer lets you pick a setting it then refuses to apply: the menu
  and its prompts now agree on what counts as an interactive terminal, so `pwsh-config kb`
  in a non-tty context reports "run it in an interactive shell" instead of a misleading
  "Cancelled." A hostname typed with a leading `-` (or surrounded by spaces) is now passed
  through correctly rather than being read as a flag.

### Security

- 🔒 **Privacy scrub.** Replaced remaining occurrences of a real username used as example
  text with the `you` placeholder — across the Linux lessons (`chown`/`id`/`groups`/`getent`
  output), the teaching layer, two code comments, this CHANGELOG's historical `[3.3.0]`
  section, and a few planning docs. Also **untracked `.claude/settings.local.json`** (a
  machine-local editor permissions file that had been committed, leaking a local path) and
  added a `.gitignore` so it can't return. The v3.6.1 scrub only covered the `srv`
  `user@ip` examples; this finishes the job for the shipping tree.

---

## [3.8.0] - 2026-07-21

### Added

- 🐚 **`pwsh-exit`** — step out to bash **without closing your SSH session.** With
  `--auto-login` on, PowerFlow is your login shell — the `~/.bashrc` hook runs `exec pwsh`,
  which *replaces* bash — so a plain `exit` ends the whole connection (there is no bash
  underneath to fall back to; that's why `exit` disconnects you). `pwsh-exit` starts one:
  you land at a bash prompt with the connection still up, PowerFlow stepped aside. `pwsh`
  brings it back, `exit` from that bash ends the session. Linux only — on Windows PowerFlow
  isn't your login shell, and the command says so.

---

## [3.7.0] - 2026-07-21

> 🎨 **The prompt and `ls` finally have their font**, and starting PowerFlow on login is
> now one short word.

### Added

- 🎨 **A Nerd Font is now actually installed.** Starship and lsd draw with Nerd Font
  glyphs; without one you got tofu boxes or — on Fedora — Chinese characters from CJK
  fallback, with lsd's icons overlapping filenames. The README had claimed "FiraCode Nerd
  Font auto-installed" for years; **nothing ever installed it, on any platform.** Now it
  does: Scoop's nerd-fonts bucket on Windows, a direct download to `~/.local/share/fonts`
  + `fc-cache` on Linux — tracked in the manifest so uninstall removes it (but never a
  font you already had). The **Mono** variant, deliberately — single-cell glyphs are what
  stop lsd's icons from encroaching on filenames.

  - **`pwsh-font`** — install it (if missing) and print the one step no tool can do for
    you: pointing your terminal emulator at the font. `pwsh-font -status` just reports.

- 🔑 **`--auto-login`** — a short alias for `--login-shell auto`. Start PowerFlow on login
  straight from the install one-liner:
  ```bash
  curl -fsSL …/install.sh | bash -s -- --auto-login
  ```

- 🔑 **`pwsh-autologin`** — turn login-launch on or off from inside a running session, with
  no installer re-run. `pwsh-autologin` enables it, `pwsh-autologin off` disables it,
  `pwsh-autologin status` reports. It writes the **byte-identical** guarded `~/.bashrc`
  block the installer does. On Windows there is no login-shell hook to toggle (pwsh always
  loads `$PROFILE`), and the command says so rather than pretending.

### Fixed

- 🔒 **The login hook now survives a *broken* pwsh, not just a removed one.** The guard
  previously only checked `command -v pwsh` (does it exist on PATH). A pwsh that exists but
  crashes on start — the classic missing-ICU case the installer already guards against
  elsewhere — would `exec pwsh`, crash, and terminate the session, re-crashing on every
  fresh login: an effective lockout on a headless box. The guard now also runs
  `pwsh --version`, so a broken pwsh falls through to bash. Applies to both
  `install.sh --auto-login` and `pwsh-autologin` (they write the identical block).

- 🔒 **`pwsh-autologin off` can't eat your `~/.bashrc`.** Removal now only deletes a
  marker→`fi` block that actually contains `exec pwsh`, so a comment of yours that merely
  mentions the hook — or a `~/.bashrc` where the marker never really wrote a hook — is left
  untouched. The installer's own `sed` removal was hardened the same way (framed-comment
  anchor, CR-tolerant).

- 🔒 **A failed dependency install is no longer recorded as PowerFlow-owned.** The manifest
  used `(-not $preExisting) -or $weOwnIt`, which marked ownership whenever a tool/font was
  merely *absent* at the start — even if the install then failed. On Windows that could
  make uninstall remove a font you later installed yourself. Ownership is now recorded only
  on an actual successful install (or a prior owned record).

- 🎨 **Font detection matches the Mono variant specifically.** A pre-existing non-Mono
  `FiraCode Nerd Font` no longer counts as "installed" — otherwise the Mono variant that
  actually fixes lsd's icon overlap would never get installed.

  *(These four were found by an adversarial review pass over the feature before release.)*

---

## [3.6.1] - 2026-07-19

### Fixed

- 🔒 **Example text no longer contains a real username and server address.** The `srv`
  hints, examples, README, CHANGELOG and logs used a genuine `user@ip` where a
  placeholder (`you@192.168.1.50`) teaches identically. The v3.6.0 archive shipped
  before the scrub, so this release re-cuts from the cleaned tree. The release
  checklist now greps the staged diff and description for real IPs/usernames before
  every cut.

---

## [3.6.0] - 2026-07-19

### Fixed

- 🚨 **The documented Windows install was broken.** `irm …/install.ps1 | iex` died with
  *"Cannot bind argument to parameter 'Path' because it is an empty string"* right after
  printing the install location. Under `iex` there is **no script file**, so
  `$PSScriptRoot` is empty, and the local-checkout probe fed that emptiness to
  `Join-Path`. Guarded — a no-file context now falls through to the download path, which
  is what the one-liner always meant. Reproduced against the published v3.5.0 asset in a
  sandboxed `$PROFILE`; verified fixed the same way (download → full tree → manifest).
  The release checklist gains the Windows twin of the `curl | bash` item: the piped form
  of an installer is the *documented* form, and must be exercised as such.

### Added

- 🌐 **The `srv` picker is now a manager, not just a launcher.**

  ```
  Enter    connect          ctrl-d   delete (confirms first)
  ctrl-r   rename           Esc      close
  ```

  After a delete or rename the picker reopens with fresh statuses. And
  **`srv rename <old> <new>`** exists as a command too — the record travels intact
  (host, port, added date, **last seen**), which is the whole reason rename beats
  `rm` + `add`: re-adding would re-probe and lose the history that tells you when an
  offline server was last alive.

---

## [3.5.0] - 2026-07-19

> 📖 **pwsh-h is no longer a hand-drawn wall — it is generated, browsable, and cannot
> drift from the code.** Plus: 🌐 **`srv` — named SSH connections with live status.**

### Added

- 🌐 **`srv` — servers by name, not by memorised IP.**

  ```
  srv add proxmox you@192.168.1.50    tested before saving
  srv proxmox                            connect by name
  srv                                    fzf picker, online servers first
  srv list · srv rm <name>
  ```

  **The status check probes the SSH port, not just ping** — because the question is
  "can I ssh in?", not "is it on?". That yields *three* states, and the middle one is
  the one ping cannot see:

  | | |
  |---|---|
  | `✅ online` | the port accepts — connect |
  | `🟡 host up, ssh not answering` | machine on, **sshd down or blocked** — restart the service |
  | `⛔ offline · last seen Jul 17` | nothing answers — **go turn it on** (or the IP is mistyped) |

  `srv add` runs the same probe before saving, so a typo'd address is caught at entry;
  a genuinely powered-off server can still be saved after confirming. All prompts are
  pipe-safe (piped stdin refuses with an explanation rather than hanging — the
  installer's old bug class). Offline entries show **last seen**, the picker sorts
  online-first, ports are per-server (`user@host:2222`), and the server list survives
  uninstall like bookmarks do (`-Purge` removes it). `ssh` itself is never wrapped or
  shadowed — the coreutils principle.

### Changed

- 📖 **`pwsh-h` rewritten around a command registry.** The old menu was a 350-line wall
  of hand-padded box characters in a file far from the commands it documented. An audit
  found 4 commands missing and one row **actively false** (`ls -t` documented as "tree
  view" a full version after 3.3.0 made `-t` the GNU time-sort), and 11 rows had drifted
  off the 80-char grid from emoji-width bugs.

  Now every component declares its own commands beside their definitions:

  ```powershell
  Register-PFCommand -Name 'nav' -Aliases @('z') -Section '🧭 SMART NAVIGATION & BOOKMARKS' `
      -Synopsis 'fuzzy-find and jump to a project (4 levels deep)' -Example 'nav chess-guru'
  ```

  and `pwsh-h` renders from that data — alignment is arithmetic, sections are generated,
  and platform filtering is automatic (`del`/`mvf` appear on Linux, terminal tabs only on
  Windows, empty sections vanish).

- 🔎 **Bare `pwsh-h` opens an fzf browser** — type to filter all ~130 entries, preview
  pane shows synopsis + example + platform, Enter prints the detail view. Piped output,
  scripts, and fzf-less machines get the generated print automatically; `pwsh-h -all`
  forces it. Filtering got sharper too: `pwsh-h git` (section), `pwsh-h pc-cap` (command
  detail), `pwsh-h chmod` (routes to the lesson), `pwsh-h clipboard` (substring search
  over names *and* synopses).

- 🚧 **CI now fails a release if a user-facing command has no registration** — the
  "missing from pwsh-h" class is extinct the same way shadowed coreutils are. The gate is
  case-sensitive on purpose: PowerShell regex is case-insensitive by default, and a bare
  `[a-z]` would have swallowed every internal Verb-Noun helper into the requirement.

### Fixed

- 📝 Four commands that had quietly fallen out of the old menu (`clr`, `git-aa`,
  `removefile`, `unalias`) are documented again — by construction, this time.

---

## [3.4.0] - 2026-07-17

> 🖥️ **`pc-whoami` — the machine's vital signs on one screen.** Born from a real
> diagnosis session (CPU throttling + WHEA crashes) that took seven hand-typed
> incantations and an AI to decode. It is one command now.

### Added

- 🖥️ **`pc-whoami`** — power plan, CPU cap, hardware errors, crash dumps, BIOS age. One
  screen, triage-first: **green stays silent, every ⚠️ names the flag that drills in.**
  No hex (`0x55` renders as `85%`), no GUID aliases, no event-provider names.

  ```
  🔌 POWER
     Plan     GameTurbo (High Performance)   ⚠️ custom/OEM plan — not a system default
     CPU cap  85%                            ⚠️ full speed is being withheld
  💥 STABILITY (last 7 days)
     HW errors 4   ⚠️ the hardware itself reported faults
  ```

  - `pc-whoami -power` — every plan (custom/OEM ones flagged — stock plans are matched by
    **GUID**, because names are localised), caps decoded, AC/DC split shown only on
    machines that actually have a battery.
  - `pc-whoami -crashes` — WHEA/hardware errors, bugchecks, dump inventory.
    `-export` writes the raw evidence bundle (WHEA XML, bugcheck text, dump list) to a
    folder you can hand to whoever is helping you. `-days N` widens the window.
  - `pc-whoami -bios` — firmware version, **computed age**, board model, and the exact
    search string for updates. Deliberately no vendor-site scraping: a diagnostic tool
    should not depend on ASUS's HTML.
  - Honest degradation everywhere: an unelevated session says the minidump folder
    *"needs an elevated session to list — 0 here does not mean 0 exist"*; a container
    with no cpufreq says so instead of inventing a governor; an unreadable journal is
    *"unknown, not zero"*.

- 🔒 **`pc-cap`** — cap the CPU's maximum speed, with **guaranteed restoration**:

  ```
  pc-cap 85          cap at 85% — records the prior state to disk FIRST
  pc-cap restore     put back exactly what was recorded, verify, then forget
  ```

  Born from a real incident: a script capped a CPU at 85% "temporarily", its cleanup never
  ran, and the machine stayed throttled with no record of the original values. So:

  - The prior plan + values are written to `~/.powerflow-power-state.json` **before**
    anything changes — if the process dies mid-way, the truth is already on disk.
  - A second `pc-cap` **refuses** while a record exists: 100→85→70 must never make
    "restore" mean 85.
  - Restore **verifies by re-querying** (`powercfg` exit codes lie by omission) and only
    then deletes the record. A failed restore keeps it.
  - `pc-whoami` shows a banner for as long as the record exists — an abandoned cap
    cannot go unnoticed.

- 🐧 **Both platforms, per the architecture.** Windows: `powercfg` / WHEA / CIM /
  minidumps. Linux: cpufreq governor + `scaling_max_freq`, kernel MCE via `journalctl`,
  `/sys/class/dmi/id` for firmware (readable without root), `/var/crash`. Six new adapter
  contract functions, parity-checked by CI.

### Fixed

- 🚨 **The startup updater's "Install now" would have BROKEN the install.** It was a
  pre-2.0 relic: it downloaded **only** `Microsoft.PowerShell_profile.ps1` and overwrote
  `$PROFILE` — on the component layout that means a *new bootloader loading old
  components*, and since the version lives in `config/` (never touched), the "updated"
  install still reported the old version and **re-prompted every day, forever**.
  `powerflow-update` now runs the real installer in a child `pwsh` — full tree, manifest
  respected, ownership preserved (`-NoDeps` no longer erases the dependency records).

- 🔕 **The startup prompt can no longer hang or spam a piped shell.** With redirected
  stdin (scripts, tooling that forgot `-NoProfile`) `Read-Host` read EOF, fell through,
  and — because the fall-through branch never wrote the daily marker — the check re-ran
  on *every* load. Non-interactive loads now get one quiet line and a one-day snooze.

- 🌐 **Update checks no longer spend GitHub API quota.** The `releases/latest` redirect
  on github.com resolves the newest tag without touching `api.github.com` — the same
  anonymous API call that killed the v3.3.2 release. The API remains only as a fallback,
  with the existing 3-day cooldown on 403.

### Added (update flow)

- 😴 **Defer options that actually defer.** The prompt now offers **Install now · Remind
  me tomorrow · Snooze for a week · Turn off reminders** — the snooze marker holds a real
  date instead of only ever meaning "until midnight".

### Fixed (installer)

- 🌐 **The installer no longer dies to GitHub API rate limits.** The tarball path asked
  `api.github.com` for the latest PowerShell release; anonymous calls from shared CI
  runner IPs get 403'd, and that exact 403 silently killed the v3.3.2 release for three
  days. Three layers now: the `releases/latest` **redirect** on github.com (the website,
  not the API — resolves the tag with no rate limit), then the API **authenticated** when
  `GITHUB_TOKEN` is present (CI passes it), then a pinned known-good version, loudly, so
  an outage degrades instead of aborting. Verified on Arch — the leg that failed.

### Changed

- 🚧 **The architecture gate got stricter.** `powercfg`, `Get-CimInstance`, `Get-WinEvent`
  and `$env:SystemRoot` are now forbidden in `components/` alongside the existing list —
  the health feature routes all of them through adapters, and CI now keeps it that way.

---

## [3.3.2] - 2026-07-14 · published 2026-07-17

> Tagged Jul 14; its release run failed on a transient GitHub API rate-limit (the Arch
> leg's anonymous `api.github.com` call got a 403) and sat unnoticed for three days.
> Re-run and published Jul 17. The 3.4.0 installer no longer depends on that API call.

> 🚨 **Upgrading via `curl … | bash` was impossible.** If you already had PowerFlow, the
> installer asked a question nobody could answer, then cancelled.

### Fixed

- 💥 **`curl … | bash` could not upgrade an existing install.**

  ```
  ⚠️  A PowerShell profile already exists.
  Overwrite it? (y/n):
  ❌ Installation cancelled
  ```

  Two bugs, stacked:

  1. **It was asking about its own profile.** The check was `Test-Path $profilePath` — any
     profile at all. But if PowerFlow is already installed, that profile *is PowerFlow's*.
     This is an **upgrade**, and asking "overwrite it?" is asking whether you would like to
     install the thing you just asked to install. It now recognises its own manifest and
     simply says `🔄 PowerFlow v3.3.1 is already installed — upgrading it.`

  2. **`Read-Host` cannot be answered through a pipe.** In `curl … | bash`, stdin is the
     pipe curl already drained, so `Read-Host` reads EOF and returns `""`. `"" -ne 'y'`, so
     the install cancelled — **it could never have succeeded that way**, and it never said
     why. When there is no terminal, it no longer pretends to ask: it explains, and gives
     you the exact command (`| bash -s -- --yes`).

- 💥 **The installer exited 1 after succeeding.** With no `--yes`, `install.sh` prompted for
  the login-shell choice. Piped, `read` hits EOF and returns non-zero — and under
  `set -euo pipefail` that killed the installer **after** it had already printed
  `🎉 PowerFlow installed!`. A successful install that reports failure is a good way to make
  someone distrust an installer that worked. It now skips the question when there is no
  terminal (`[[ ! -t 0 ]]`), leaves your login shell untouched, and tells you how to enable
  it (`--login-shell auto`).

- 📖 **The uninstall instructions were wrong.** They were Windows-only, told you to
  `Remove-Item $PROFILE` by hand — which bypasses the manifest, orphans the component tree
  and the dependencies, and destroys the only record of which tools were *yours* — and had
  no Linux section at all. Rewritten. The installer now also prints the uninstall command
  when it finishes.

  Note that **`bash install.sh --uninstall` only works if `install.sh` is on disk**, and the
  documented install (`curl … | bash`) leaves no file behind, so it fails with
  `No such file or directory`. Use `powerflow-uninstall`, or
  `pwsh -NoProfile -File ~/.config/powershell/uninstall.ps1`.

---

## [3.3.1] - 2026-07-14

> The last member of the family that produced 3.3.0's `touch` / `rm -rf` / `mkdir` bugs.

### Fixed

- 💥 **`mv a.txt b.txt` silently did nothing on Windows.** The most basic operation in any
  shell. PowerFlow's `mv` is a cut/paste workflow (`mv <file>` holds it, `mv-t` pastes),
  so with two arguments it joined them into the single filename `"a.txt b.txt"`, found no
  such file, and gave up without a word. `mv report.pdf ~/Documents/` did nothing either.

  **One argument still cuts. Two or more is now a real move.**

  ```
  mv old.txt new.txt          rename
  mv report.pdf ~/Documents/  move into a folder
  mv a.txt b.txt dest/        move several into a directory
  mv -f src dst               overwrite without asking
  mv -n src dst               never overwrite

  mv belief-index             ✂️  still cuts — then navigate, then mv-t
  ```

  Overwriting **prompts unless `-f`**, which follows PowerFlow's `rm` rather than GNU
  (GNU clobbers silently). Consistency inside PowerFlow beats strict parity, and safety is
  the right direction in which to differ.

  Guarded against the obvious ways this goes wrong: `mv same.txt same.txt` refuses instead
  of deleting the file; `mv f.txt notadir/` refuses rather than creating a stray *file*
  called `notadir`; and `mv my report.txt` — an unquoted name with a space — still **cuts**
  `my report.txt`, because that reading is only chosen when it is the unambiguous one (the
  joined name exists and the first word does not). `mv a.txt b.txt` is unaffected.

  *(Windows only — on Linux `mv` has always been the GNU binary. PowerFlow's version, which
  is exposed there as `mvf`, gains the same move form.)*

---

## [3.3.0] - 2026-07-14

> 🐧 **PowerFlow now behaves like a real shell on Linux — and teaches you Linux while you
> use it.**
>
> **Includes everything from 3.2.0**, which was tagged but never published — its release
> workflow failed and the fixes for that failure are in this release. Upgrading from 3.1.x
> gets you both.

### Fixed

- 🚨 **`touch` DESTROYED existing files on Windows.** Read that again.

  ```powershell
  function touch { param($f); New-Item -ItemType File -Path $f -Force }
  ```

  `New-Item -Force` on a file that **already exists** truncates it to zero bytes. So
  `touch README.md` — a completely ordinary thing to type — silently emptied README.md.
  Verified: a 42-byte file, `touch`ed, came back 0 bytes with its contents gone.

  GNU `touch` never does this. It updates the *timestamp*; creating the file is what it
  does only when the file is **absent**. That is now what PowerFlow's does, and an
  existing file is never rewritten. `-c` (never create) is supported.

  *(Windows only — on Linux `touch` has always resolved to the GNU binary.)*

- 💥 **`rm -rf <dir>` HUNG THE SHELL on Windows.** `rm` declared `param([switch]$f)`, so
  `-rf` matched nothing, fell through into the *filename* list, and `-f` was never seen.
  The confirmation prompt then fired and `Read-Host` blocked — forever, in any
  non-interactive context. `mkdir -p a/b/c` threw outright (*"the parameter name 'p' is
  ambiguous"*). Both are the same root cause as the `ls` bug below: **a `param()` block
  makes PowerShell bind `-r`/`-p`/`-f` as parameter names.**

  `rm`, `mkdir`, `touch` and `rmdir` now hand-parse `$args`, so GNU flags work as written:

  | | |
  |---|---|
  | `rm -rf node_modules` | recursive + force, no prompt |
  | `rm <dir>` (no `-r`) | **refuses**, exactly like GNU — a typo'd path should not take a tree with it |
  | `mkdir -p src/components/ui` | creates the whole chain |
  | `touch -c maybe.txt` | bump the timestamp, but never create |
  | `rm -- -rf` | delete a file genuinely *named* `-rf` |

  Bundled shorts (`-rf`), long flags (`--recursive`), and `--` all work.

- 💥 **`mkdir` rejected digits and slashes.** Its validation was `^[a-zA-Z ._-]+$`, so
  `mkdir v2` **threw** (a digit), and `mkdir src/app` **threw** (a slash). It also joined
  its arguments with spaces, so `mkdir a b` produced a single directory named `a b`. Now:
  one directory per argument, and only characters the *filesystem* actually forbids are
  rejected.

- 💥 **`rmdir` mangled any path containing "rmdir".** It read `$MyInvocation.Line` and did
  a string `.Replace("rmdir", "")` on it — so `rmdir ./rmdir-tests` tried to remove
  `./-tests`. It also could not see flags at all. Rewritten to parse `$args`.

- 💥 **`ls` silently listed the WRONG DIRECTORY.** Same root cause as the two above.

  ```
  ls -ld ward-a
    GNU:        drwxr-xr-x 2 you media 4096 ... ward-a
    PowerFlow:  <listed the current directory instead>
  ```

  `ls` declared a `param()` block (`$path`, `$t`, `$d`) and **no `[CmdletBinding()]`**.
  PowerShell therefore tried to bind `-l` as a *parameter name*, failed, and **silently
  dumped it — and the path — into `$args`, where they were discarded**. No error.

  Worse, two flags actively **contradicted** GNU:

  | Flag | GNU means | PowerFlow meant |
  |---|---|---|
  | `ls -t` | sort by **time** | tree view |
  | `ls -d` | the **directory itself**, not its contents | tree depth |

  So `ls -t` on Linux quietly produced a *tree* instead of a time-sorted list.

  **The rule now: single dash belongs to Linux; long dash belongs to PowerFlow.**
  `ls -l -a -d -h -R -t -S -r -i` all mean exactly what they mean on Linux.
  PowerFlow's extras moved to `--tree` and `--depth`, which GNU `ls` does not have and so
  can never collide. (Not `--t` — in Linux `--` introduces a *long* flag, so `--t` would
  teach the wrong convention.)

- 💥 **`nav` was completely non-functional on Linux.**

  ```
  ❯ nav linux lab
  ❌ No directories found in /home/you\Code
                                          ↑ a literal backslash
  ```

  `nav` built its search root as the string `"$HOME\Code"`. On Windows that is a path.
  On Linux it interpolates to `/home/you\Code` — and because a backslash is a perfectly
  legal **filename character** on Linux, not a separator, this is not an error. It is a
  request for a directory that has never existed. `nav` dutifully searched it, found
  nothing, and said so. Every default bookmark (`~\Documents`, `~\Pictures`, …) was built
  the same way, so **every one of them was dead on Linux too**.

  Underneath sat a second bug: the bookmark-context logic compared paths with
  `TrimEnd('\')` and `StartsWith($bmPath + '\')`. On Linux that separator never appears,
  so "am I inside a bookmark?" was permanently false — silently, with no symptom.

  All path handling now goes through `Join-Path` and
  `[IO.Path]::DirectorySeparatorChar`. Path comparison is case-insensitive on Windows and
  **case-sensitive on Linux**, where `/home/Foo` and `/home/foo` are genuinely different
  directories.

- 🔖 **Default bookmarks no longer point at directories that do not exist.** A headless
  server has no `~/Pictures` and no `~/Code`; PowerFlow bookmarked them anyway. Defaults
  are now filtered by `Test-Path` at first run, and `~` is always among them.

- 💥 **`defaultmode` (umask) never worked at all.** It printed *"'umask' is not available
  on this system"* every single time — because `umask` is a **shell builtin, not a
  binary**. There is no `/usr/bin/umask` to execute, and `sh -c 'umask 022'` sets the umask
  of a subshell that immediately exits, changing nothing. It has to be done in-process, so
  the perms adapter now calls libc's `umask(2)` directly (verified on glibc *and* musl).

  `defaultmode` also now shows what the mask actually *produces*, since a umask is
  **subtractive** and that is the part everyone gets wrong:

  ```
  ❯ defaultmode 027
    umask 0022 → 0027   new files 640, new dirs 750
    🐧 real linux command: umask 027
  ```

  (A trap worth knowing: `umask(2)` has **no getter**. It always *sets*, returning the
  previous value — so reading it means setting `0` and restoring immediately. Skip the
  restore and every file the shell creates from then on is world-writable.)

- 💥 **Re-running the installer permanently disabled its own cleanup.** The manifest
  recorded `installedByPowerFlow = (-not $preExisting)` — but on a *second* install every
  tool is present **precisely because the first install put it there**. So each re-install
  quietly flipped `starship`, `fzf`, `zoxide` and `lsd` to "the user already had this", and
  `uninstall` then correctly honoured a manifest that had become a lie, leaving all of them
  behind forever.

  Ownership is now carried forward from the previous manifest. The safety guarantee is
  unchanged and still verified in CI in **both** directions: a tool PowerFlow installed is
  removed; a tool that was already on the machine (`git`, on the runner) is never touched.

- 💥 **Re-installing then uninstalling left a dead profile behind.** `install.ps1` backed
  up *any* existing profile — including PowerFlow's own. So on a second install the
  "backup" was a copy of PowerFlow, and `uninstall.ps1`, which restores the backup,
  put PowerFlow back **after** deleting `components/` and `platform/`. The result was a
  profile that errored on every single shell start. Install now backs up only what it did
  not write, and keeps pointing at your genuine pre-PowerFlow backup across re-installs.

- 🐧 **`install.sh` could not be run twice.** It copied the whole source tree into
  `~/.local/share/powerflow` with `cp -r`, **including `.git/`**. Git's loose objects are
  mode `444`, so the second run could not overwrite them; `cp` failed, `set -euo pipefail`
  aborted, and the installer died in a wall of *Permission denied*. Re-running the
  installer from a clone — the normal way to change your mind about `--login-shell` — was
  therefore impossible. `.git`, `.github`, `node_modules` and `assets/` are now excluded.

- 📦 **A Linux install was 60 MB; it is now 1.3 MB.** `assets/` — 58 MB of README
  screenshots that nothing reads at runtime — was being copied into every install. The
  Windows installer never shipped it; now neither does the Linux one.

- 🧰 **`install-gui.sh` built its arguments by string-splitting** (`--yes $NO_DEPS_FLAG
  $LOGIN_FLAG`), so a flag whose value contained a space depended on word-splitting to
  land correctly. Now an array (`"${INSTALL_ARGS[@]}"`), which passes exactly the
  arguments intended and nothing else. (shellcheck SC2086 — it was right.)

### Added

- 📍 **`nav roots` — configurable search roots.** `nav` no longer assumes your work lives
  in `~/Code`.

  ```
  nav roots              # show where nav looks
  nav roots add /srv     # also search /srv  (or /opt, /mnt/data, …)
  nav roots rm  /srv
  nav roots reset
  ```

  Defaults: **`~/Code` on Windows** (unchanged), **`~` on Linux** — which already contains
  `~/Code`, `~/linux-lab` and anything else you actually work in.

  **The default is deliberately not `/`.** Scanning `/` walks `/proc`, `/sys`, `/dev` and
  `/run` — kernel-backed pseudo-filesystems, not directories in any useful sense — and
  hits permission errors across most of the rest. On a bare Debian container `/` holds
  ~1,600 directories to `$HOME`'s 5, and a real server is far worse; you would wait
  seconds to fuzzy-match against mostly noise. Those paths are now skipped outright even
  if you do add `/`. Add the roots you actually want instead.

  With more than one root, the picker shows each entry under its real root
  (`~/linux-lab`, `/srv/media`) so two same-named directories are never ambiguous.
  If your current directory is inside a bookmark, that bookmark still wins — it is a
  better guess at what you meant than any global scan.

- 🎓 **A Linux teaching layer.** `perms <path>` explains a file's permissions — including
  **which column is which**, the thing that is genuinely hard to remember:

  ```
    d : rwx : rwx : r-x   2   you   media   4.0K   Jul 14 12:05   ward-a
    ╷    ╷     ╷     ╷    ╷     ╷       ╷
    │    │     │     │    │     │       └── GROUP  · members of 'media'
    │    │     │     │    │     └── OWNER  · the user who owns it
    │    │     │     │    └── hard links
    │    │     │     └── others · r-x = read + enter
    │    │     └── group  · rwx = read + write + enter
    │    └── owner  · rwx = read + write + enter
    └── type · d = directory

    🔢 numeric : 775          chmod 775 ward-a
    🐧 real linux command : ls -ld ward-a
    💡 On a DIRECTORY, x means 'may enter', not 'may run'.
  ```

  Colon-separated (`d:rwx:rwx:r-x`) because the three triads are the whole point and
  `drwxr-xr-x` runs them together.

- 🎚️ **`linux-lessons full | hint | off`** — teaching is a phase, not a permanent state.
  `off` produces byte-identical GNU output. Persisted to settings; defaults to `full` on
  Linux and `off` on Windows (nobody on Windows is learning `chmod`).

- 👬 **Brother commands.** Full-word twins of cryptic Linux names — **same flags, same
  result** — that always print the real command, so you build muscle memory for `chmod`
  while typing `changemode`:

  | | | | |
  |---|---|---|---|
  | `changemode`→`chmod` | `changeowner`→`chown` | `changegroup`→`chgrp` | `defaultmode`→`umask` |
  | `whoamifull`→`id` | `mygroups`→`groups` | `lookupentry`→`getent` | `findtext`→`grep` |
  | `findfile`→`find` | `listprocs`→`ps` | `stopproc`→`kill` | `service`→`systemctl` |
  | `fileinfo`→`stat` | `makelink`→`ln` | `firstlines`→`head` | `lastlines`→`tail` |
  | `dirsize`→`du` | `diskfree`→`df` | `listdisks`→`lsblk` | `listports`→`ss` |
  | `systemlogs`→`journalctl` | `archive`→`tar` | `removefile`→`rm` | `listfiles`→`ls` |

- 📖 **24 lessons across 7 topics** — `permissions`, `files`, `text`, `disk`, `network`,
  `processes`, `archives`. The nine added here are the ones you reach for when something
  is actually broken at 3am:

  | | |
  |---|---|
  | `lesson df` | *"No space left on device" but `df` shows free space? Check `df -i` — you are out of **inodes**.* |
  | `lesson ss` | *Connection refused from another machine but fine locally? The service is bound to `127.0.0.1`, not `0.0.0.0`. Nothing to do with the firewall.* |
  | `lesson journalctl` | *`systemctl status` shows the last ten lines and everyone stops there. The answer is nearly always further back: `journalctl -u X -e`.* |
  | `lesson ln` | *Target FIRST, link second — backwards is the classic mistake, and it will happily create a link pointing at nothing.* |
  | `lesson tail` | *`-F` over `-f` on anything logrotate touches, or you follow a deleted file forever.* |
  | `lesson du` · `lesson lsblk` · `lesson head` · `lesson stat` | |

- 📚 **`lesson <command>`** — learn any Linux command. It **runs nothing**, so it is always
  safe, even for `rm`. Shorthand `l`, and it tab-completes:

  ```
  lesson chmod          # the real command
  l grep                # shorthand
  lesson changemode     # the brother name finds the same lesson
  lesson permissions    # every lesson in a topic
  lesson                # the full index
  ```

  **Why a verb and not `chmod -lesson`.** `chmod -lesson` would require PowerFlow to define
  a *function* named `chmod` — PowerShell gives no other way to see a native command's
  arguments. That was built, and then removed, because a function is not a transparent
  stand-in for a binary: **it does not forward stdin**, so a wrapped `grep` would make
  `cat access.log | grep ERROR` start the real grep with no input and **hang on the
  console**. Defending against that meant denylisting `grep`, `rm`, `cp`, `cat` — which
  left the commands a beginner most needs as exactly the ones that could not have a lesson.

  `lesson <command>` shadows nothing. So it covers **every** command, `grep` and `rm`
  included, and there is no failure mode to defend against. Brothers keep `-lesson`
  (`changemode -lesson`), since a brother name is not a real command.

  One data file backs `lesson`, `pwsh-h <topic>` and the inline hints, so they cannot drift.

- 🔍 **One menu, with topics.** No separate `linux-h`. `pwsh-h` already renders 16k
  characters, so it now takes a topic: `pwsh-h permissions`, `pwsh-h files`, `pwsh-h linux`,
  or a command name (`pwsh-h chmod`).

- 🐚 **The bash builtins PowerShell lacks**, so you never have to leave PowerFlow:

  | | |
  |---|---|
  | `export VAR=value` | bash-style env vars |
  | **`alias ll='ls -lh'`** | **an alias WITH ARGUMENTS** — `Set-Alias` fundamentally cannot do this |
  | `unset` · `source` | remove a var · load `KEY=value` lines from a file |
  | `jobs` · `fg` · `bg` | job control, mapped onto PowerShell jobs |
  | `history` · **`!!`** · **`!$`** | `sudo !!` is muscle memory. Implemented as PSReadLine handlers that rewrite the line **in place**, so you see what will run before pressing Enter — arguably better than bash, where `!!` expands invisibly. |

  (`&&`, `\|\|`, pipes, redirection, `$()` and globbing already worked in PowerShell 7.)

- 🪟 **Windows tells the truth.** `perms` on Windows does **not** invent a fake `755` —
  Windows has ACLs, not POSIX mode bits, and there is no honest mapping. It says so and
  points at `icacls`. The **lessons still work** on Windows; only the *action* does not.

## [3.2.0] - 2026-07-14 · tagged, never published

> ⚠️ **This version was tagged but no release was ever published — its release workflow
> failed** (shellcheck SC2086 in `install-gui.sh`, and `install.sh` could not run twice
> because it copied read-only `.git` objects). Both are fixed in **3.3.0**, which contains
> everything below. There is nothing to install here; go to 3.3.0.

> 🌍 **`git-rl` now works in any project — not just PowerFlow's.**
>
> It reads *your* project's version file (`package.json`, `pyproject.toml`, `Cargo.toml`,
> `*.csproj`, `build.gradle`, `VERSION`), bumps it, and keeps multiple version files in
> sync. No more asking a Node developer to keep a PowerShell file in their repo.

### Added

- 🌍 **Project version-file detection (`components/git/version-files.ps1`).**
  `git-rl` previously read **one hardcoded location** — `config/PowerFlow.settings.ps1`,
  matching `$script:POWERFLOW_VERSION`. In any other project it silently fell back to the
  latest git tag and **rewrote nothing**, so a Node project's `package.json` was never
  bumped. It now detects and rewrites the project's own version file:

  | Project | File | Pattern |
  |---|---|---|
  | Node | `package.json` | `"version": "X.Y.Z"` |
  | Python | `pyproject.toml` | `version = "X.Y.Z"` (`[project]` / `[tool.poetry]`) |
  | Rust | `Cargo.toml` | `version = "X.Y.Z"` (`[package]` only) |
  | .NET | `*.csproj` | `<Version>X.Y.Z</Version>` |
  | Gradle | `build.gradle(.kts)` | `version = "X.Y.Z"` |
  | Any | `VERSION` | plain text |
  | PowerShell | `config/PowerFlow.settings.ps1` | `$script:POWERFLOW_VERSION` |

  Falls back to the latest git tag when a project has none.

- 🔗 **Multiple version files are updated together, and drift is caught before the bump.**
  If a project has both `package.json` and a `VERSION` file, `git-rl` shows both, warns if
  they currently **disagree**, and — on confirmation — brings all of them to the same new
  version. Version drift is now handled at the source rather than policed by a CI check
  after the fact. If any file fails to update, the release **aborts before** anything is
  committed, tagged or pushed.

- 🛡️ **Formatting is preserved, and nested versions are never touched.**
  The rewrite is a targeted regex anchored to the *current* version, not a
  parse-and-reserialise — round-tripping `package.json` through a JSON serialiser would
  reorder keys and reindent the file, an unacceptable diff for a version bump. Verified
  against fixtures for all seven project types: a `version` under `[dependencies]` in
  `Cargo.toml`, a nested `"version"` key in `package.json`, and a `[tool.other]` version
  in `pyproject.toml` are all left alone, while only the project's own version moves.

- 🐚 **`install.sh --login-shell` — PowerFlow can now start on login.**

  PowerFlow is a PowerShell *profile*: it only loads when `pwsh` runs. On a server the
  login shell is bash, so users installed it successfully, rebooted, landed in bash, and
  found no PowerFlow — while the installer cheerfully told them to *"restart your shell"*,
  which on Linux does **nothing**. Reported from a real headless Proxmox box.

  ```bash
  install.sh --login-shell auto    # launch pwsh from ~/.bashrc  (recommended)
  install.sh --login-shell login   # chsh — make pwsh the login shell
  install.sh --login-shell none    # do nothing; run `pwsh` by hand
  ```

  With no flag it **asks**. With `--yes` and no flag it does **nothing** — CI and
  `curl … | bash` must never rewrite someone's shell config unasked.

  `auto` is recommended because it **cannot lock you out**. The `~/.bashrc` block is
  guarded three ways: `$- == *i*` (interactive only — never scp/rsync/cron), a
  `PWSH_STARTED` flag (no login loop), and `command -v pwsh` (if pwsh disappears you still
  get bash). Verified by deleting `pwsh` and confirming the shell still comes up. It is
  idempotent, and `--uninstall` strips it back out.

### Changed

- 📖 **`git-rl -h` setup docs rewritten for real projects.** The prompt previously told
  Node and Python developers to create a PowerShell file (`config/PowerFlow.settings.ps1`)
  in their repo, and then add a CI step to stop it drifting from `package.json`. That was
  a workaround for a limitation, not a design. The prompt now says: *if your project
  already has a version file, you are done* — and explicitly warns against creating a
  PowerShell file in a non-PowerShell project.

- 🐧 **The post-install message no longer misleads on Linux.** It said "Restart your shell
  to activate PowerFlow". Restarting bash does nothing — it now says
  *"PowerFlow is a PowerShell profile — start it with: `pwsh`"*.

### Fixed

- 🔐 **`chsh` failed silently, and could have left you with no shell.** Plain `chsh`
  prompts for a password, so it fails when piped or non-interactive — the login shell was
  never changed and **nothing was reported**. It now elevates via `sudo`, and verifies the
  result in `/etc/passwd` rather than trusting the exit code. The same bug hit *uninstall*:
  it printed "reverting to bash" while leaving `pwsh` as the login shell — meaning it would
  remove pwsh and leave the user's next login pointing at a shell that no longer exists.
  Uninstall now reverts the shell **before** removing pwsh, verifies it, and **aborts
  loudly** if it cannot.

## [3.1.0] - 2026-07-14

> 🗄️ **New: find what is actually eating your disk** — `installed-apps` and `disk-big`.
>
> 🐧 **Plus: the Linux installer now works on every distro it claims to support.**
> v3.0.0 and v3.0.1 were only ever tested on Ubuntu; the `dnf`, `pacman`, `zypper` and
> `apk` paths were written but **never executed once**. Every package manager is now
> exercised on a real container of that distro, on every release.

### Added

- 🗄️ **`installed-apps` — find installed applications by size, then act on them.**

  ```powershell
  installed-apps -o          # 📊 overview of every band, then drill into one
  installed-apps             # pick a size band, then browse it
  installed-apps 2gb-4gb     # apps in a range
  ```

  `installed-apps -o` scans once and reports where the space actually is:

  ```
  BAND           APPS          TOTAL
  1 - 5 GB          9       22.41 GB
  5 - 20 GB         2       11.33 GB
  20 - 50 GB        0           0 KB
  50 GB +           5      502.12 GB
  TOTAL            16      535.86 GB
  ```

  Pick a band in fzf to drill straight into it — no rescan, because the overview and the
  drill-in share the same pass. Each row shows **size *and* age**, since "big *and* old"
  is the strongest signal that something is safe to remove. Age comes from the registry's
  `InstallDate` on Windows (falling back to folder creation time), `rpm INSTALLTIME` and
  pacman's Install Date on Linux, and — because dpkg records none — the mtime of
  `/var/lib/dpkg/info/<pkg>.list`.

- 📁 **`disk-big` — find large FOLDERS and FILES, not just apps.**
  A registry enumeration will never surface a 169 GB `docker_data.vhdx`, a bloated
  `node_modules`, or a Downloads folder full of ISOs — none of those are "installed
  apps". `disk-big` scans the places where bulk actually accumulates (`%LOCALAPPDATA%`,
  `ProgramData`, `scoop`, `.gradle`/`.cargo`/`.m2`, Downloads … and on Linux
  `/var/lib/docker`, `/var/cache`, `~/.cache`, `/snap`) rather than walking all of `C:\`,
  which is slow and spends most of its time in directories that are protected anyway.

- 🛡️ **Safety model.** These commands delete things, so:
  - **Nothing below 1 GB is ever listed.** If the disk is full, a 50 MB utility is not
    the cause.
  - **A query cannot span two size bands.** `2gb-4gb` is fine; `1gb-100gb` is refused.
    An unreviewable list in front of a delete action is how people destroy things.
  - **Protected paths are refused outright** and cannot be overridden — `C:\Windows`,
    `System32`, `Program Files`, `C:\`, `$HOME`; `/`, `/usr`, `/etc`, `/boot`, `/opt/microsoft`.
  - **Apps are uninstalled, never `rm -rf`'d.** Deleting an app's folder leaves its
    uninstaller, registry keys and PATH shims behind — the tool says so and offers the
    real uninstaller first.
  - **Recycle Bin / trash by default; permanent delete requires typing the name.**
  - **Virtual disks are special-cased.** Deleting a `.vhdx`/`.vmdk` destroys every image,
    container and volume inside it — and would not even reclaim the space, because a
    VHDX grows but never shrinks. It recommends `docker system prune` *then* compacting.

- 🧰 **`git-rl -h` — set up `git-rl` in another project.**
  `git-rl` only works in a repository that satisfies its contract (a version source, a
  CHANGELOG it can parse, and a `v*`-tag-triggered pipeline). That knowledge previously
  lived nowhere.

  Run `git-rl -h` from inside the project you want to set up. It asks — via fzf — whether
  you are in the right folder. If yes it creates `docs/` if needed, writes
  **`docs/git-release-help.md`** into the project, and copies an **AI setup prompt** to
  your clipboard. If no, it tells you to navigate there and exits **without printing
  anything** — dumping a 13,000-character prompt into the scrollback of the wrong
  directory helps nobody.

  The generated file is self-contained: the **AI prompt** (paste it into any assistant and
  it builds the version file, CHANGELOG and all six workflows, then verifies them) *and*
  the **manual** — how to cut a release by hand, how to abort a bad one, and post-release
  verification. So the project keeps everything even if PowerFlow is never installed on
  that machine again.

  Source docs: `docs/git-rl/SETUP-PROMPT.md` and `docs/git-rl/README.md`.

- 🧪 **CI distro matrix.** `release-validate-linux.yml` now installs PowerFlow on **Debian
  12/13, Ubuntu 22.04/24.04, Fedora, Arch, openSUSE and Alpine** — all five package
  managers — and asserts on each that pwsh *runs*, all five dependencies install, the
  profile loads, and the GNU coreutils are not shadowed. A release can no longer ship a
  distro that was never executed.

### Fixed

- 📦 **`docs/git-rl/` did not survive installation.** `install.ps1` copied only `config/`,
  `components/`, `platform/` and `windows-only/`. But `git-rl -h` **reads** those docs at
  runtime to write the guide into a user's project — they are a dependency, not
  documentation. On a real install they were absent, so `git-rl -h` silently fell back to
  fetching from GitHub and simply failed offline. The installer now ships them, the
  uninstaller removes them, and CI asserts they survive an install.

- 🩹 **A failed install left the machine permanently broken.** If an earlier attempt
  installed the wrong Microsoft repo (e.g. a *bookworm* source on a *trixie* box), its
  SHA1-signed key poisons **every** subsequent `apt-get update`. Because `install.sh` runs
  `set -e`, the script then aborted on its very first apt call — *before* reaching the
  fixed repo logic — so re-running even a corrected installer could never recover. The
  installer now detects a stale Microsoft source, **purges** it (`dpkg --purge`, not `-r`,
  which would leave the conffile registered and trigger an interactive
  `"end of file on stdin at conffile prompt"` failure), and treats third-party repo errors
  as non-fatal.
- 💥 **PowerShell "installed" but could not run on Fedora / Arch / openSUSE / Alpine.**
  The release-archive fallback installs no runtime libraries, so pwsh died on first use
  with `"Couldn't find a valid ICU package"` — and the installer reported
  `✅ PowerShell installed ()` and carried on, because it only checked
  `command -v pwsh`. It now installs `libicu`/`icu-libs` first and verifies pwsh **runs**
  (`pwsh --version`) rather than merely existing on PATH.
- 📦 **`dnf` / `zypper` never added the Microsoft repository** — they imported the signing
  key and then ran `dnf install powershell`, which cannot work because the package does
  not exist without the repo config. Both now install
  `config/<distro>/<version>/packages-microsoft-prod.rpm` first.
- 🏔️ **Alpine could never work** — it is musl, not glibc, so the standard archive is the
  wrong binary. `apk` was also missing from package-manager detection entirely. Alpine now
  gets the `linux-musl` archive and is a supported target.
- 🏹 **Arch no longer dead-ends.** It previously printed "PowerShell is in the AUR" and
  exited; it now installs from the official archive, which needs no AUR helper.

## [3.0.1] - 2026-07-14

### Fixed

- 🐧 **PowerShell could not install on Debian.** `install.sh` built an *Ubuntu* repo URL
  from the distro's `VERSION_ID` without ever reading `ID`, so on Debian it 404'd and fell
  back to a hardcoded `debian/12` repo. That places a *bookworm* source on a *trixie*
  machine, and the bookworm signing key carries a **SHA1** binding signature that Debian
  13's apt rejects: `"SHA1 is not considered secure"` → `"The repository is not signed."`
  The installer now reads the real `ID`/`VERSION_ID` and requests the correct repo.
  Added a universal fallback that installs PowerShell from Microsoft's official release
  archive (no repo, no GPG key), so repo-signing problems cannot block installation.

## [3.0.0] - 2026-07-14

> 🐧 **Linux is back — rebuilt from scratch on a shared codebase.**
>
> The old Ubuntu port was a 4,160-line parallel re-implementation in bash/zsh/fish.
> Every feature existed twice and the two halves drifted until the Linux one rotted.
> It has been **deleted and replaced** by a Linux platform layer that shares one
> codebase with Windows, so it cannot drift again.
>
> - **Windows users — nothing to do.** Every command behaves exactly as before.
> - **Linux users — a real port, for the first time.** `curl … install.sh | bash`,
>   or a graphical installer. Your GNU coreutils are left alone.
> - **WSL users — unaffected.** `open-ubuntu` / `open-nt u` still open a WSL tab.
>
> ⚠️ **Breaking:** the old bash `.bashrc` port and its `ubuntu-install.sh` are gone.
> 📖 **[Upgrade guide → docs/migration/v3-upgrade.md](https://github.com/Syntax-Read3r/powerflow/blob/main/docs/migration/v3-upgrade.md)**

### Added

- 🐧 **Linux support (PowerShell 7).** PowerFlow now runs natively on Linux from the
  same codebase as Windows — not a second implementation. `nav`, the whole `git-*`
  suite, `gh-l`, bookmarks, fuzzy pickers, `set-path`, `shutdown` and `pwsh-h` all work.
- 🧩 **Platform adapter layer (`platform/<os>/adapters/`).** `components/` is now
  entirely OS-agnostic and calls adapters (`Copy-ToClipboard`, never `Set-Clipboard`).
  Nine adapters implement the same 32-function contract on each OS:

  | Adapter | Windows | Linux |
  |---|---|---|
  | clipboard | `Set-Clipboard` | `wl-copy` → `xclip` → `xsel` |
  | packages | Scoop | apt / dnf / pacman / zypper / apk |
  | elevation | `WindowsPrincipal` | `id -u` / sudo |
  | openers | `explorer.exe` | `xdg-open` |
  | terminal | Windows Terminal + SendKeys | tmux windows |
  | power | `shutdown.exe` | `shutdown -h +N` |
  | env | registry PATH | managed rc fragment |
  | locations | `%LOCALAPPDATA%` / `%TEMP%` | XDG dirs / `$TMPDIR` |
  | pwsh-update | winget / MSI / Store | apt / snap |

- 📦 **Two Linux installers, one installer.** `install.sh` (terminal) and
  `install-gui.sh` (zenity → kdialog → yad → terminal fallback) are thin front-ends;
  both delegate to the same `install.ps1` that Windows uses. Writing a second bash
  installer is the exact duplication that killed the old port.
- 🗑️ **Manifest-based uninstall.** The installer records what it placed and which tools
  it installed. **A dependency you already had is never removed** — the old uninstaller
  ripped out shared Scoop tools regardless, and the old bash one deleted `~/.bashrc`
  outright. Reachable three ways: `powerflow-uninstall`, `install.sh --uninstall`, or
  the GUI.
- 🚧 **CI enforces the architecture.** `release-validate.yml` fails the release if any
  file under `components/` calls an OS API directly, or if an adapter exists on only one
  platform. A new `release-validate-linux.yml` job proves **install → load → use →
  uninstall** on a real `ubuntu-latest` box and **blocks publish** if Linux is broken.
  The old port had no such check, which is why it rotted silently.
- 🛡️ **Shared elevation helpers (`Test-Admin`, `Assert-Admin`)** — one consistent
  Administrator/root check for every admin-gated command.

### Changed

- ⏰ **`shutdown` maximum delay raised to 6 hours** (was 3). `shutdown 6h` now works.
  The 10-minute minimum and `shutdown cancel` / `s c` are unchanged.
- 🐧 **Linux keeps its GNU coreutils.** PowerShell resolves
  `Alias → Function → Cmdlet → native binary`, so PowerFlow's `rm`/`mv` functions and
  `cat`/`cp` aliases would have **shadowed the real tools**. They no longer do:

  | On Linux | Behaviour |
  |---|---|
  | `rm` `mv` `cp` `cat` `mkdir` `touch` `rmdir` `which` `grep` | the **real GNU tools**, untouched |
  | **`del`** | PowerFlow's smart removal (what `rm` is on Windows) |
  | **`mvf`** | PowerFlow's cut-and-paste move (what `mv` is on Windows) |
  | `ls` `la` `ll` | PowerFlow's pretty listing (deliberately overridden) |

  This matters: PowerFlow's `rm somedir` recursively deletes a tree after one prompt,
  while GNU `rm somedir` **refuses** without `-r`. Shadowing it would have silently
  removed a seatbelt Linux users rely on. **Windows behaviour is unchanged.**
- 📦 **`install.ps1` now installs the whole component tree.** It previously downloaded
  only the bootloader, leaving `config/` and `components/` missing — the profile could
  not actually load from a fresh install.
- ⚙️ **Release scripts are shipped, not generated.** The CI used to rebuild `install.ps1`
  from a here-string embedded in YAML, which could silently drift from the real file.

### Fixed

- 🗑️ **`rm` now supports wildcards and multiple targets**: `rm *.log` and
  `rm a.txt b.txt` previously matched nothing and silently deleted nothing —
  every argument was joined into a single literal path (`"a.txt b.txt"`), which
  never resolved. Each argument is now resolved as its own path pattern.
  Multi-target deletes list every match and take one confirmation; `-f` still
  skips it. Unquoted filenames with spaces (`rm my report.txt`) still work, and
  names with wildcard characters (`rm build[1].log`) now resolve too.
- 🖥️ **`$IsWindows` does not exist on PowerShell 5.1** — it is `$null`, which is falsy.
  Platform detection checks `PSEdition -eq 'Desktop'` first, so a 5.1 box is correctly
  identified as Windows. A naive check would have failed to load the profile entirely
  for every 5.1 user.
- 🐧 **`$env:TEMP` / `$env:USERPROFILE` are unset on Linux** — state files (update
  markers, bookmarks) would have been written to bogus paths. Components now go through
  `Get-TempPath` / `Get-HomePath` adapters.
- 📦 **Dependency install failed for *every* tool on a clean Linux box** — `apt-get install`
  was called without ever running `apt-get update`, so on a fresh machine (or container)
  the package lists are empty and even `git` fails with "Unable to locate package".
  The index is now refreshed once per session.
- 📦 **`starship` and `lsd` are not in Ubuntu's repos at all** — apt could never install
  them, so `ls` had no `lsd` and the prompt had no `starship`. They are now fetched from
  their GitHub releases, using PowerShell's own web cmdlets rather than `curl` (a slim
  image often has neither `curl` nor `wget`, which made the old fallback fail silently).
- 🗑️ **Uninstall claimed to remove tools it did not remove** — removals were batched
  (`apt-get remove starship zoxide lsd`), and apt aborts the *entire* command if one name
  is not an apt package. A single unpackaged tool silently left every other tool installed.
  Removal is now one package at a time, and binaries installed to `/usr/local/bin` are
  deleted directly since the package manager cannot see them.
- ⛔ **The startup update check could block a non-interactive shell** — it ran during
  profile load and called `Read-Host`, so in CI, a script, or `curl … | bash` it would wait
  for input that never comes. It now skips prompting when stdin is redirected.
- 🧪 **`install.sh` ignored a local checkout and always downloaded `main`** — which meant
  the Linux CI job checked out the tag being released and then validated *different* code.
  It now installs from the checkout when run inside one.
- 🐧 **PowerShell could not install on Debian** — `install.sh` always built an *Ubuntu*
  repo URL from the distro's `VERSION_ID` (it never read `ID`), so on Debian it 404'd and
  fell back to a **hardcoded `debian/12`** repo. That put a *bookworm* source on a
  *trixie* box, and the bookworm signing key carries a **SHA1** binding signature that
  Debian 13's apt rejects outright:
  `"OpenPGP signature verification failed … SHA1 is not considered secure"` →
  `"The repository … is not signed."` The installer now reads the real `ID`/`VERSION_ID`
  and requests the correct repo (`config/debian/13/…`, which exists and works). Added a
  universal fallback that installs PowerShell from Microsoft's official release archive —
  no repo, no GPG key, so repo-signing problems cannot block installation on any distro.
  Verified end-to-end on Debian 13 (trixie).
- 💥 **Dependency install crashed for every non-root user** — `"The term 's' is not
  recognized"`. PowerShell **unrolls a single-element array into a scalar**, so
  `$sudo = if (root) { @() } else { @('sudo') }` produced the *string* `'sudo'`, making
  `$sudo + $cmd` a string concatenation rather than an array one. `$full[0]` then indexed
  the first **character** — `s`. It only broke when *not* root (as root the empty array
  concatenates correctly), so it passed in a root container and failed on every real user.
  All elevated calls now go through a single `Invoke-Elevated` builder.

### Removed

- 🐧 **The old Ubuntu/bash port is gone** — `ubuntu/` deleted (`.bashrc`, a 2,105-line
  `.zshrc`, `install.sh`, `uninstall.sh`, `install-essentials.sh`, `nav.fish` and its
  READMEs — 4,160 lines), along with `ubuntu-install.sh` / `ubuntu-uninstall.sh` from
  the release pipeline.

  It was a parallel re-implementation, which is why it rotted. **Linux is not gone —
  it is rebuilt** on the shared codebase above. If you installed the old port, see the
  [upgrade guide](https://github.com/Syntax-Read3r/powerflow/blob/main/docs/migration/v3-upgrade.md)
  to restore your `.bashrc` backup.
- ℹ️ Windows-side WSL support is **unaffected**: `open-ubuntu`, `open-wsl-simple` and
  `open-nt u` still launch a WSL tab from Windows Terminal with path bridging.

## [2.2.1] - 2026-05-25

### Fixed
- 🏢 **`gh-l-org` organisation selection parsing**: fixed a bug where selecting
  an organisation from the fzf picker could fail with
  `Could not parse organisation name from selection.` The picker now stores the
  organisation login in a stable hidden field instead of parsing it from the
  emoji-decorated display text.

## [2.2.0] - 2026-05-24

### Added
- 🔔 **Version display on startup**: profile load line now shows the running version
  (`✅ PowerFlow v2.2.0 loaded`) so the current version is always visible without
  running a command.
- 📋 **3-option update prompt**: when a new version is available the bare `y/n/s` prompt
  is replaced with a numbered menu — `1) Install now`, `2) Skip today`,
  `3) Turn off update reminders`.
- 🔕 **Persistent reminder toggle (option 3)**: choosing option 3 permanently writes
  `$script:CHECK_PROFILE_UPDATES = $false` to `config/PowerFlow.settings.ps1` so
  the setting survives profile reloads without manual editing.
- 🔔 **`pwsh-reminders` command**: interactive toggle for update reminder notifications.
  Shows current ON/OFF status and flips it by rewriting the settings file. Re-enabling
  clears the daily check marker so the update check fires on the very next load.

### Fixed
- 📦 **README install URL**: changed from `releases/latest/download/install.ps1` to
  `raw.githubusercontent.com/main/install.ps1` — the old URL resolved to v1.0.5 because
  newer releases were never confirmed to have created GitHub Release objects.

### Documentation
- 📋 **`docs/instructions.md`**: added mandatory post-release verification rule to `9
  and a CHANGELOG ordering convention so release drift cannot recur silently.

## [2.1.0] - 2026-05-24

### Added
- 🏢 **GitHub Organisation Browser** (`gh-l-org`): Browse and bulk-clone GitHub
  organisation repositories from the terminal.
  - **Org picker**: fzf list of all organisations the authenticated user belongs to
  - **Repo picker**: identical column layout to `gh-l` — privacy, name, last push date,
    24h commits, 1w commits, language
  - **Action menu**: clone selected repo, clone ALL repos into `.\<orgName>\` folder,
    open in browser, copy HTTPS or SSH URL
  - **Bulk clone**: uses `Push-Location`/`Pop-Location` to restore CWD; reports per-repo
    success/failure counts on completion
  - **Token scope fallback**: automatically retries with `type=public` and warns user if
    token lacks `read:org` scope
  - **Direct org argument**: `gh-l-org mycompany` skips the org picker
  - **Shared token helpers**: `_GhL-SetToken`, `_GhL-GetToken`, `_GhL-CommitCount`
    extracted to module level — shared by `gh-l` and `gh-l-org`, compiled once per session

## [2.0.1] - 2026-05-21

### Fixed
- 🐛 **`nav` multi-word query truncation**: `nav source code` previously only searched for `"source"` — every word after the first was silently dropped. Extra positional arguments are now joined into a single query string before being passed to fzf (or the BFS fallback), so `nav source code` correctly searches for `"source code"`.

## [2.0.0] - 2026-05-19

### Breaking Change — Modular Architecture
The profile is no longer a single monolithic file. `Microsoft.PowerShell_profile.ps1` is now a thin bootloader (~109 lines) that dot-sources 28 component files organized by domain. **Installation must use the `powerflow-v2.0.0.zip` archive** — downloading only the profile file will produce a broken install.

### Architecture
- **Component-based layout** inspired by React feature-folder conventions
- **28 component files** split across 10 domain folders under `components/`
- **`config/`** folder for settings (`PowerFlow.settings.ps1`) and environment init (`PowerFlow.paths.ps1`)
- **`_pf_source` bootloader helper** — warns on missing components instead of hard-failing, portable via `$script:PowerFlowRoot`
- **`COMPONENTS.md`** — registry table of every file, domain, and exported function
- **`IMPORT_ORDER.md`** — documented rationale for load order at each stage
- **`docs/`** and **`tests/`** scaffold directories for future growth

### Changed
- `$script:POWERFLOW_VERSION` moved from main profile to `config/PowerFlow.settings.ps1`
- Release workflow updated: version validation now checks `config/PowerFlow.settings.ps1`; releases now ship a `powerflow-v2.0.0.zip` archive containing the full component tree
- Install script updated to download and extract the zip archive into the profile directory

## [1.0.5] - 2025-07-31

### Added
- 🚀 **Automatic GitHub Repository Creation**: `git-a` now creates remote repositories on-the-fly
  - **Smart Remote Detection**: Automatically detects when no remote repository exists
  - **GitHub CLI Integration**: Checks for `gh` installation and authentication before offering to create
  - **Interactive Repository Setup**: Beautiful fzf interface for repository configuration
  - **Naming Convention Options**: Choose from kebab-case, snake_case, PascalCase, camelCase, or custom
  - **Visibility Selection**: Interactive private/public repository selection with clear descriptions
  - **Seamless Workflow**: Creates remote, sets origin, and pushes in one smooth operation
  - **Error Recovery**: Handles deleted remotes and offers to recreate them
  - **Authentication Status**: Shows current GitHub user during repository creation
- 🖥️ **Cross-Platform Terminal Integration**: Enhanced `open-nt` function with shell switching
  - **PowerShell from Ubuntu**: `open-nt pwsh` or `open-nt p` to launch PowerShell tabs from Ubuntu
  - **Ubuntu from PowerShell**: `open-nt ubuntu` or `open-nt u` to launch Ubuntu tabs from PowerShell
  - **Smart Path Conversion**: Automatically converts WSL paths ↔ Windows paths when switching shells
  - **Command Prompt Support**: `open-nt cmd` to open Command Prompt tabs from either environment
  - **Fallback Handling**: Graceful degradation when Windows Terminal is unavailable
- 🐧 **Ubuntu `open-nt` Function**: Complete implementation for Ubuntu/WSL environments
  - **Cross-shell navigation**: Launch any shell from Ubuntu terminal
  - **Windows Terminal integration**: Seamless tab management across environments
  - **Path translation**: Intelligent handling of /mnt/ paths to Windows drive letters

### Enhanced
- **`git-a` Workflow**: Now handles the complete git lifecycle from init to push
  - **Repository initialization**: Offers to init git if not in a repository
  - **Remote status display**: Shows if repository is local-only or has remote
  - **Upstream handling**: Automatically sets upstream on first push to new branches
  - **Complete automation**: From local changes to live GitHub repository in one command
- **PowerShell `open-nt`**: Extended existing function with cross-platform shell selection
- **Ubuntu Help System**: Updated `wsl_help` to include `open-nt` cross-platform usage
- **Documentation**: Comprehensive coverage of cross-platform terminal features

### Fixed
- 🐛 **`git-a` Syntax Errors**: Resolved critical issues in the git-a function
  - **Incomplete regex pattern**: Fixed unclosed regex replacement for repository name sanitization
  - **Duplicate code removal**: Eliminated ~140 lines of duplicated code in `Create-RemoteRepository` function
- 🔤 **Naming Convention Functions**: Improved word boundary detection in case conversion
  - **Smart word detection**: Now properly handles camelCase, PascalCase, snake_case, and kebab-case
  - **Single word preservation**: Fixed issue where single words like "back" were split into "b-a-c-k"
  - **Enhanced patterns**: Better regex patterns for detecting transitions between words and acronyms
  - **Examples**: "MyProject" → "my-project", "XMLParser" → "xml-parser", "back" → "back" (not "b-a-c-k")

## [1.0.4] - 2025-07-05

### Added
- 🚀 **Professional Next.js Project Creator**: `create-next` / `create-n` command
  - **Database Selection**: Choose from PostgreSQL+Prisma, Supabase, MongoDB, MySQL+Prisma, or SQLite+Prisma
  - **Complete CI/CD Pipeline**: 3 GitHub Actions workflows (ci.yml, docker-build.yml, deploy.yml)
  - **Docker Integration**: Development and production Docker configurations with database services
  - **Enterprise Structure**: Professional folder organization with all necessary directories
  - **Comprehensive Documentation**: API docs, development guide, and deployment guide auto-generated
  - **Database-Specific Configurations**: Tailored setup for each database type with proper connection strings
  - **TypeScript Ready**: Full TypeScript support with database-specific type definitions
  - **Beautiful Interface**: Same fzf-powered interface as `git-a` with database selection
- 🏷️ **Version release workflow**: `git-a -VersionRelease` / `git-a -vr` 
- 🤖 **GitHub Actions integration**: Automatic release creation when version tags are pushed
- 🎯 **One-command releases**: Update version → `git-a -vr` → Automatic release generation
- ✅ **Smart release validation**: Ensures profile version matches git tag
- 📦 **Auto-generated release assets**: install.ps1, uninstall.ps1, and release notes

### Enhanced
- `git-a` function now supports version release workflow
- Help documentation updated with new release commands and `create-next` functionality
- Release process streamlined from manual to automated
- `pwsh-h` help system expanded with comprehensive Next.js project creation documentation

### Technical Details
- **`create-next`**: Creates production-ready Next.js applications with:
  - Latest Next.js 15+ with App Router, TypeScript, Tailwind CSS, ESLint
  - Database integration: Prisma schemas, Supabase client, or Mongoose models
  - Docker Compose configurations for development and production
  - GitHub Container Registry integration
  - Automated dependency installation based on database choice
  - Environment variable templates for each database type
  - Professional npm scripts for database operations and Docker management
