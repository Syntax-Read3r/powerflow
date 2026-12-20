# PowerFlow v5.4.0 verification

**20 December 2026 · Release checks for v5.4.0 based on v5.3.0 at `f4a52df`**

The PMX router, views, parsing, planning, confirmation and readback ran in PowerShell. All Proxmox data, SSH responses, guest replies and server writes were simulated. Both platforms loaded an isolated copy through the installer. No live host, guest or installed user profile was used.

## Results and examples

| Command | Result using synthetic inventory | Output |
| --- | --- | --- |
| `pmx tree` | Passed. Kept empty groups, templates and owner nodes. Distinguished unassigned from uncertain membership. | [Existing installation](verification-help.txt#L539) · [Limited visibility](verification-help.txt#L527) |
| `pmx pool list` | Passed. Full paths, separate direct and subtree counts, stable hierarchy order. | [List](verification-help.txt#L437) |
| `pmx pool status Web` | Passed. One direct and three in the branch. Business has zero direct and two in the branch. | [Web](verification-help.txt#L450) · [Business](verification-help.txt#L561) · [Child JSON](verification-help.txt#L463) |
| `pmx pool create Web/Reports --dry-run` | Passed. Existing parent shown and no write. Approved simulation created one pool and verified it. | [Creation preview](verification-help.txt#L588) |
| `pmx pool move 205 Web/Demo --dry-run` | Passed. Separate first assignment and transfer previews. Rejected membership drift, no automatic retry. | [Assignment](verification-help.txt#L599) · [Transfer](verification-help.txt#L614) · [Refusal](verification-help.txt#L630) |
| `pmx vm autostart 102 --explain` | Passed. Current power, next boot, order, delay, timeout, HA and owner service. | [Startup report](verification-help.txt#L634) |

[Actual offline overview and seven topics](verification-help.txt#L4) · [VM overview](verification-help.txt#L200) · [All 79 cases and E1–E6](acceptance-results.md) · [Files and decisions](implementation-notes.md) · [Operator guide](../../proxmox-resource-pools.md)

## Checks performed

| Environment | Check | Outcome |
| --- | --- | --- |
| Windows 11 build 26300, PowerShell 7.6.10 | PMX before feature work, after startup integration and with the complete feature | Passed, exit 0 each time |
| Ubuntu 26.04.1 LTS under WSL2, PowerShell 7.6.10 | Complete PMX suite with isolated home and portable runtime | Passed, exit 0 |
| Both PowerShell 7 environments | PowerShell parser over the profile, both management adapters, shared pool module, all PMX components and PMX test scripts | 71 files each, zero errors |
| Windows and Ubuntu WSL2 | Local repository gates | Each had 8 passes, 0 failures and 5 GitHub-only skips |
| Windows | Synthetic data verifier and file comparison | 79 Pending cases, seven topics and eight guests. All three inputs match their original SHA-256 digests. The case map has 85 distinct IDs. |
| Windows | Terminal journey with the production confirmation helper and mock native process | Enter cancelled with zero submissions. Typing y submitted one transfer. Reopening destination status showed 204. Repeating the same move returned already a member with the count still one. |
| Checkout | Whitespace | `git diff --check` exited 0. Git reported line-ending conversion notices on three test files. |

Both suites executed the Windows SSH, Linux SSH and Linux local adapter tests. The isolated installer uses the shared no-dependency copy path with `-Platform linux` on each OS, checks both platform trees and the manifest, and loads the host-specific profile repeatedly. A Windows non-interactive run printed a Starship terminal warning. Profile assertions and exit status passed.

The eight local gates cover platform separation, core utility collisions, canonical flags, Linux key bindings, automatic variables, help registration, adapter parity and cancellation. The five skipped steps need GitHub context for tag parsing, required files, settings version, tagged changelog and workflow bootloader syntax. Local parsing covered the bootloader separately.

An additional Windows PowerShell 5.1 diagnostic parsed all 71 sources when read explicitly as UTF-8. Its default file reader misdecoded 11 files containing Unicode. This repository requires PowerShell 7. Version 5.1 was never used to run the application.

## Reproduce offline

Run the fixture verifier from the supplied public kit root with `pwsh -NoProfile -File tools/verify-kit.ps1`. It checks the supplied data only. From the checkout, run the following commands to exercise the application.

```powershell
pwsh -NoProfile -NonInteractive -File tests/proxmox/run.ps1
pwsh -NoProfile -File tests/gates.ps1 -List
pwsh -NoProfile -NonInteractive -File tests/gates.ps1
pwsh -NoProfile -NonInteractive -File tests/proxmox/resource-pool-evidence.ps1 -EvidencePath docs/plan/v5.4.0/verification-help.txt
git diff --check
```

The unmodified startup patch initially failed its context check in `COMPONENTS.md`. The remaining files matched. Those hunks were applied once and the registry was merged by hand. The baseline lacked the new routes and the generic JSON parser collapsed empty and single-item arrays. The added tests exercise the new collection parser without altering the existing QEMU list.

## Boundaries

The references describe a terminal application. There were no HTML screens, browser themes, hover states or desktop sidebar. Checked plain output, an 80-column terminal, wrapping of long rows, keyboard confirmation, redirected input, mocked picker selection and cancellation, missing data and external inventory changes. Terminal palettes and a real interactive fzf session were not independently tested.

Live Proxmox versions, account permissions, service state, network behaviour and reboot outcomes remain unverified. No guest was cloned, started or moved. A future authorised read-only comparison could check the UI, native pool list, VM configuration and owner service. A live membership exercise would need a separately agreed disposable target.

## Release candidate

After publication approval, the PMX suite passed again in an isolated checkout containing only the selected changes. Windows with PowerShell 7.6.10 and Ubuntu 22.04.4 in Docker with PowerShell 7.4.2 each parsed all 226 PowerShell scripts. Both loaded the installer from an in-memory script block with a temporary profile and resolved the seven help topics. Linux retained its native commands and pre-existing shell after uninstall. A simulated transfer followed by a separate reverse transfer restored the original JSON inventory exactly.

See the [release page](https://github.com/Syntax-Read3r/powerflow/releases/tag/v5.4.0) for publication and assets.
