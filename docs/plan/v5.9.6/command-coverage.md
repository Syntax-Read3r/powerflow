# Command coverage for v5.9.6

The integrated profile produced 320 action records on Windows and 314 on Linux. A record can carry multiple accepted spellings. The manual and finder compare by ID, with a separate comparison against every PMX ID and syntax. The isolated tests also check 58 Windows and 57 Linux names and reject an inventory missing a nested action. See [verification](verification.md) for the limits of the comparison.

## Before implementation

**Finding.** Both systems pass the current public-name and Proxmox ID comparison. Both fail to surface valid actions in global help. This is the planning baseline. Release acceptance requires an independent, executable route comparison after approval.

[Measured inventory and registration owners](command-inventory.md) · [Investigation](implementation-notes.md) · [Implementation plan](implementation-plan.md) · [Acceptance checklist](checklist.md)

## Like-for-like measurements

| What was counted | Windows | Linux |
| --- | ---: | ---: |
| Raw registry before platform filtering | 152 | 147 |
| Applicable registry names | 150 | 146 |
| Additional declared labels | 30 | 28 |
| Distinct applicable names and labels | 180 | 174 |
| Independent overview rows | 136 | 132 |
| Finder rows | 157 | 153 |
| PMX family rows in the global finder | 1 | 1 |
| PMX inventory IDs / syntax strings / alias declarations | 113 / 135 / 35 | 113 / 135 / 35 |
| YubiKey catalogue entries | 8 | 8 |
| Current labels present literally in the platform preview | 178 / 180 | 167 / 174 |
| Preview quick / all primary rows | 114 / 287 | 107 / 274 |
| Profile / first manual / second manual, ms on tag | 3,727 / 546 / 165 | 2,368 / 605 / 156 |

Each latency row is one isolated diagnostic run. First and repeat output matched. The local component runs gave 5,771 / 495 / 150 and 7,470 / 587 / 177 ms respectively. Do not attribute the variance to code or use these as thresholds. Remeasure with repeated fresh processes, equal caches, host, engine, width and tool availability. Measure profile time inside the process separately from process launch.

- The two boots together cover 152 names with no difference in either direction against `tests/core/fixtures/public-routes.json`. Eleven entries group under parents and three Git entries lose their own overview row. Each finder replaces one YubiKey row with eight entries. These are different populations.
- Counted exact primary or related spellings in applicable HTML data, excluding prose. Windows lacks `rm` and `mv` for the owned `del` and `mvf` bindings. Linux lacks `open-nt`, `close-ct`, `next-t`, `prev-t`, `open-t`, `close-t` and `send-keys`. Linux now supports the tab family via tmux. Show requirements even when tools are absent.
- Across both views the preview has 291 primary rows in 18 sections, including proposals and a deferred command. Of 121 PMX rows, 113 correspond to inventory entries, one to help and seven to resource variants. 111 first syntax strings agree literally. The other two lead with `pmx status` and `pmx list` for `node status` and `vm list`. Keep the accepted long forms. Measure variants separately from IDs.
- These counts do not establish that a command parses, can run safely, or has a working example. The probes stopped before any infrastructure request.

## Reproductions on both platforms

| Input | Observed | Required |
| --- | --- | --- |
| `pfw help pmx console` | Unexpected PowerFlow argument | Same detail as the quoted topic, including check and login caveat |
| `pfw help 'pmx console'`, `'pmx tree'`, `'yubi ssh'`, `'dkr inspect'`, `'pman show'` | Nothing called | Exact family action, accepted syntax, then related results |
| Quoted `nav roots`, `srv add`, `storage report` | Found, split words rejected | Preserve exact results for either form |
| `srv ls`, `srv remove`, `release setup` as quoted topics | No matching entry | Index actual routes. Prefer `srv <name> info` for the existing `srv info` hint |
| Quoted `github token status` | Text match | Select the specific action |
| `pfw help --all`, topics for metric flags and `pool mv` | Rejected or absent | Add detail mode and publish new spellings with their handlers |
| `pwsh-keys`, `pwsh-profile`, `set-path` and Linux `pwsh-autologin` as topics | Existing single-name lookup works | Retain it and explain the preferred equivalent and default |
| `pfw help ` completion | 180 / 174 candidates | Include nested actions and aliases |
| Completion following `pfw -h`, `pfw help pmx`, `pmx pool` or `pmx tree` | Filesystem fallback in the test directories | Contextual offline tokens. Preserve existing `pmx console --check` suggestion |
| `pmx -t`, `-s`, `-c`, `-tsmc`, `tree --cpu`, `pool mv …` | Unavailable | Implement through established routes. Keep standalone `-m` invalid |
| `pmx tree -t`, `tree -j`, `pool list -t` and two-argument `pool move … --dry-run` | Entered the mocked session exactly once | Preserve meaning. Conflicting formats and inline help must still stop locally |

## Independent route review

Use the registration file column in the inventory for individual functions. The following groups require inspection beyond registrations. Source paths are relative to `components/` except where prefixed with `platform/` or `windows-only/`. Test paths are relative to `tests/`. The test column identifies the suites to extend. Existing coverage varies by family.

| Family and owner | Public routes, requirements and handling | Test owner |
| --- | --- | --- |
| `core/powerflow.ps1`, `version.ps1`, `recovery.ps1`, `whats-new.ps1` | Both available roots, bare overview, `update` / `-u` / `--update` with existing explicit consent, `check`, `new [version]`, `version` / `-v`, `status`, `help` / `-h`, `find`, `reminders` and `recovery`. Keep legacy fallbacks, interactive restrictions and offline replay. Preserve `powerflow-uninstall` alone. | `core/pfw-routing.ps1`, `core/update-confirmation.ps1`, `core/whats-new.ps1` |
| `help/menu.ps1` and `shell/lessons.ps1` | `pwsh-h` / `pwsh-help`, section and lesson topics, advanced finder and existing flags. Separate `lesson` / `l` from execution. Preserve education verbosity, Bash helpers and learning wrappers. | `core/command-compatibility.ps1`, `shell/run.ps1`, `flags/convention.ps1` |
| `proxmox/command.ps1`, `help.ps1`, `resource-pool-catalog.ps1` | Whole [PMX inventory](command-inventory.md#specialist-catalogues), direct `guest` wrapper, offline help and inline flags. Preserve argument order, platform/transport restrictions, change warnings, dry runs and console distinctions. Add selectors and variants to the same action records. | `proxmox/help-surface.ps1`, `proxmox/resource-pool-routing.ps1`, `proxmox/clone-pool.ps1` |
| `yubikey/command.ps1`, `catalog.ps1` | Expand all eight entries into global detail as well as the finder. Keep dry-run semantics, tools and device prerequisites. No hardware checks during discovery. | `yubikey/run.ps1` |
| `containers/containers.ps1` | For each of `dkr` and `pman` retain bare list/filter, `help`, `inspect [name]` / `show [name]` with JSON, `shell [name]` / `sh`, `logs [name] [count]` with tail, raw, all and follow, `stores [kind]` / `store`, `up/down [stack]`, `start/stop/restart [names…]`. Preserve picker, compose and engine-specific options and confirmation. | `containers/behaviour.ps1`, `containers/log-view.ps1` |
| `network/servers.ps1` | `srv` picker, `<name>` connect, `<name> info` after authentication, `add <name> <user@host[:port]>`, `rm/remove <name> [-f]`, `rename <old> <new>`, `list/ls` and `help`. Never read or reveal real entries for help. | `network/authenticated-info.ps1`, `network/public-output.ps1` |
| `github/command.ps1` | `github`, `org [name]`, `token status`, `token reset`, `stale` including age, Pages and count filters, help and `gh-l` family. Distinguish removing saved credentials from changing an environment variable. | `github/repository-review.ps1` |
| `git/branches.ps1`, `interactive.ps1`, `reset.ps1`, `release.ps1` | `git-p` / `git-pick` copies a selected commit hash. `git-cm` requires exactly one local branch named `main` or `master`. Include `git-f`, `git-next` and force deletion with risk labels. `release`, `release setup`, `release help`, `setup --help` require different handling from legacy `git-rl` and `git-release` help flags that open setup. Preserve Git, picker and remote prerequisites. | `git/shared-actions.ps1`, `git/cleanup-safety.ps1`, `git/release-command.ps1`, `git/release-setup.ps1` |
| `navigation/nav.ps1`, `roots.ps1`, `projects.ps1`, `directory.ps1` | `nav` / `z`, path, query, named starting point, `b <name>` and `b . [name]`, `list/l`, `create-b/cb`, `delete-b/db`, `rename-b/rb`, `roots` add/a, rm/remove/d and reset, anchor creation, `anchors/anchor` and rm/remove/d/delete, `setup [path] [name] …`. Keep jump aliases and directory depth shortcuts. No private bookmark or project scan in help. | `navigation/run.ps1`, `navigation/anchors.ps1` |
| `system/storage.ps1`, `apps.ps1` | Volumes and volume target, report, apps, big, docker, root and help. Keep compatibility wrappers with their options. Include folder targets only when present in the implementation branch. Avoid volume enumeration when generating global examples. | `storage/storage-behaviour.ps1`, `storage/run.ps1` |
| `system/health.ps1`, `shutdown.ps1`, `team-room.ps1` | Cover health drill-downs, system, storage, export, power, crashes, BIOS, RAM filters, cap value/restore, host rename, shutdown options and room start/stop with existing support checks. Keep action warnings distinct from inspection. | `core/command-compatibility.ps1`, `safety/run.ps1` |
| `platform/windows/bindings.ps1`, `windows-only/coreutils.ps1`, `windows-only/wsl.ps1`, `terminal/tabs.ps1` | Windows also resolves `which`, `pwd` → `Get-Location`, `grep` → `Select-String` and `less` → `more` outside the registry. Document owned helpers or compatibility targets. Respect PowerShell's existing `pwd` and user collisions. WSL launchers, `mkdir`, `touch` and `rmdir` are Windows registrations. Preserve Linux native tools. | `windows/run.ps1`, `shell/run.ps1`, `core/command-compatibility.ps1` |
| `files/listing.ps1`, `operations.ps1`, `clipboard.ps1`, `rename.ps1`, `projects/create-next.ps1` | Preserve list presets and flags, move versus cut, paste/cancel, copy/paste path safety, rename, conditional `op` and project template safeguards. Linux `del` and `mvf` remain available without claiming `rm` or `mv`. | `files/run.ps1`, `core/project-templates.ps1` |
| `shell/keys.ps1` and `system/` preference owners | See the [migration table](implementation-plan.md#3-route-preferences-through-existing-owners). Verify actual OS availability. A loaded function can still be unsupported on this platform. | `core/pfw-routing.ps1`, `flags/run.ps1`, `windows/font-prerequisite.ps1` |

## Remaining proof

Freeze the above before changing behaviour. Record an expected action ID, route tokens, argument order, owner, platform, prerequisite, visibility, warning, example and test per branch. Include dynamic registrations and conditional optional tools. Classify internal functions, adapter helpers, private configuration operations and native passthroughs separately. Omit them from public results unless a PowerFlow-owned wrapper is the actual entry point.

Compare expected public routes against the applicable manual, detail search, finder and completer in both directions. Expand variants within an action. Fail on duplicate IDs, collisions, stale examples, broken aliases and uncovered variants. Remove a nested action such as `dkr inspect` while retaining `dkr` and prove the comparison fails. Repeat with an alias, a platform-only record and a PMX syntax variant. Record exclusions and any unavailable tests individually. The current report covers metadata and selected dispatch probes. Full branch execution with disposable adapters and the post-change comparison remain open.
