# PMX pools and startup findings

## Baseline · 20 December 2026

The checkout is on main at v5.3.0 (`f4a52df`). There was no local or remote v5.4.0 tag. Storage drill-down, plan moves and documentation edits are already present. Keep them intact. The supplied references are command contracts, a startup patch and synthetic test data. There is no HTML interface.

I ran the existing router with an offline connection trap. Bare `pmx pool` suggested `pmx pools`. The latter and bare local `pmx storage` reached the storage view, while `pmx storage list` reached managed storage. Inline help looked up entire operand strings such as `pool move 204 web/demo`. Resolve only command words for these new help routes before parsing arguments.

## Findings and decisions

- The supplied startup patch matches this baseline except for the component registry, where other documentation has moved. Integrate the matching hunks and merge the registry by hand. Check the desired VM configuration independently of current power. Show HA explicitly in the terminal, keep explanations inside JSON, and guard the local service read with a unique, exact owner match.
- The existing QEMU inventory projection drops LXC and pool fields. The management JSON parser returned the same null value for `[]` and `null` and a scalar for one row. Add strict collection reads for this feature and preserve the old VM output contract. Read the index independently to retain empty groups.
- The [cluster API](https://github.com/proxmox/pve-manager/blob/b9984c6d90a4bd80ab72dc2088c1b9103fb167b1/PVE/API2/Cluster.pm#L567-L579) can omit membership based on permissions. Require positive visibility evidence before treating a missing field as unassigned. Partial reads must never reveal members visible only in a detail response. Ordinal full IDs distinguish case variants, siblings and repeated leaf names.
- The [pool API](https://github.com/proxmox/pve-manager/blob/b9984c6d90a4bd80ab72dc2088c1b9103fb167b1/PVE/API2/Pool.pm#L270-L350) accepts a single transfer but cannot condition it on the expected source. Recheck immediately before submission. Distinguish a changed plan, a definite refusal, an observed result after a dropped reply and a verified result. Use fresh direct membership on both sides. Never retry a write.
- The existing confirmation handles dry runs and redirected terminals. The generic mutation helper treats transport failure as rejection. Reuse the confirmation and audit policy with separate pool verification. Keep private connection material, pool names and raw errors out of the audit.
- The kit verifier confirmed 79 pending cases, seven help topics and eight synthetic guests. Its consistency checks do not exercise the app. Keep those files byte-for-byte and add E1–E6 separately.

## Implementation record · 20 December 2026

All five steps in the [local plan](implementation-plan.md) are complete. The owner subsequently approved publication of v5.4.0. The [verification report](verification.md) records the simulated scope and release checks.

### File inventory

| Area | Files and responsibility |
| --- | --- |
| Loading and routes | `Microsoft.PowerShell_profile.ps1` loads the new modules before help and dispatch. In `components/proxmox/`, `command.ps1` dispatches and resolves inline help, `help.ps1` renders the overview and topics, and `resource-pool-catalog.ps1` owns pool syntax, flags and examples. Only PMX registers a command. |
| Pool inventory | `components/proxmox/resource-pool-model.ps1` joins full paths and VMIDs. `resource-pool-read.ps1` produces the shared model for text and JSON. `resource-pool-change.ps1` plans, confirms, rechecks, applies once and verifies. |
| Common behaviour | `components/proxmox/vm-read.ps1` checks startup. `shared.ps1` strips control characters and avoids redirected pickers. `config.ps1` keeps exception details out of audit warnings. |
| Transport | `platform/common/proxmox-resource-pools.ps1` builds fixed operations, preserves collection shapes and checks transfer support. Both `platform/linux/adapters/proxmox-management.ps1` and `platform/windows/adapters/proxmox-management.ps1` expose these operations and the owner service query. |
| Tests | In `tests/proxmox/`, added `resource-pool-fixture.ps1`, `resource-pool-routing.ps1`, `resource-pool-adapter.ps1`, `resource-pool-model.ps1`, `resource-pool-existing.ps1`, `resource-pool-changes.ps1`, `resource-pool-evidence.ps1`, `autostart-adapter.ps1`, `vm-autostart.ps1` and the three `fixtures/resource-pools/` inputs. Updated `run.ps1`, `guest-management.ps1`, `guest-packaging.ps1`, `help-surface.ps1` and `route-suggestions.ps1`. |
| Guides and evidence | `README.md`, `COMPONENTS.md`, `IMPORT_ORDER.md`, `docs/features.md`, `docs/proxmox-resource-pools.md`, these version notes, evidence and session log. `CHANGELOG.md` records the minor update. Narrow `.gitignore` entries keep local handoff files out of normal staging. |

### Decisions after exercising the commands

- Applied the matching startup patch hunks and reconciled the existing registry edits manually. Added explicit HA, failure and JSON behaviour, stricter owner matching, valid-setting checks and help before operand validation. A malformed answer stays unknown even when the service read succeeds.
- Use successful unrestricted local management or a saved SSH target explicitly identifying root as coverage evidence. Missing membership under other SSH identities stays unknown. Inventory warnings block changes. Only an exact matching parent can support child creation. A case-only new path is refused to avoid a misleading duplicate.
- There is no local membership cache or startup dependency. Direct details must agree with the visible inventory. A dedicated strict parser leaves existing VM JSON intact. Templates keep their IDs. Cluster and VM comparison data stays in memory. An uncertain request may trigger one extra readback after 250 ms, never another mutation.
- On an 80-column terminal two initial warnings wrapped mid-word. Shortened them, added a length assertion and checked the real prompt again with synthetic responses. The guest, tree and pool command collision checks pass on repeated profile loads.

### Rollback

Remove the scoped PMX routes and loader entries together with their modules, adapter additions, tests and documentation. Preserve adjacent edits that predate this work. Rerun the baseline PMX suite. There is no local inventory migration or server change to reverse from these tests.
