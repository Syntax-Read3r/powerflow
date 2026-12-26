# v5.9.6 investigation · 26 December 2026

## What I checked before planning

The supplied handoff and interactive HTML describe three journeys sharing the same help and completion surface. The handoff reviewed v5.9.2. I compared them with `main` at v5.9.5 (`74dc593`) and the local working changes. Section 5a of [the repository instructions](../../instructions.md#5a-automatic-planning-for-comprehensive-tasks) and the handoff stop this pass at planning. No commands were added, version reserved or release prepared.

I ran the profile from a disposable copy of the tag and again with the local component changes, using PowerShell 7.6.10 on Windows and PowerShell 7.4.2 in a network-disabled Linux container. Both used fresh homes, CI mode, no profile imports from the user, plain output, restricted tool search and failing substitutes for network, prompts and external tools. Proxmox dispatch probes stopped at a replacement session function. Reaching that boundary proves route acceptance only. I did not access an account, server, key, guest or saved profile.

Only the `storage` entry changed between those runs. The working tree already has folder drill-down in `components/system/storage.ps1` and related tests. Preserve that work and the planning reorganisation separately. The registry names and aliases, PMX inventory, topic results and route probes agreed. Fallback completion listed different files in different working directories. See the [coverage report](command-coverage.md).

## The reference as an application

I exercised the local HTML offline in Chromium. Kept the supplied material and screen captures outside runtime, test fixtures and public examples.

| Journey | Observations and implications |
| --- | --- |
| Resource builder | Visited eight metric subsets in each of Combined, Separate and Long. With no metrics, Combined and Separate yield the same command. Switched Explain on and off, followed the manual link, reset to tree only and opened both storage views. The plain tree has no totals. Host storage and VM image stores are different views. |
| Reading the result | Ten guests, six running, three stopped and one template. Two empty branches and Unassigned remain visible. Five of six running VMs report disk usage. Losing a disk reading leaves CPU, RAM and host totals intact. The illustrative host has 55.4 GiB of 7.06 TiB allocated (0.8%), 34.5 of 124.4 GiB RAM (27.7%) and 12.5% across 16 logical CPUs (about two busy equivalents). These are display checks, never defaults. |
| Move | Tried all seven presets, short and qualified names, mixed case, multiple and single suggestions, a missing leaf, malformed inputs, missing parent, invalid VM, existing membership and transfer. Tested dry runs, arrows and Enter, Escape, Cancel, declining, confirming the simulation, reset and reload. No saved membership or real authorisation exists in the reference. |
| Manual | Compared quick and all entries on both platforms. Expanded and closed detail rows, followed shortcuts and links, tried the eleven expansion controls per platform, aliases, topic searches, no matches, keyboard search, Escape, clear and back to top. Querying `pmx console` also finds related results. Put the exact match first. The browser's quick view hides actions, so follow the written requirement for a continuous terminal manual. |
| Layout | Checked 390×844, 780×820, 1280×850 and the wider desktop view, switching light and dark preferences. No page-wide horizontal overflow or script errors observed. The reference has a fixed dark design. Real terminal palettes, font widths, focus behaviour in fzf and redirected streams need independent checks. |

The simulation can replace a query with a selected path. Retain both in the real move so a new rival match invalidates the confirmation. A dry-run heading can obscure an already-assigned result. Lead with the no-change outcome. Use the reference's order and emphasis, never its sample identifiers, browser controls or executable data. No real save/reopen path is available here.

## Why discovery fails

1. `components/core/powerflow.ps1` splits education flags before dispatch and bounds help to a single topic value. Split words fail before lookup, including for existing entries such as `nav roots`. Keep relaxed joining local to help. Guard updates, argument-bearing settings, flags passed to keys and literal paths separately.
2. `components/help/registry.ps1` registers names, sections and manual parents. `components/help/menu.ps1` supports aliases, lessons, sections and text search. The finder expands YubiKey but treats PMX as one row. Quoting the topic changes parsing alone. The release workflow checks literal function registrations, which leaves nested dispatch branches outside that test. Root counts and successful substring matches cannot prove nested coverage.
3. Some displayed aliases change behaviour. `prev-t` reverses direction, repeated dots select different parent depths and `guest` routes to a shortcut handler. `git-bd-force` must retain its warning. Grouping these for display must preserve the distinction in search and completion.
4. `tests/core/fixtures/public-routes.json` and `tests/core/command-compatibility.ps1` protect existing names. Supplement them with independent subcommand cases and mutation tests. Deriving the expected list solely from the catalogue would miss the same omissions twice.
5. The reference is older than Linux tab support and the change to `git-cm`. It proposes a short uninstall command despite the explicit deferral. Keep the existing uninstall path only. The new bare autostart form must inspect state, while the old bare form enables the hook.

## Resource boundaries

- `components/proxmox/command.ps1` and `resource-pool-catalog.ps1` already handle table and JSON flags. `pmx tree -t` and `pmx pool list -t` reached the session boundary. `pmx tree -t -j` and inline help did not. Leading selectors and tree metric flags are absent. Global bundle expansion would collide with table output and unrelated commands.
- `config.ps1` obtains the node list. `resource-pool-read.ps1` reads pools and guest resources. `resource-pool-model.ps1` projects membership and loses measurement fields. Keep a separate, opt-in measurement projection from those same rows. Do not infer templates, parents or membership from names or from synthetic branches.
- `resource-readings.ps1` has fraction handling bounded at one. A guest can report overhead above 100%. Host validation and guest presentation need separate policies. Preserve missing and invalid values before numeric casts, particularly in `host.ps1` and local ZFS handling.
- `disk-model.ps1` provides disk classification. A size fallback of zero cannot prove capacity. The [QEMU agent specification](https://www.qemu.org/docs/master/interop/qemu-ga-ref.html#object-QGA.GuestFilesystemInfo) makes used bytes optional and permits an empty disk list. A shared device address alone cannot distinguish partitions from repeated mounts. Require evidence for both local origin and uniqueness. Treat ambiguity as unknown. Confirm the actual target API envelopes and units with sanitised fixtures before enabling adapters.
- The management token builder and client adapters constrain commands. A connection timeout alone does not bound a stalled remote read. Reuse bounded process handling where suitable and test cancellation of the full operation. Do not extend guest shell execution for metric queries.
- Use `components/shared/terminal.ps1` for visible-cell width, sanitisation, wrapping and plain output. Keep the plain tree rendering path untouched. Reuse the v5.9.5 separation between raw data and display.

## Moving safely

`pmx pool move 101 Project --dry-run` reached the session boundary. The equivalent `mv` form failed locally. Existing planning, membership evidence, cluster and guest identity, transfer capability, confirmation, verification and audit belong in `resource-pool-change.ps1`. Extend those guards. A list can omit pools the caller cannot see. A missing row, a generated ancestor, an empty picker and proven absence are four different cases.

`components/navigation/nav.ps1`, `projects.ps1` and `roots.ps1` demonstrate prefilled search, near-name hints and numbered selection. `components/proxmox/vm-read.ps1` supplies picker validation. Match in memory over visible pools only. Keep ranking independent of the picker so optional tooling cannot change a mutation target. Preserve ordinal stored IDs. Use case folding only at lookup boundaries. Keep exact consumers such as clone separate.

A combined create and move has two commits on the server. Revalidate between them and report partial outcomes. A read immediately before a write reduces the race window but cannot guarantee an atomic comparison of previous membership. Never emulate a transfer by detaching or use automatic deletion for recovery.

## Review boundaries

Keep the requested planning label. The repository normally assigns a minor version to new public features. Confirm the release number or a documented exception before changing version metadata. Keep earlier releases and the shelved enrolment allocation intact. Startup optimisation, live acceptance, release and publication are separate work.
