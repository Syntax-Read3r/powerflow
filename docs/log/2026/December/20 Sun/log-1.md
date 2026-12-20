# Log 1 — 20 December 2026 — 00:10 UTC

## Work performed

Reviewed the local checkout and public v5.4.0 specifications. Exercised offline PMX routing and baseline tests, recorded findings and wrote the implementation plan. Integrated the startup check and implemented inventory, creation and single-guest membership changes. Rechecked the production prompt in an 80-column terminal using a simulated host. Enter cancelled, approval changed one mock guest and the next request returned unchanged.

Windows and Ubuntu WSL2 passed the PMX suite and all eight applicable local gates each. Five GitHub-dependent checks were skipped on each. The 79 supplied cases and six additional checks have a separate [evidence map](../../../../plan/v5.4.0/acceptance-results.md). See the [verification report](../../../../plan/v5.4.0/verification.md) for commands, output and limitations.

## Files modified

- `Microsoft.PowerShell_profile.ps1` 191–194. In `components/proxmox/`, `command.ps1` 148, 202–231 and 323, `help.ps1` 96–107, 265–278, 379 and 522–532, `vm-read.ps1` 8–9 and 253–403, `config.ps1` 491 and `shared.ps1` 70 and 397.
- New in `components/proxmox/` are `resource-pool-catalog.ps1` 1–116, `resource-pool-model.ps1` 1–150, `resource-pool-read.ps1` 1–172 and `resource-pool-change.ps1` 1–219.
- `platform/common/proxmox-resource-pools.ps1` 1–75, `platform/linux/adapters/proxmox-management.ps1` 9–13, 205–240, 347, 541–545, 624–717 and 843, `platform/windows/adapters/proxmox-management.ps1` 9–13, 174–209, 316, 589–682 and 808.
- In `tests/proxmox/`, `run.ps1` 11–33, `guest-management.ps1` 5 and 250–266, `guest-packaging.ps1` 14–20 and 31–53, `help-surface.ps1` 5, `route-suggestions.ps1` 31, `autostart-adapter.ps1` 1–63 and `vm-autostart.ps1` 1–120.
- Also in `tests/proxmox/`, `resource-pool-fixture.ps1` 1–101, `resource-pool-routing.ps1` 1–47, `resource-pool-adapter.ps1` 1–62, `resource-pool-model.ps1` 1–78, `resource-pool-existing.ps1` 1–34, `resource-pool-changes.ps1` 1–187, `resource-pool-evidence.ps1` 1–32. Under `fixtures/resource-pools/`, `acceptance.csv` 1–80, `expected-help.csv` 1–8 and `scenarios.json` 1–556.
- `README.md` 108–110, 638–642 and 649, `docs/features.md` 130–133, `docs/proxmox-resource-pools.md` 1–63, `COMPONENTS.md` 49 and 249–252, `IMPORT_ORDER.md` 101–104, `CHANGELOG.md` 5–11 and `.gitignore` 19–23.
- `docs/plan/README.md` 5–9. In `docs/plan/v5.4.0/`, `implementation-notes.md` 1–42, `implementation-plan.md` 1–11, `verification.md` 1–56, `verification-help.txt` 1–648 and `acceptance-results.md` 1–125. Created `docs/log/2026/December/20 Sun/log-1.md`.

## Decisions

Preserved existing plan organisation and storage changes. Reconciled component registry context by hand. Kept legacy QEMU JSON stable. Treat missing membership under limited visibility as unknown and refuse changes. Verify the owning node before reading its service. A lost response triggers inspection only. Retain the current version until the owner decides on release.

No bug reported by user.

No commit — local implementation and verification only.
