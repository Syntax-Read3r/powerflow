# PowerFlow v5.9.6 implementation plan

**Implementation complete · release authorised · 26 December 2026**

[Verification and limitations](verification.md)
[Investigation notes](implementation-notes.md) · [Command coverage](command-coverage.md) · [Measured inventory](command-inventory.md) · [Checklist](checklist.md)

**Goal.** Let a user discover every applicable PowerFlow action offline, inspect guest and host resources on demand, and safely choose or create a pool for a two-argument VM move.

## Scope and decisions

- Plan the three workstreams together. Ship each spelling with its handler, discovery record, tests and safety information. Preserve the v5.9.5 terminal helpers, plain tree, existing scripts, single PMX manual, platform ownership and local work on folder storage.
- The supplied brief governs behaviour. Follow the HTML for grouping, order, emphasis, navigation and feedback. Replace browser-only expansion with a continuous terminal manual. Use synthetic fixtures only. Keep private inputs outside the install, public docs, tests, logs and release assets.
- Exclude startup optimisation, `pfw uninstall`, enrolment, new dependencies, agent installation, guest modification, unrelated route changes and automatic repair. No persistent inventory or new credentials. No live operations or publication in this plan.
- **Release numbering.** Use the owner's v5.9.6 assignment for this release. This is an exception to the usual minor bump for new commands. Keep v5.10.0 reserved.
- **Defaults in this implementation.** Reject repeated shorthand selectors (`pmx -t -t`). Use `pmx tree -t` or `pmx -t --table` for table output. Require explicit selection for a single typo suggestion. Offer creation only with positive proof of visibility. Offer full paths for completion from a previously authorised, session-scoped snapshot only. Keep host storage unknown where independence cannot be proved.

## 1. Freeze contracts and reproduce the gaps

1. Recheck `git status` and actual target branch, isolate owner changes and reproduce the [observations](command-coverage.md#reproductions-on-both-platforms) with disposable profiles and failing transport, write, prompt and credential stubs. Keep tag and working-tree captures separate.
2. Extend `tests/core/fixtures/public-routes.json` and `tests/core/command-compatibility.ps1` with a separately reviewed action matrix in new `tests/core/fixtures/help-actions.json`. Populate from actual dispatcher branches, registrations, optional modules, platform bindings and typed syntax. Trace each distinct default, prerequisite, alias and test to its owner. Never derive expected actions from the renderer.
3. In new `tests/core/help-actions.ps1` and existing `tests/proxmox/help-surface.ps1` first prove split/quoted failures, missing nested routes and completion gaps. Remove a child with its parent intact in a test copy. Detect a stale entry in the reverse direction. Use dynamic comparisons for specialist catalogues and independent branch assertions.
4. Freeze ordinary text, JSON bytes, query counts and output preferences in `tests/proxmox/resource-pool-tree.ps1`, `resource-pool-routing.ps1` and `resource-pool-existing.ps1`. Include clone placement and non-tree PMX routes. Preserve existing safeguards in both test and runtime branches.

**Exit evidence.** Reproducible before-state on both platforms, failing cases explained, fixture inventory and measurements recorded. Keep the test changes isolated until the matching implementation passes.

## 2. Build one offline help catalogue and render all views

- Extend `components/help/registry.ps1` with optional metadata and a registration revision. Add `components/help/catalog.ps1` for lazy aggregation and lookup. Load definitions through `Microsoft.PowerShell_profile.ps1` in dependency order. Keep startup limited to lightweight registration. Key cached results by platform, available owned roots and revision. Invalidate on late registration, metadata change or reload. Keep full help in memory independent of a writable preview directory.
- Use stable action IDs. Keep preferred syntax, variants, true aliases, legacy wrappers, search-only hints, task group, ordering, role, platform, requirements, defaults, safety text and inert examples distinct. Validate unique IDs, label ownership and handler references. Map IDs to accepted syntax explicitly. For example, `dashboard` describes bare `pmx` and device selectors precede the operation in legacy disk inspection. Preserve every specialised form using `components/proxmox/help.ps1` and `components/yubikey/catalog.ps1`. Keep `pmx help` complete and standalone. Inline help takes precedence before any session or side effect. Preserve guidance for unsupported scoped PMX help.
- Add missing metadata at the owners in the [route review](command-coverage.md#independent-route-review), especially `components/containers/containers.ps1`, `components/network/servers.ps1`, `components/github/command.ps1`, `components/git/release.ps1`, `components/git/branches.ps1`, `components/git/interactive.ps1`, `components/navigation/nav.ps1`, `components/system/storage.ps1`, `components/terminal/tabs.ps1` and `platform/windows/bindings.ps1`. Keep old names searchable and correct misleading syntax without changing the associated behaviours. Do not register internal handlers or claim unowned native names.
- In `components/core/powerflow.ps1` handle `help` and `-h` locally before the generic one-value check. Join validated literal topic tokens, including flag-shaped words after a topic, and normalise whitespace. Reject nulls, arrays, controls and invalid extra mode arguments. Reserve standalone `--all` for full detail. Preserve education and special punctuation shortcuts. Never evaluate input, examples or preview contents. Preserve `new [version]`, strict update consent, bare overview, redirects and all other arities.
- In `components/help/menu.ps1` render installed version, platform and one search hint, then compact task groups with common actions first. Show `pfw (powerflow)` once if both are owned. Print each applicable action once with short shortcuts, examples where arguments matter and text warnings. `pfw help --all` adds complete syntax, aliases, prerequisites, defaults and consequences. Exact lookup shows the preferred form, purpose and any changed default before related matches. Preserve section, lesson, old name, educational and unknown-topic behaviour. Keep `pwsh-h`, `pwsh-help` and advanced mode compatible.
- Use the same applicable records for `pfw find` and command completion. Validate returned picker identity against displayed rows. Pressing Enter shows detail only. Cancel silently, distinguish empty results from errors and fall back to the manual without waiting when running headless, piped, redirected or without fzf. Keep any existing preview cache content-safe, sanitised and free of command-derived shell arguments. Handle cache failure gracefully.
- Reuse `components/shared/terminal.ps1` for visible-cell wrapping and colour. Stack task labels above commands when narrow, wrap between commands first and preserve meaning without colour or glyphs. No fake links or paging required. Preserve existing tab completion for release versions, update approval, PMX IDs and console flags. Offer only applicable, owned tokens. Never consult a server, device, private register or engine to assemble help.

**Exit evidence.** Plain manual, detailed lookup, finder, completion and PMX subset agree by action and syntax. Mutation checks fail for omitted nested forms. A script supplied as search text cannot run. Compare first and repeated calls, collision cases and three terminal widths.

## 3. Route preferences through existing owners

Extend `Get-PFShortForms` and `Invoke-PowerFlowCommand` in `components/core/powerflow.ps1` for both available roots. Use the existing handlers and `components/shared/flags.ps1`. Validate exact nested actions and argument counts before invoking any handler. Ensure global education parsing cannot silently drop or repurpose a required argument. Keep ownership checks for one, both or neither root. Retain the legacy names for at least one documented transition release, with removal a separate decision. No startup migration warnings.

| Preferred invocation | Compatibility and behaviour | Owner under `components/` |
| --- | --- | --- |
| `pfw keys [--rebind] [--educate]` | `pwsh-keys` shows bindings. Only explicit rebind replaces them. | `shell/keys.ps1` |
| `pfw edit profile`, `edit starship`, `edit terminal` | `pwsh-profile`, `pwsh-starship`, Windows `pwsh-settings`. Reuse the configured editor and correct active path. | `system/config-files.ps1` |
| `pfw path add <folder> [--system]` | `set-path` retains quoted paths, persistence, session update, duplicate and missing-path checks. Require explicit elevation checks for machine scope. | `system/path.ps1` |
| `pfw autostart [status]`, `autostart on`, `autostart off` | Linux. New bare form reads state. Old bare `pwsh-autologin` still means on. Map the old status, on and off independently. Explain Bash after login, normal authentication and recovery if PowerShell disappears. | `system/login.ps1` |
| `pfw bash` | Linux `pwsh-exit`. Warn that leaving Bash ends PowerShell and can disconnect SSH. | `system/login.ps1` |
| `pfw system [setting]` | `pwsh-config`, same OS support and privileges. | `system/sysconfig.ps1` |
| `pfw font status` and `pfw font install` | `pwsh-font --status` checks. Legacy bare `pwsh-font` installs. Missing or unknown new action must never install. | `system/fonts.ps1` |
| `pfw startup apps [list\|open\|add <path>]` | `start-folder` / `startup`, retain the desktop manager and explicit list mode. Reject malformed actions before the interactive fallback. Keep separate from shell login. | `system/startup.ps1` |

**Exit evidence.** Run `tests/core/pfw-routing.ps1`, `tests/core/update-confirmation.ps1` and `tests/flags/convention.ps1` with disposable state and mocked adapters. Assert old and new defaults, exact forwarding, unsupported platforms, refusal and reloading after saved changes. Wrong arity, help, preview and completion must not launch editors, install, rebind or write settings.

## 4. Add opt-in tree selectors and resource data

### Parse before connecting

In `components/proxmox/command.ps1`, `resource-pool-catalog.ps1`, `shared.ps1` and `help.ps1` resolve only the first raw token as a selector after offline help precedence. Inspect case before lowercasing. Keep the shared strict argument parser and VM setters separate. Generate display, search and contextual completion forms from the same metric definitions.

| Input | Meaning |
| --- | --- |
| `pmx tree` or `pmx -t` | Plain tree, existing counts and output preferences |
| `pmx -s` or bare `pmx storage` | Preserve local physical storage and managed fallback. `pmx storage list` stays the VM image store view |
| `pmx -ts`, `-tm`, `-tc` | Disk, memory or CPU only. `pmx -c` also selects CPU |
| `pmx -tsm`, `-tsc`, `-tmc` | Each pair in display order |
| `pmx -tsmc` | Equivalent to `pmx -t -s -m -c` and `pmx tree --storage --memory --cpu` |

Accept distinct lowercase letters in any order, separate flags, bundles and mixed long forms, including `-tmcs`, `-ts -mc`, `-t -smc`, `tree -mc --storage`, `-t -m -s` and `-t -s -m`. Allow the word `storage` only as the first option of `tree` or unbundled `-t`. Always render Disk, RAM, CPU. Offer unused letters in completion and a canonical example in help.

Preserve `tree -t`, `pool list -t`, `-j`, `--table`, `--json`, `--explain` and `--show-native` outside bundles, including forced table over saved JSON. Reject `-tt`, `-tss`, `-ts --storage`, `-tsx`, `-st`, `-s -t`, standalone `-m`, uppercase bundles, repeated selectors, output conflicts, surplus words and invalid flags with one hint before I/O. Never expand flags for any other family.

### Keep the sampling cost explicit

Use `components/proxmox/config.ps1`, `resource-pool-read.ps1` and `resource-pool-model.ps1`. Keep a nullable, opt-in projection keyed by owning node, type and VMID. Preserve exact raw identity and detect duplicate, conflicting, stale or moved targets. Avoid adding fields to existing schema 1 objects. Continue using the current session and a single resource snapshot.

| Successful path | Maximum management reads |
| --- | --- |
| Plain tree | Three existing reads for nodes, pools and VM resources |
| CPU and/or RAM | Three, plus at most one shared selected-node status fallback. No guest queries |
| Disk | Add at most one backing-pool read, one current config per eligible visible QEMU guest and one filesystem read per eligible running QEMU guest |
| All three | At most `3 + 1 + 1 + Q + E`, where Q and E are those eligible subsets. No retries or per-guest connection discovery |

Add `components/proxmox/resource-pool-metrics.ps1` for validation, scheduling and joining results. Register it in `Microsoft.PowerShell_profile.ps1`. Use `resource-readings.ps1`, `disk-model.ps1` and `host.ps1` for shared domain logic. Keep OS and process work in `platform/common/proxmox-management.ps1`, `platform/common/proxmox-resource-pools.ps1` and the corresponding `platform/linux/adapters/proxmox-management.ps1` and `platform/windows/adapters/proxmox-management.ps1`. Review `platform/common/guest-ssh.ps1` for reusable bounded process handling. Keep the operation allowlist fixed and separate from change tokens.

1. Use valid `mem` and `maxmem` independently and describe Proxmox-reported memory, caching and ballooning. Keep `memhost` separate. Use the guest `cpu` fraction times 100 once and `maxcpu` as the vCPU count. Allow measured overhead above 100%. Never divide by the count again. Reject non-finite, negative, stale and invalid measurements. Keep valid allocations even when live values are absent.
2. Read current QEMU config with `Current=$true` on the owner. Sum verified unique attached boot and data disk sizes in bytes. Exclude removable media, cloud-init, EFI, TPM, state and unused entries. Reject ambiguous duplicates, unsupported media and missing sizes. Never accept parser-default zero as proof. Containers keep CPU/RAM and unsupported disk status without any QEMU calls.
3. For proven running non-template QEMU guests with enabled agents only, use a fixed node-aware read for `get-fsinfo`. Verify target API, schema, command, permissions and units against sanitised fixtures before enabling. Count independently identifiable local filesystems once. Exclude network, removable, pseudo, duplicate and bind mounts. Ambiguity or missing used bytes makes the total unknown. No agent for stopped, paused, unreachable, disabled or uncertain cases. Never request guest credentials, execute arbitrary scripts, start guests or substitute image size, disk counters or host allocation.
4. Match the selected node uniquely in `$Session.Nodes`. Prefer complete pairs from one snapshot. Use online node CPU/count and RAM/limit or one shared `node-status` fallback with `cpu`, `cpuinfo.cpus`, `memory.used` and `memory.total`. Calculate busy equivalents from the raw fraction times logical CPUs. Suppress offline live data. Never sum guest readings to estimate a host.
5. Reuse raw local ZFS data in `platform/linux/adapters/proxmox.ps1` only for a verified local target. Allow one constrained managed read for the selected node. Validate `alloc` and `size` before conversion. Show each unique pool once, aggregate only verified independent complete sources and label gaps for other backends. Never add overlapping storage aliases or root filesystem totals.
6. Bound parallelism, response size, call duration and total enrichment duration. Start fixture trials with four workers, three seconds per call and a twelve-second enrichment ceiling. Treat these as tuning candidates, subject to measurement on both transports. Schedule the host independently, preserve completed results and cancel outstanding processes and workers on timeout or interruption. No per-VM prompt, silent retries or full-cluster wait for a stalled guest.

**Exit evidence.** Exercise the adapter allowlist, call budgets, bound enforcement, parsing and missing data with synthetic inputs. Prove that no mutation can run and that an unsupported API fails to unknown without losing the base tree.

## 5. Render the selected measurements and preserve output contracts

Change `components/proxmox/resource-pool-tree.ps1`, `resource-pool-read.ps1` and `resource-pool-metrics.ps1`. Reuse `components/shared/terminal.ps1` for visible width, escaping and plain fallback. Keep the existing state and connected guides, empty branches, unassigned and unknown membership, templates and counts. Never infer assignment from names or planned ranges.

Wide synthetic example for `pmx -tsmc`

```text
Resource pools                State        Disk GiB     RAM GiB    CPU · vCPUs
├── Studio
│   └── VM  421  demo         ● running      8.2/64       1.4/4      12.5% · 4
└── Unassigned
    └── VM  422  worker       ○ stopped        —/32         —/8          — · 2
2 guests · 1 running · 1 stopped · 0 templates

Selected server · node-a · Used / total
Storage · tank             RAM                     CPU
20 / 100 GiB · 20%         8 / 32 GiB · 25%        ≈ 1 / 8 logical CPUs · 12.5%
```

Narrow, plain rendition of a guest with unavailable disk usage

```text
|-- Studio
|   \-- VM  421  demo  running
|       Disk  unknown/64 GiB
|       RAM   1.4/4 GiB
|       CPU   12.5% of 4 vCPUs
```

- Give each selected metric one heading and a compact legend for usage and allocation. Right-align readings. Emphasise usage over capacity. Wrap whole labelled readings below the guest at narrow widths. Keep a known half of any pair. Round guest readings to at most one decimal, reserve zero for a measured zero and show `<0.1` for positive values that would round to zero.
- Immediately after existing counts show one section for the selected server, with only the requested measurements. Name each distinct backing pool, keep differing units explicit and calculate percentages before rounding. Show logical CPU equivalents and percentage. Clearly label the selected host in multi-node trees. Stack readings as needed. Explain that filesystems, assigned storage and host allocation measure different things. Never derive free space or a fullness alarm by subtraction.
- Put incomplete guest coverage beneath the footer, such as “Guest disk readings · 5 of 6 running VMs”. Keep inventory warnings, guest coverage and host availability independent. Explain source, scope, limitations, overhead and reason codes with `--explain`. Sanitise `--show-native`, JSON and errors. Never expose paths, raw replies, saved endpoints, credentials or a guest's mount list.
- Leave ordinary `pmx tree --json` byte-compatible with schema 1. Only explicit metrics select schema 2. Keep base fields and add per-guest `metrics` keyed by requested fields alone. Use nullable integer bytes for disk used/capacity and memory used/limit, CPU fraction and vCPU count, with per-value source and reason. Add independent `metricCoverage` and `hostSummary` containing verified node, scope, units, selected samples, pool identities, coverage and sanitised errors. No display strings in raw fields, banners in JSON, or additional fields for list/status. Test saved JSON preferences too.

**Exit evidence.** Extend `tests/proxmox/resource-pool-model.ps1`, `resource-pool-tree.ps1`, `resource-pool-adapter.ps1` and `tests/core/terminal-layout.ps1`. Add synthetic fixtures under `tests/proxmox/fixtures/resource-pools/`. Compare 40, 80 and 120 columns, ASCII and Unicode, light and dark palettes, piped text and machine output. Record latency, peak workers, call counts and cancellation for ten and 1,000 guests.

## 6. Resolve and review a pool move once

### Route and match

Update `components/proxmox/command.ps1`, `resource-pool-catalog.ps1`, `resource-pool-model.ps1`, `resource-pool-read.ps1` and `help.ps1`. Add a deterministic resolver in `components/proxmox/resource-pool-search.ps1` and load it through `Microsoft.PowerShell_profile.ps1`. Treat `pmx pool mv <vm> <pool>` and `pmx pool move <vm> <pool>` as one action. Preserve `--dry-run`, `--explain` and `--show-native`. Carry pipeline state into the picker and confirmation. Before connecting, reject wrong arity, unrelated flags, invalid VM selectors and unsafe paths including blank components, traversal, wildcards, controls and excessive depth. No connecting word.

1. Resolve the guest by numeric VMID or unique case-insensitive name. No approximate VM matching. Preserve QEMU guests and templates only. Search actual pool records from this server's visible snapshot. Keep ordinal path keys separate from comparison strings and presentation-only ancestors.
2. For a qualified path, resolve each parent in its branch by case-insensitive literal match, then a unique separator-folded match only if necessary. Stop on missing or ambiguous parents and case-only collisions. Prefer an exact case-insensitive qualified destination. Never cross branches.
3. For one word compare every leaf, including top-level pools, ignoring case and `-`, `_`, `.` for matching only. Do not privilege a root match. Multiple folded names need a choice. Next rank prefixes, substrings and ordered subsequences with deterministic path ordering. A unique ordinary match can advance to review. Bounded near-spelling suggestions always require selection, even one. Avoid treating punctuation-only input as an empty match.
4. Follow `components/navigation/nav.ps1`, `projects.ps1` and `roots.ps1` for interaction and `components/proxmox/vm-read.ps1` for safe mapping. Reuse pure helpers where compatible. Do not scan files, change directory, read bookmarks or change nav ranking. Prefill fzf with the query, show full paths and ensure typo candidates stay selectable even if the original query would filter them out. Support arrows and Enter. Use the identical ranked candidate set in a numbered fallback. Validate an opaque choice against the exact snapshot, capture exit status immediately and distinguish no results, failure, invalid selection, Escape and Ctrl+C. None can lead to creation or approval.
5. For dry runs and unattended invocations print unresolved choices and ask for a full path without waiting. `pool status` uses the same resolver without creation. Keep JSON and redirected status non-interactive and machine-readable. Explicit `pool create` uses a literal full path, existing name rules and case-insensitive duplicate checks. Return already exists for a unique duplicate. Preserve exact identity in clone and other callers.
6. Complete only full stored paths from an already authorised in-memory snapshot scoped to this connection and session. Invalidate on target or privilege change, mutation, expiry and reload. If unavailable, offer static syntax only. Never query or persist pool names for completion. Never trust a completion as evidence for a move.

### Authorise, revalidate and verify

Extend `components/proxmox/resource-pool-change.ps1`, `shared.ps1` and the existing allowlisted operations in `platform/common/proxmox-resource-pools.ps1`. Preserve native previews, direct evidence, redacted audit and existing cluster and VM identity checks.

| Stage | Required decision |
| --- | --- |
| Evidence | Require complete, warning-free index and guest inventory, verified access and visibility, exact cluster and owner, unlocked identity, known source and direct membership. If already there, report success without writing. For a transfer verify single-request move support before proposing either step. |
| Verified miss | Only a valid new leaf at the root or under a confirmed parent with no competing match may offer creation. Reuse the parent's stored spelling and the typed new leaf. Never manufacture ancestors. If visibility or authority cannot be established, refuse. Keep explicit creation available for deliberate similar names. |
| Review | Show query → full stored destination, VMID, name, owner node, power, source and all proposed steps. Explain inherited access and pool-based backup impact, unchanged disks, network and power. Human review even with saved JSON. Selection only opens the preview. No confirmation during dry run and no unattended writes. |
| Consent | Extend `Confirm-PmxAmberPlan` with an optional sanitised question while retaining its default for other commands. Ask once, default No. Examples are “Move VM 421 to Studio/Build? [y/N]” and “Create Studio/Test and move VM 421 into it? [y/N]”. No bypass flag. |
| Fresh check | Re-read the session, inventory and evidence. Re-run the original query without a picker. Compare match tier, exact sorted candidate set, selected ID, cluster, access, parent, guest identity, owner, lock, source, power, operation and transfer capability. Stop on change. A different first candidate or a newly occupied target cannot inherit consent. |
| Create if approved | Issue one create only. Require an acknowledged result and verify the exact new pool is empty of guests, storage and other members. Recheck the original decision allowing only the expected new path, plus fresh VM, membership, permission and transfer checks. A lost response or unexpected occupant stops the sequence. |
| Submit and observe | Assign directly if unassigned. Otherwise use one verified transfer with `allow-move`. Never detach first. Re-read identity and direct destination membership and verify absence from the previous source. A read-back retry is permissible within existing limits. Never retry a write. |
| Recovery | Distinguish refusal, cancelled, stale, unchanged, partial, observed with lost reply, unverified and verified. On a partial result leave the pool in place. Report verified current membership or uncertainty, give a safe inspection command and require a fresh preview on rerun. Audit both steps without leaking inputs. No deletion, automatic reversal or claim of atomicity. |

**Exit evidence.** Extend `tests/proxmox/resource-pool-existing.ps1`, `resource-pool-changes.ps1`, `resource-pool-evidence.ps1`, `resource-pool-routing.ps1`, `resource-pool-adapter.ps1` and `tests/navigation/outcomes.ps1`. Revise only lookup expectations for case folding. Preserve ordinal storage and test clone isolation. Use synthetic fixtures, mocked picker exits and change counters. Demonstrate zero writes on every abort and at most one create plus one assignment or transfer on approval.

## 7. Verify the integrated experience and document it

- Wire new cases into `tests/core/run.ps1`, `tests/proxmox/run.ps1` and `.github/workflows/release-validate.yml`. Verify the same suites run from `.github/workflows/release-validate-linux.yml`. Run all affected component suites, the remaining platform suites and `pwsh -NoProfile -File tests/gates.ps1`. Report skipped workflow-only steps separately. Run discovery with optional tools missing and simulated present, all collision states and clean/reloaded Windows and Linux profiles. Compare repeated `tests/core/startup-measurements.ps1` measurements with the control. Keep tuning outside this change.
- Use the [checklist](checklist.md) for negative tests and first-time user journeys. Verify captures alongside the reference, correct failures and repeat. Write results, remaining gaps and accepted decisions to `docs/plan/v5.9.6/verification.md`. Refresh the coverage report and master checklist. Retain only synthetic captures.
- Update `README.md`, `COMPONENTS.md`, `docs/features.md`, `docs/proxmox.md`, `docs/proxmox-resource-pools.md`, help, completion and the migration table in `docs/plan/v5.9.6/implementation-plan.md` together. Include explicit examples, legacy differences, limitations and safe recovery. Once numbering is settled, align `CHANGELOG.md` and `components/core/releases.json` with `tests/core/release-catalogue.ps1` and `tests/core/whats-new.ps1`. Test offline `pfw new` and upgrade replay. Follow the repository release workflow for version changes. No hand-edited profile version. No release, tag, push or live test without separate authorisation.

## Rollback

Keep discovery data, rendering, preference routing, resource reads, resource rendering and pool changes independently reviewable. Revert in reverse dependency order. Remove affected syntax, completion, examples and release claims alongside any reverted handler. Disable combined creation first if evidence or transfer verification fails. Restore the existing exact move path and confirmation contract without touching server state. Remove enrichment and its adapter tokens together and replay schema 1 snapshots. Retain old preference handlers and test saved data after reverting routing. Restore the previous finder and overview independently of the registry. Remove unused boot entries last. Preserve unrelated working changes, settings, audit history and earlier plans. Never reverse a user's completed server operation automatically.
