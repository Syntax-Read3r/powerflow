# v5.9.6 verification · 26 December 2026

[Checklist](checklist.md) · [Route comparison](command-coverage.md) · [Operator guide](../../proxmox-resource-pools.md)

The owner assigned v5.9.6 and authorised release. The comparison is v5.9.5 at `74dc593`. The later terminal reference belongs to this version. Keep the existing storage folder work separate. The original designs and private inputs stay outside the published tree.

## What to try

| Journey | Expected result |
| --- | --- |
| `pfw help` → `pfw -h pmx` → `pfw -h pmx console` | Start at the module index, choose a Proxmox topic and read the check, connection and safe departure instructions. An active serial socket cannot guarantee a guest login. |
| `pfw help --all` or `pfw find` | Read the full reference or select an entry for detail. Escape closes the picker. Redirection and missing tools fall back to the manual. |
| `pfw help pwsh-profile` and `pfw help pwsh-autologin` on Linux | Learn the editor shortcut and the difference between checking startup and enabling it. Legacy names remain available through this transition release. |
| `pmx tree -j` then `pmx -tmc -j` | Schema 1 stays available. Schema 2 adds requested fields, sources, reasons and host coverage. No guest disk reads for CPU and memory. |
| `pmx -tsmc --explain` | See guest usage and a separate selected-server footer. An unknown reading remains distinct from zero, including in partial results. |
| `pmx pool mv 205 Web/Demo --dry-run` | Review the selected full path and whether creation is proposed. A simulated failed second step retains the new pool and reports the need to inspect it. |

## Evidence

- Exercised all three pages in the revised offline terminal reference, links and return paths at 390, 780 and 1,280 pixels. No script errors or page overflow observed. The terminal uses typed topics and the existing finder. The long manual stays continuous.
- In fresh and reloaded PowerShell profiles, the core suites passed 567 checks on Windows and 568 on Linux. The catalogue produced 320 and 314 applicable records respectively. Quoted and split topics, old names, unknown input, late registration, retained lessons and 40, 80 and 120 cell output are covered. The PMX comparison checks the full inventory. Other families use independent selected cases and owner tests. A complete grammar proof for every native argument is outside this comparison.
- Windows and Linux ran the Proxmox regressions with simulated transports. Coverage includes tree permutations, invalid flags, query counts, nullable readings, separate server samples, both move verbs, stale plans, changed identity, partial completion and audit redaction. For a short transposed name the picker now suggests explicit selection. An accepted abbreviation reports the full destination.
- Exercised the real Linux process runner against a disposable executable with networking disabled. Verified success, malformed data, an unauthorised operation and a slow process. A queue of 1,000 slow requests returned in 12.03 seconds with no surviving fixture processes. The budget applies to optional enrichment after inventory. This does not measure a production cluster.
- Windows and Linux ran flags, navigation, containers, network, Git, GitHub, storage and simulated YubiKey checks. Linux Git required a disposable image with Git installed. The timing harness ran three fresh and warm samples per build on a busy Windows host. No startup performance conclusion is claimed.
- The archive workflow was exercised locally. The verified ZIP contained the new catalogue, tree helpers, both adapters and rollback documentation. Planning inputs and logs were excluded. Upgraded a disposable v5.9.5 profile, booted v5.9.6 and replayed the offline release entry. Existing tag workflows already invoke the core and Proxmox runners.

## Decisions and outstanding verification

PowerShell dispatches a named dash token to its parameter binder. Complete `pmx -` to choose a bundle or press Tab after the space following `pmx -ts`. The implementation leaves global completion behaviour unchanged.

Storage uses the selected node's ZFS list for both transports. Overlapping storage definitions are never added together. Guest filesystem reports depend on agent support. The tool leaves incomplete usage unknown. A successful create and move still consists of two separate server requests. Coordinated changes on the server can race the last check.

No live Proxmox operations, guest changes, key changes, desktop settings or real VM clones were performed. Physical fonts, terminal palette differences, interactive keyboard feel, first-time reader feedback, all guest filesystem variants and real cluster timings remain for acceptance. Use read-only commands and dry runs on an authorised test host first. Keep live writes separate from release validation.
