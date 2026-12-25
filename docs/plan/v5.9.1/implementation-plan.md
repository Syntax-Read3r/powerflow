# PowerFlow v5.9.1 · Proxmox VM console access

**Approved with a current and pending inventory amendment** · 24 December 2026 · [Investigation and baseline](implementation-notes.md)

All six implementation phases are complete. The owner authorised the [v5.9.1 release](https://github.com/Syntax-Read3r/powerflow/releases/tag/v5.9.1) on 25 December 2026. [Verification and live acceptance steps](verification.md) record the remaining operator checks.

## Goal

Let an administrator in an existing root session on the owning Proxmox host inspect local QEMU serial sockets or open a running VM's native console in the same terminal, leaving authentication entirely to the guest.

## Scope and experience

| Command | Expected behavior |
| --- | --- |
| `pmx console` | Search running local VMs by ID or name. Show the host, VMID, name and pool when known. Enter selects one VM. Esc returns quietly to the host. |
| `pmx console <vmid>` | Open one exact eligible VM by numeric ID. A single configured socket needs no picker. |
| `pmx console <name>` | Resolve a unique full name. List matching IDs for duplicates, including ineligible matches. Never select a partial match. |
| `pmx console --check` | Without attaching or prompting, show every local QEMU VM and template in numeric order, including stopped guests. Work with redirected input and without fzf. |

`--check` stands alone. The global help shortcuts take precedence everywhere. No new remote path, privilege escalation, automatic VM start, serial configuration, guest agent, login automation, forwarding, service change, SSH change, credential storage or extra dependency. Preserve `pmx tree`, `pmx guest`, `pmx id`, `srv`, all YubiKey material and the entire v5.10.0 directory. Keep unrelated edits and private examples outside the feature.

## Ordered implementation after approval

### 1. Define the public command and its boundaries

- In `components/proxmox/command.ps1` dispatch one `console` family after global help. In new `components/proxmox/console.ps1` distinguish a missing selector from an explicitly empty selector. Reject invalid IDs, control characters, wildcards, option-like values, extra tokens and mixed check/selector forms before any host access.
- Add four distinct executable examples, prerequisites, native equivalents, session warnings and exit instructions to `components/proxmox/help.ps1`. Show the check as read-only and clearly label interactive sessions. Preserve the existing `pmx` registry entry and shared page. Complete `--check` without querying inventory. No new alias or topic page.
- Load the new modules in `Microsoft.PowerShell_profile.ps1` after their VM and tree helpers and before help and dispatch. Record responsibilities in `IMPORT_ORDER.md` and `COMPONENTS.md`.

### 2. Establish a local read boundary

- Add matching `platform/linux/adapters/proxmox-console.ps1` and `platform/windows/adapters/proxmox-console.ps1` contracts. Windows and unsupported hosts should explain how to sign in to the owning node. Require existing local root privileges for both operations. Attach additionally requires a real interactive terminal and trusted native `qm`. Inventory requires only the read tools.
- Reuse the local privilege checks, validated VMID and node tokens, current configuration arguments and strict JSON readers from the management and resource-pool adapters. Pin trusted executable paths, disable proxying and permit only fixed local read operations. Resolve exactly one local node. Never use saved PMX transport, a hostname guess or an SSH fallback.
- In new `components/proxmox/console-inventory.ps1` build the inventory from the local QEMU index and inspect detailed runtime state. Use local cluster metadata only for optional pool labels and explaining a container or a different owner. It cannot make a guest eligible. Fail safely on missing, contradictory or unsafe identities.

### 3. Make the read-only check useful on sparse hosts

- Read current and pending values together once per listed VM. The [Proxmox pending API](https://github.com/proxmox/qemu-server/blob/master/src/PVE/API2/Qemu.pm#L1937-L1998) and [row builder](https://github.com/proxmox/pve-guest-common/blob/master/src/PVE/GuestHelpers.pm#L234-L271) expose `value`, `pending` and `delete` (1 or 2). Only a current `socket` on serial0 through serial3 can be selected. Show ● Configured, ◷ Pending, ○ Missing or ? Unknown. Show additions, replacements and removals alongside current ports. A restart requires the administrator's own maintenance decision. Failed, empty or contradictory records make coverage incomplete. A failed listing is an error. A valid empty list is a successful empty state.
- In `components/proxmox/console-inventory.ps1` reuse the tree's styling and cell-width helpers for aligned IDs, names, states, templates and sorted ports. Wrap narrow output without losing identifiers. Support plain, redirected and no-colour output. End with counts and **Guest logins were not tested**. Keep optional verbose diagnostics limited to safe failure categories and timings.
- Compare sequential reads with at most three concurrent local configuration reads. Bound each read, isolate failures, clean up workers and preserve numeric ordering. Keep the sequential path if concurrency compromises correctness or proves slower. Avoid repeat process discovery, disk, network and agent queries. Do not cache results across calls.

### 4. Reuse selection and revalidate immediately before opening

- Factor the shared matching and single-selection logic from `components/proxmox/vm-read.ps1` to accept prepared rows. Retain the existing defaults for every other caller. Reuse `Test-PmxCanPick`, the cancellation envelope and display sanitisation in `shared.ps1`. Validate the returned ID against the original eligible set. Handle no match, missing fzf, no eligible guests and cancellation separately. Show an explicit ID example when the picker is unavailable.
- Keep the running-only picker independent of a full socket scan. Inspect only the selected VM. With several supported sockets, require a deliberate port choice with cancellation. With none, say “This VM has no active serial console. Try its Console tab in the private Proxmox web interface if a display is available.” An unreadable configuration must never be described as missing a socket.
- After the last prompt, refresh local ownership, exact identity, name uniqueness where applicable, VMID, runtime identity and state, template and lock flags, current configuration and selected socket. Reuse `Test-PmxVmSnapshotIdentity`, `Get-PmxVmUuid` and `Get-PmxConfigDigest` where applicable. Compare the running instance across selection and recheck. Refuse stale, moved, replaced, stopped, paused, suspended, locked or unverifiable targets. Never substitute another VM or port. Explain the reason and suggest refreshing.

### 5. Hand off the real terminal

- In `components/proxmox/console.ps1` show the host, VM and port. Explain that a guest login service may be absent. If the console is blank or someone else is signed in, press **Ctrl+O** without typing into the session. For your own shell, sign out until the login prompt returns, then detach. Reconnect after an interruption to check whether you are still signed in.
- In the Linux adapter launch trusted `qm` directly with the separate arguments `terminal`, the validated numeric ID, `--iface` and the allow-listed port. Inherit the terminal. No shell string, stream capture, keystroke injection, logging, transcript, retry, takeover or automatic session timeout. Keep invocation separate from result retrieval. Restore terminal settings on return, interruption or failure.
- Identify the original host and VM on return. Preserve the native exit status when available. Give safe retry guidance if busy or unsuccessful. A clean exit or detach establishes neither login nor logout. Never infer a busy session by inspecting guest output.

### 6. Verify and document

- Add `tests/proxmox/console-routing.ps1`, `console-inventory.ps1` and `console-terminal.ps1` with isolated fixtures. Extend `tests/proxmox/run.ps1`, `help-surface.ps1`, `fixtures/expected-actions.txt`, `picker-cancellation.ps1` and `guest-packaging.ps1`. Check the full 113-action reference, examples, inline help, invalid syntax, narrow rendering, no pre-help side effects, packaging and compatibility.
- Exercise selection, tampered picker results, cancellation, stale state between prompts, missing tools, unsupported hosts, non-root and redirected use, all port types, multiple sockets, empty and failed lists, partial results, unknown states, changed identity and all return paths. Assert exact native argument boundaries, zero writes, zero SSH and agent operations, and zero attempts to attach during a check.
- Run the Proxmox and network suites plus relevant local gates on Windows and Linux. Use a disposable Linux pseudo-terminal and fake native program to verify terminal inheritance, interruption and restoration without any guest traffic. Compare wide, narrow and plain captures to the existing tree. Measure elapsed times, process counts and maximum concurrency on synthetic nine-guest and larger inventories. Include one template and one configured socket in the nine-guest case.
- Update `README.md`, `docs/proxmox.md`, `CHANGELOG.md` under v5.9.1 Unreleased, the master checklist and `docs/plan/v5.9.1/verification.md`. Use the existing version writer in `components/git/version-files.ps1` for the requested local `config/PowerFlow.settings.ps1` metadata after approval. Verify exactly 5.9.1. Do not run `release`, tag, push or publish.
- **Separate permission required for live verification.** Leave the real login, guest identity, sign-out, Ctrl+O, blank or interrupted session recovery and host performance checks pending until an authorised disposable VM and host are available. Use an already suitable environment without disabling SSH or the agent. Report any unverified behavior explicitly.

## Rollback

Revert only the console routes, imports, new modules, tests, documentation and local metadata from this work. Restore the original resolver behavior and confirm the 109-action help, existing pickers and tree fixtures still pass. There is no guest, host, saved connection or register migration to undo.
