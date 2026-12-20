# Log 3 — 20 December 2026 — 12:05 UTC

## Work performed

Read the v5.5.0 proposal, reproduced missing ZFS routing and help, recorded findings and planned the implementation. Added local ZFS inspection, explicit mirror selection, native preview comparison, protected plans and read-only verification. Exercised the single-attempt workflow with synthetic media. Both production adapters refuse live additions.

Windows and Linux PMX suites passed. Tested the picker interactively, plus real file permissions, reload, tampering and lock contention in an isolated container. Eight local gates passed and five GitHub-only release checks were skipped. See the [verification report](../../../../plan/v5.5.0/verification.md).

## Files modified

- `Microsoft.PowerShell_profile.ps1` 195–196, `components/proxmox/command.ps1` 216–237 and 329, `components/proxmox/help.ps1` 380–421 and 562 — import order, dispatch, registration and offline topics.
- `components/proxmox/zfs-model.ps1` 1–167 and `components/proxmox/zfs.ps1` 1–276 — topology, disk identity, selection, review, verification and single-attempt safeguards.
- `platform/linux/adapters/proxmox.ps1` 437, 712 and 751–912 — hardware health, signatures, namespace evidence and shared disk checks. The capacity workflow still requires f3probe and its original identity checks.
- `platform/linux/adapters/proxmox-zfs.ps1` 1–338, `platform/linux/adapters/proxmox-zfs-store.ps1` 1–93 and `platform/windows/adapters/proxmox-zfs.ps1` 1–17 — local inspection, private records, locks and platform boundaries.
- `tests/proxmox/` — `run.ps1` 29–33, `guest-packaging.ps1` 17–18 and 47–55, `zfs-fixture.ps1` 1–99, `zfs-model.ps1` 1–94, `zfs-safety.ps1` 1–99 and `zfs-adapter.ps1` 1–207.
- `README.md` 111–113 and 680–684, `COMPONENTS.md` 50 and 250, `IMPORT_ORDER.md` 104–107, `docs/features.md` 130–134, `docs/proxmox.md` 1–63 and `CHANGELOG.md` 5–13 — command index, architecture, guide and unreleased notes.
- `docs/plan/README.md` 5–10 and `docs/plan/v5.5.0/` — `implementation-notes.md` 1–12, `implementation-plan.md` 1–15, `verification.md` 1–34 and `verification-output.txt` 1–266.

## Decisions

Keep v5.4.0 and the other work in progress intact. Require a disposable lab before enabling native additions. No real pool or disk operations ran. The review checks actual partners and partition identities before testing unused media so a completed plan can be recognised safely.

No bug reported by user.

No commit — local implementation and verification only.
