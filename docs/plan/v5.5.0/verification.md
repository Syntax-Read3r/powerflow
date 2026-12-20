# v5.5.0 verification · 20 December 2026

**v5.5.0 ships inspection, planning and verification. Live additions are disabled.** No live Proxmox node, ZFS pool or physical disk was used. This report covers inspection, selection, native preview comparison, plan storage and verification. All changes to a pool occurred inside an in-memory test fixture.

[Operator guide](../../proxmox.md#local-zfs-mirrors) · [Terminal examples](verification-output.txt) · [Implementation plan](implementation-plan.md)

## Results

| Check | Evidence |
| --- | --- |
| Windows, PowerShell 7.6.10 | `pwsh -NoProfile -NonInteractive -File tests/proxmox/run.ps1` passed. The same suite also passed before adding the feature. |
| Linux, PowerShell 7.4.2 | Same PMX suite passed in a network-isolated Ubuntu container using a private copy of the test tree. No block devices were passed through. |
| Installed profile | Both systems installed into temporary profiles, checked the manifest, reloaded, found one PMX registration and resolved all five ZFS help topics. Existing guest, resource pool, storage, VM disk growth, clone and capacity safety regressions passed. |
| Local repository gates | `pwsh -NoProfile -NonInteractive -File tests/gates.ps1` passed 8 checks. Five release checks need GitHub context and were skipped locally. |
| Release preparation | Repeated the PMX suite on the isolated release tree. All 235 PowerShell scripts parsed on Windows and Linux. Temporary installations exposed all five help topics, refused unsupported hosts and retained the original shell after uninstall. See the [release](https://github.com/Syntax-Read3r/powerflow/releases/tag/v5.5.0) for published assets. |
| Interactive terminal | In an 80-column Windows terminal with the fixture, tried empty input, a duplicate choice, undo, five pairs, review, save, verify and disabled apply. Corrected the extra mirror prompt, pair grouping and lost indentation, then repeated the journey. No HTML or graphical themes were supplied. |
| Linux filesystem | A real temporary root-owned store used mode 0700 and files used 0600. Reload preserved a 20-digit pool GUID and all pairs. A changed file, path input and a second attempt marker were refused. |
| Additional isolated Linux lock check | Used the actual file locks for one synthetic pool and ten synthetic disks. A competing pool lock and another pool targeting the same disks were blocked. Reacquisition succeeded after release. Changing a plan file to 0644 prevented reads. |

## Offline acceptance

| Scenario | Observed result | Test |
| --- | --- | --- |
| Three original mirrors, then A+F, B+G, C+H, D+I and E+J | Eight mirrors, sixteen distinct parents, original partition 3 and added partition 1, 7.06 TiB total, 26.7 GiB allocated and 7.03 TiB pool free. These are formatting fixtures. | [Model](../../../tests/proxmox/zfs-model.ps1) |
| Reordered rows or ordinary allocation drift | Exact partners still verified. Swapping two partners, changing an original partition, omitting a parent or adding only some pairs stopped verification. | [Model](../../../tests/proxmox/zfs-model.ps1) |
| Eligibility and native parsing | Checked matching kernel parents, mounts, SMART status, aliases, Proxmox disagreement, incompatible sectors, ambiguous alignment, active scrub or trim, auxiliary devices, malformed status and unsafe preview arguments. Retained the capacity test prerequisite. | [Adapter](../../../tests/proxmox/zfs-adapter.ps1) |
| Help, invalid operands, cancellation, redirected input, expired plan or changed confirmation | Zero simulated additions. Read-only verification still worked after expiry. | [Safety](../../../tests/proxmox/zfs-safety.ps1) |
| Unchanged approved fixture | Two matching simulated previews. Exactly one simulated add with five mirror groups. Only the preview flag was removed. Verified all pairs. A replay returned `AlreadyApplied` before testing unused media. | [Safety](../../../tests/proxmox/zfs-safety.ps1) |
| Hardware reuse, host or pool drift, competing attempt or journal failure | Stopped before dispatch. A lost reply, partial result or process failure caused verification without a second attempt. | [Safety](../../../tests/proxmox/zfs-safety.ps1) |

## Remaining lab work

- [ ] On a separately authorised, disposable Proxmox node with dedicated test disks, check actual OpenZFS, zdb, Proxmox, udev, SMART, guest references and sector data. Confirm the live native preview and blocked layouts. Test unprivileged access. Never reproduce the expansion on the original server.
- [ ] Validate a lab-only write implementation, one attempt, actual parent mapping, verification, interrupted execution and replay. Preserve records and check existing partitions and boot configuration. Do not enable live additions until those checks pass.

Both production adapters reject writes. The Linux probe only accepts the preview form of add. There is no override. PowerFlow locks coordinate PowerFlow operations only. See the [implementation plan](implementation-plan.md) for software rollback.
