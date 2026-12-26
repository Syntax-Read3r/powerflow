# v5.9.5 | Clear resource readings and consistent terminal views

**Publication approved 26 December 2026 · [Verification and remaining manual checks](verification.md)**

## Execution order

[Current reproduction and contract decisions](execution-notes.md) precede these changes. First encode raw managed responses, empty and failed reads and output streams in tests. Preserve source data in a dedicated local display request result. Implement the validation and terminal helpers independently and wire them into the bootloader, archive and update checks. Then compare actual node, guest and storage views with the supplied fixtures. Apply the same layout to existing tables, tree branches and streaming console results. Finish with the smaller consumers, cross-platform regression checks, distribution tests and documentation. The implementation request covers this patch only. Publication remains a separate decision.

[Investigation](implementation-notes.md) · [Design previews and fixture values](terminal-previews.md) · [Acceptance checklist](checklist.md) · [Safety](../v5.9.3/implementation-plan.md) · [Consolidation](../v5.9.4/implementation-plan.md)

**Goal.** Make each capacity, status and next action understandable on first reading across PowerFlow's human-readable views without changing automation or which data is fetched.

## Scope and boundaries

Use the inventory **actually accepted** in v5.9.4, including retained old names and any deferred routes. Correct ambiguous or fabricated readings before sharing styling. Start with node and storage views, then migrate related views in small reviewable groups. Retain the visual language of `pmx tree`, domain-specific content, existing statuses, guidance, accessibility, help completeness, consent, safety checks, offline behaviour and interactive handoffs.

No new infrastructure queries, dependencies, configuration changes, output switches, resource-pool redesign, private layouts or enrolment changes. Keep independent pending proposals for detailed VM configuration and output overrides out of scope. Protect existing machine output, even formatted properties in JSON. Preserve the current working tree's storage folder handling. Use synthetic data only.

## 1. Freeze data and output before changing presentation

1. Add proposed `tests/proxmox/fixtures/resource-readings.json` and `tests/proxmox/resource-readings.ps1` to `tests/proxmox/run.ps1`. Represent the [rounded reference](terminal-previews.md) separately from synthetic inputs with explicit units. Include equivalent KiB text and byte JSON readings, a reserved-space gap, actual zero and missing fields. Do not add a live text collector.
2. Capture existing human streams, supported structured results, property names, types, order, arrays, empty values, warnings, errors, return behaviour and query counts. Compare the same inputs after each batch. Extend `tests/proxmox/output-contracts.ps1` for managed node and storage JSON, full builds, byte values and existing disk properties including `SizeDisplay`. Preserve current defaults and explicit overrides.
3. Trace each [route and source](implementation-notes.md) from `components/proxmox/command.ps1` through `host.ps1` and `vm-read.ps1` in that directory. Compare both platform management adapters or their approved common implementation. Check local `platform/linux/adapters/proxmox.ps1` and the corresponding Windows contract. Mark each field's meaning, unit, presence and error state before coercion.
4. Extend `tests/proxmox/status-sources.ps1` for independent inventory and runtime checks. Keep existing source assertions backed by synthetic end-to-end views. Add failure fixtures for offline, permission denied, blank response, partial results, missing flags and contradictory values. Fail a test on an unexpected query, prompt, install or native session.

## 2. Separate measured facts from formatted values

Create a private projection in proposed `components/proxmox/resource-readings.ps1` before `components/proxmox/host.ps1`. Let adapters preserve presence, origin, unit and collection outcome from the same read, using an internal opt-in projection where the current record loses data. Keep existing public records and typed Windows stubs compatible. Pass raw supported JSON through the existing early return. Do not alter VM placement, revalidation, capacity checks, identifiers or permissions.

| Domain | Projection and decision |
| --- | --- |
| Node | Independent Memory and Root disk rows. Use the corresponding `used` and `total` byte fields. Accept `avail` or an equivalent only when the source establishes availability. Show explicitly reported free separately if useful. Full kernel and version must remain readable. CPU fraction × 100, logical CPU count, load and uptime since boot are different fields. Missing CPU or time stays unknown. |
| VM storage | Keep the storage ID, type and state. Preserve the enabled-image query scope. Use measured used, available and total independently. Explicit disabled takes priority over activity. Respect explicit inactivity, reject conflicting signals as unknown with a short reason, and do not infer enabled or active from omitted flags. Show explicit zero capacity as zero. |
| Physical ZFS | Name, health, allocated, measured free, physical size, capacity and fragmentation retain their own meanings. Suppress an unverified free fallback. Only show “Unused (calculated)” where valid and explicitly needed. Never add storage capacities together. Show a shared-capacity hint only with a verified mapping already in hand. |
| Guests and disks | Distinguish current usage, limits, provisioned or configured size and VM allocation. Preserve disk roles and precise byte counters. Never present a guest limit or configured disk as available capacity. Separate runtime evidence from agent configuration. |
| Missing or conflicting data | Keep present zero, absent, inaccessible, malformed and inconsistent distinct. Render unknown with a short reason, or a single legend for repeated omissions. Preserve valid neighbouring fields. Flag impossible readings and suppress misleading ratios or health claims. Distinguish an empty result from a failed collection. |

## 3. Build the smallest common presentation layer

- Start with `components/proxmox/shared.ps1`, `components/proxmox/resource-pool-tree.ps1`, `platform/common/powerflow-update.ps1` and `components/core/whats-new.ps1`. Consolidate display policy in proposed `components/shared/terminal.ps1`. Load once in `Microsoft.PowerShell_profile.ps1` after shared outcome helpers and before notice and domain consumers. Preserve registry-first ordering, standalone installation and adapter loading. Keep host capability probes behind adapters. An installer without a loaded profile must not depend on a Proxmox component or a new optional tool.
- Use one per-render context for width, host capabilities, plain text, colour and glyph fallback. Keep updater checks and consent independent of rendering. Remove duplicate presentation logic only after tracing standalone callers. Update `IMPORT_ORDER.md`, `COMPONENTS.md` and direct test imports together. Verify staged update integrity against the new imports.
- Strip hostile terminal sequences, line injections, hidden direction controls and unsafe control characters from the visible copy before layout. Cover CSI, OSC with BEL or string terminator and incomplete escapes. Preserve raw lookup and JSON values. Measure visible cells by text element, including wide glyphs and combining marks. Reserve explicit gaps after long labels. Wrap at boundaries and retain complete IDs, status words, units and branch guides.
- Use one target/task header, one blank line between sections, sentence case, muted labels and restrained accent. Pair every meaningful colour or icon with text. Green, amber and red require explicit states. Respect `NO_COLOR`, dumb terminals, redirection, absent fonts, non-UTF encodings and plain rendering. No banner or colour in supported machine output. Keep the existing stream for each human message.
- Select fields for one object, right-aligned numbers and left-aligned names for comparisons, trees for relationships. Fit measured content to usable width. Drop decoration before data, then stack fields beneath items. Avoid full-width rulers, repeated headings and decorative bars. Keep an actionable hint when useful. Never drop a distinguishing part of a target.
- Format raw bytes once in B, KiB, MiB, GiB, TiB or PiB. Convert text KiB once with overflow checks. Normally use one capacity decimal, two when comparing close totals. Calculate percentages from raw like-unit inputs. Use one decimal normally, two below 1%, `<0.01%` for smaller positive usage and 0% for a measured zero with valid total. Omit an invalid ratio for zero, negative, unknown or contradictory totals. Keep numeric sorting and parsing independent of display culture.
- Add `tests/core/terminal-layout.ps1` to `tests/core/run.ps1`. Use deterministic capability and width fixtures without Proxmox installed. Keep policy free of queries, prompts, native execution and state changes.

## 4. Ship the first views with the rules

Use `components/proxmox/host.ps1` for `pmx status`, `pmx node`, `pmx node status` and bare `pmx`. Show used, available, total and percentage with a link to `pmx storage list`. Retain available host-specific context, including local load, guests, storage, quorum and ZFS. A compact version is safe only with an unambiguous parse and a wrapped full build available in that view.

Apply the same policy to `pmx storage list`, existing local storage views and guest details. Retain the distinction between `pmx pool` and `pmx pools`. Reuse a single result per existing operation. Verify both local adapter projections and managed results using identical synthetic inputs. Review the [previews](terminal-previews.md) with actual before/after captures and the first-time reader questions before widening the rollout.

## 5. Preserve Proxmox hierarchy, inventory and interaction

- In `components/proxmox/vm-read.ps1`, `disk-model.ps1` and `network-view.ps1` migrate the list, virtual disk and three network tables. Keep aliases, template treatment, full names, identifiers, source attribution and unknown states. Keep `components/proxmox/zfs.ps1` exact size and planning behaviour separate from view formatting.
- In `components/proxmox/resource-pool-read.ps1` and `resource-pool-tree.ps1` reuse cell measurement and wrapping while preserving branches, empty pools, templates, partial results, totals and the absence of VMID ranges. Extend `tests/proxmox/resource-pool-tree.ps1` and `resource-pool-routing.ps1`.
- `components/proxmox/console-inventory.ps1` currently starts a batched Ports query inside `Show-PmxConsoleCheck`. Keep one streaming producer under the existing check path in `components/proxmox/console.ps1` and pass each validated result to a pure row renderer. No second inventory, forced buffering or new per-guest calls. Preserve VM identity validation, Configured / Pending / Missing / Unknown, pending additions, changes and removals, socket counts, template and locked handling, and “Guest logins were not tested.” Never offer a pending-only socket as usable.
- Extend `tests/proxmox/console-inventory.ps1`, `console-routing.ps1`, `native-display-contract.ps1`, `network-contracts.ps1` and `help-surface.ps1`. Assert cancellation, streaming order, no mutation, query budget, console/SSH separation and complete `components/proxmox/help.ps1` coverage. Do not touch a real VM.

## 6. Adopt by domain and verify delivery

| Existing owners | Apply and preserve |
| --- | --- |
| `components/system/storage.ps1`, `apps.ps1` and `health.ps1` | Use consistent binary labels for capacity, clear used/free semantics, aligned health rows and compact fallback. Preserve size-band parsing, drive/folder navigation, partial results, scan progress and action menus. No repeat sizing. |
| `components/network/servers.ps1` | Render permitted alias and status only after privacy filtering. Do not expose addresses, hostnames, ports or credentials. Keep authenticated info and native SSH separate. |
| `components/containers/containers.ps1` | Migrate lists and fields. Share the identical muted native preview with storage. Keep upstream redaction, engine selection, interactive streams, limits and exit codes. Display never runs a command. |
| `components/help/menu.ps1`, `components/core/whats-new.ps1` | Preserve search, examples, complete command vocabulary, command visibility before first use, offline replay, redirects and notice consumption. Update visual wrapping without altering the stored catalogue. |
| `components/yubikey/catalog.ps1` | Compare current width and line behaviour in existing offline help tests. Leave the specialist renderer in place where migration would broaden device or enrolment scope. |

Use the [acceptance checklist](checklist.md). Capture each family independently with fixtures. Record shared rules in proposed `docs/terminal-views.md` and require a fixture for each new view. Update `docs/proxmox.md`, `README.md`, `COMPONENTS.md`, `IMPORT_ORDER.md`, `CHANGELOG.md` and the agreed version and catalogue under `docs/release-checklist.md` only during approved implementation.

## Rollback

Keep old renderers callable during each migration review. Revert only a failing view or helper integration and restore prior imports together. Retain clear labels, unknown handling, exact counters, sanitisation, privacy and regression cases. If measurement semantics cannot be established, show the unavailable field and reason. Never restore invented capacity or add queries as a fallback. Recheck all supported structured outputs and first-load behaviour after rollback. No publication follows automatically.
