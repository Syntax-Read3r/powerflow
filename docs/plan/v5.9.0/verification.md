# v5.9.0 verification · 20 December 2026

[Investigation](implementation-notes.md) · [Implementation plan](implementation-plan.md) · [Register guide](../../proxmox.md#private-vmid-register) · [Pool guide](../../proxmox-resource-pools.md#reading-the-tree)

PowerFlow v5.8.0 returned an unknown-command message for `pmx id` and displayed 95 help actions. The updated profile exposes 109 actions. An independent list in `tests/proxmox/fixtures/id-forms.csv` supplies the 14 new syntax rows, descriptions and examples. The register starts empty. All examples and server responses here are synthetic.

## Captures and results

| Evidence | Windows · PowerShell 7.6.10 | Linux · PowerShell 7.4.2 |
| --- | --- | --- |
| Proxmox suite | [118 named checks passed](verification/windows/results.txt) | [119 named checks passed](verification/linux/results.txt) |
| Full `pmx help` | [Complete page](verification/windows/verification-help.txt) | [Complete page](verification/linux/verification-help.txt) |
| Commands and options | [Coverage](verification/windows/verification-coverage.txt) | [Coverage](verification/linux/verification-coverage.txt) |
| Empty, cancel, first save, reopen and live mismatch | [Register](verification/windows/register.txt) | [Register](verification/linux/register.txt) |
| Human trees | [Wide](verification/windows/tree-wide.txt) · [36 cells](verification/windows/tree-narrow.txt) · [Partial](verification/windows/tree-partial.txt) | [Wide](verification/linux/tree-wide.txt) · [36 cells](verification/linux/tree-narrow.txt) · [Partial](verification/linux/tree-partial.txt) |
| Unchanged schema v1 | [Base](verification/windows/tree-base.json) · [Hidden](verification/windows/tree-hidden-membership.json) · [Missing parent](verification/windows/tree-missing-parent.json) | [Base](verification/linux/tree-base.json) · [Hidden](verification/linux/tree-hidden-membership.json) · [Missing parent](verification/linux/tree-missing-parent.json) |

Both runs used `pwsh -NoProfile -NonInteractive -File tests/proxmox/run.ps1`. Linux ran in a PowerShell container with networking disabled. The packaging test installed the modules into a temporary profile, checked the manifest and reloaded the profile. The result files retain the named checks and final status. Captures omit trailing spaces. Help wraps differently at each host's default width. Both pages and the 36-column rendering have the same non-whitespace characters.

Ubuntu 22.04.4 ran one additional private storage and tamper check. The Windows flag suite passed 130 assertions. All 31 affected PowerShell scripts parsed. All eight locally applicable release gates passed. Five checks require release context and were skipped. These cover tag parsing, required files, version and changelog checks, and the workflow bootloader step. The installed-profile exercise loaded the actual bootloader separately.

## What was exercised

| Handoff | Result |
| --- | --- |
| R01–R04 | Empty reads created no files or sessions. Added a range and two guests, then reloaded from disk. Checked endpoints, parent and short-name lookup, ambiguous names, adjacent blocks in non-numeric insertion order, invalid inputs and a 999,999,900-ID interval without expanding it. |
| R05 | Held IDs counted once. Preserved a past-due hold, source, planned destination and temporary owner through edits and deletion of a block. Cancelled and confirmed restore. Refused self-links and a cycle. |
| R06–R08 | Verified differences in name, kind, node and pool, stopped guests, templates, containers, missing and live-only rows and a legacy pool member. Wrong endpoints, mismatched cluster IDs, incomplete access, expired data and lack of quorum produced no suggestion. A verified collision on 210 advanced to 211. Unknown responses stopped the search. No local plan changed. |
| R09–R10 | Checked private ACLs and Unix modes, exclusive lock, obsolete editor revision, failed write, corrupt primary, duplicate JSON fields, unsupported schema, traversal, cross-register restore refusal and literal text. Both register suites asserted zero native writes. Existing clone, VM allocation and first-boot fixtures passed. |
| R11–R14 | Compared 109 rendered actions to independent expectations, parsed each register example, checked supported and rejected options, every inline help spelling, incomplete forms, topic refusals, simulated removal and narrow output. |
| T01–T03 | Compared connectors, sibling order, aligned IDs and states, six and nine guests, repeated child labels, mixed owners, empty and unavailable branches, partial totals, Unicode continuation guides, plain text, simulated icons and ASCII. Unicode was injected at the renderer boundary because the existing inventory filter omits non-DNS names. |
| T04–T05 | Compared both JSON aliases against six pre-change fixtures, with and without native and explanation fields, normalising line endings. Checked 1,000 guests, three reads including node discovery, list and status counts, and identical tree output before and after creating a register. |

To recapture the examples, supply an existing output directory with `-EvidencePath` to `help-surface.ps1`, `resource-pool-tree.ps1`, `id-register.ps1` and `id-live.ps1` under `tests/proxmox`. The two register scripts append to `register.txt`.

## Limits

A Windows terminal exercise used real PowerShell prompts and a disposable register. The platform tests simulate Proxmox inventory, SSH, allocation and mutations. No real cluster, guest, clone, site layout, user register or backup was accessed. Physical font rendering, light and dark terminal palettes, older PowerShell runtimes and real-host support for `cluster-id` remain unverified. The register stays available offline when that identifier is missing. These results cover the local implementation. The [release](https://github.com/Syntax-Read3r/powerflow/releases/tag/v5.9.0) has a separate publication workflow.
