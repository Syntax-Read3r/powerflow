# v5.9.4 investigation | Discovery and shared behaviour

[Plan](implementation-plan.md) · [Command map](command-map.md) · [Checklist](checklist.md) · [Source comparison for all versions](../v5.9.3/implementation-notes.md)

## Audit reconciliation

The same-name adapter calculation reproduced on the audit source, tag and working files. Count functions without an enclosing function in `platform/linux/adapters/` and `platform/windows/adapters/`. Compare PowerShell AST body text after normalising CRLF. Of 195 pairs, 51 match the supplied list exactly. Fifty whole declarations match. Spacing before the body of `Get-NerdFontName` accounts for the difference. The nested `Get-Field` is already inside its parent. Leave the other 144 pairs under separate review. Identical text can still resolve different commands, scope or platform state.

| Audit action | Rows | Disposition |
| --- | ---: | --- |
| Group | 56 | Planned discovery changes in the [map](command-map.md). Existing delegations stay. Conditional public names depend on conflict checks and release policy. |
| Merge | 23 | Ten groups. File move, parents, WSL, editors and shutdown appear in the map. Commit steps, branch checks, reachability, agent parsing and VM checks have boundaries below. |
| Share | 102 | 51 pairs in the table below. Prioritise 40 pairs, keep the 11 small pairs local unless a contract-level benefit emerges. |
| Review | 22 | Six platform declarations, four helpers, history, eight shell compatibility entries, two tab or input entries and one shell exit. Retain callable forms. Repair demonstrable defects. |
| Split | 13 | Review twelve workflows including both implementations of the PowerShell updater. Extract only tested boundaries listed below. |
| Defer | 20 | Seven team-room and five lesson definitions, three startup checks, key setup and four permission declarations. Measure before changing when they run. |

## Adapter evidence and boundaries

Each filename below exists under **both** adapter directories. Counts are lines on one side including comments and whitespace. They do not estimate time or code savings.

| File | Pairs | Lines | Decision |
| --- | ---: | ---: | --- |
| `proxmox-management.ps1` | 23 | 589 | Plan pure result builders, parameter checks, query and change tokens, parse diagnostics, redaction and native text first. Retain platform wrappers for transport, identity, privileges, timeouts, SSH and change execution. Separate platform root tests and connection resolution. Existing common pool, agent and first-boot imports show the pattern. |
| `container.ps1` | 15 | 304 | Plan noise filtering, inspect state, resource and store mapping first. Keep engine detection, connection context, argument boundaries, stdout/stderr, compose, lifecycle and interactive hand-off independently verifiable. |
| `ssh-session.ps1` | 2 | 60 | Share private result shaping. Move common orchestration only if trust, interactive streams, exit and cleanup survive both hosts. Native launch stays behind the adapter. |
| `apps.ps1` | 2 | 25 | Retain measurement and permanent deletion locally. Review permissions and link semantics before any extraction. |
| `env.ps1`, `fonts.ps1` | 1 + 1 | 4 + 1 | Retain tiny labels and defaults. Keep font detection and installation platform-specific. |
| `guest-ssh.ps1` | 3 | 6 | Already delegates to common guest SSH code. Retain public wrappers. |
| `health.ps1`, `locations.ps1` | 1 + 2 | 17 + 9 | Vendor formatting is an optional pure helper. Retain identity and navigation locations locally. |
| `proxmox-zfs.ps1` | 1 | 1 | Retain the apply gate. Never enable a mutation through common code. |
| **Total** | **51** | **1,016** | First three families cover 40 pairs and 953 lines. |

## Findings that change the draft

- `components/navigation/directory.ps1` 218–228 reads `NAV_HISTORY[-2]` and binds `cd-`. The product search found no writer. After a normal directory change in a clean no-profile scope, both spellings said “No previous directory in history”. Verify full-profile behaviour first. Prefer PowerShell's existing session location history after testing repeated back, missing folders and provider changes. Avoid a second persistent path log.
- `Microsoft.PowerShell_profile.ps1` 173 loads `components/terminal/tabs.ps1` on both platforms. Its registrations at 68–73 say Windows, although `platform/linux/adapters/terminal.ps1` implements tmux. In a registry simulation `open-t` was callable in both modes and listed only in Windows mode. Correct discovery, retain tmux and test the missing-session guidance. This simulation did not exercise a real tmux session.
- `components/proxmox/shared.ps1` 306 (`Get-PmxAgentSetting`) and `network-config-model.ps1` 89 (`Get-PmxVmAgentConfiguration`) disagree. In a synthetic run, `garbage` returned Unknown in the strict parser and Configured true in the network view. `enabled=0,enabled=1` and `1,enabled=0` returned Unknown versus false. Native Booleans returned Unknown versus their Boolean value. Plain `1` and `0` agreed. Preserve the strict parser for raw configuration, allow typed Booleans only where the source contract supports them, keep absence distinguishable from failed reads and never use display text to decide whether to query an agent.
- `components/network/servers.ps1` 53–126 duplicates a TCP probe in `Test-ServerOnline` and `Get-PFHostReachability` and ping fallback because parallel runspaces cannot see local functions. Share a self-contained, trusted adapter routine independently available there. Retain 1,200 ms TCP, 800 ms ping and throttle 8 defaults, key mapping, disposal, privacy and three public results. An open port proves no SSH authentication.
- `components/git/commit.ps1` and `components/git/rollback.ps1` share candidate selection and staging concerns. Preserve rollback version checks and branch decisions. `components/git/branches.ps1` has three deletion paths through `git-bd`, `git-bd-force` and `Invoke-DeleteBranch`. A common local validator must preserve force distinctions and separate remote consent. `components/proxmox/vm-change.ps1` 711 (`Invoke-PmxVmCpuSet`) and 759 (`Invoke-PmxVmMemorySet`) share guard structure. Preserve independent CPU and memory bounds, locks, pending settings, fresh readback and failure rules.
- Only declarations or comments were found in product scripts for seven names. Keep `Get-FileManagerName`, `Get-TerminalName` and `Test-TerminalSupport` in both `openers.ps1` / `terminal.ps1` contracts. `tests/storage/storage-behaviour.ps1` uses `Get-PFEducationTopics` and `Test-PFEducationTopic` from `components/shared/educate.ps1`. `tests/shell/timerange.ps1` exercises `ConvertTo-PFTimeRange` from `components/shared/timerange.ps1`. No deletion follows from these counts.
- `components/shared/outcome.ps1` 103 reads the previous native exit code even when the block launched nothing. Seeding a prior failure and returning only a text payload produced two outputs, the payload and False. Defer adoption of `Invoke-PFNativeStep` until fresh exit, zero native calls, launch error and stream contracts are tested. Never rely on the truthiness of an output array.
- `Microsoft.PowerShell_profile.ps1` orders lessons before teach and brothers and checks update/dependency switches after loading. `components/shell/keys.ps1` binds at import. `platform/linux/adapters/perms.ps1` compiles a type during load. Reading umask temporarily changes the process mask. Test type reuse in new scopes and immediate restoration in an isolated process. Preserve Windows stubs. No measured case for delaying key bindings, integrity checks, dependency consent or notices exists yet.

## Large workflow review

All paths below are relative to `components/` except the adapter row. Keep workflow owners and signatures. Size alone does not justify a split.

| Existing file and function | Candidate seam and protected behaviour |
| --- | --- |
| `git/remote.ps1` · `Create-RemoteRepository` | Separate validation from creation. Preserve visibility, confirmation and remote selection. |
| `system/apps.ps1` · `Invoke-AppAction` | Separate menu selection from action. Revalidate chosen object and keep deletion consent. |
| `containers/containers.ps1` · `Invoke-PFContainerCommand` | Parse once. Preserve shared Docker/Podman engine and native interactive routes. |
| `git/release.ps1` · `Invoke-PFRelease` | Separate help and setup routing from publishing. Keep migration defaults and read-only help. |
| `proxmox/vm-change.ps1` · `Invoke-PmxVmClone` | Retain the proven planner and revalidation chain. No broad clone rewrite. |
| `files/listing.ps1` · `ls` | Isolate argument and root resolution from listing and tree output. |
| `navigation/nav.ps1` · `nav` | Separate lookup and pick from changing directory and saving state. |
| `proxmox/guest-operations.ps1` · `New-PmxGuestRemoteScript` | Retain packaging boundary, quoting and payload checks. Never execute a generated script in a test. |
| `system/sysconfig.ps1` · `pwsh-config` | Keep privileged configuration distinct from file editors. |
| `system/health.ps1` · `Show-PFMachineHealth` | Separate section selection from sampling. Defer view formatting to v5.9.5. |
| `network/servers.ps1` · `srv` | Share reachability only. Preserve private inventory, authenticated info and native sessions. |
| `platform/linux/adapters/pwsh-update.ps1` and `platform/windows/adapters/pwsh-update.ps1` · `Invoke-PowerShellUpdate` | Retain individual package manager, privilege and restart paths. Keep PowerShell upgrades distinct from PowerFlow updates. |

No startup claim, new binding, alias retirement or live system change follows from this investigation.
