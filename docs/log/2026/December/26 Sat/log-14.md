# Log 14 — 26 December 2026 — 21:43:54 UTC

## Work performed

Implemented v5.9.6 in an isolated checkout of v5.9.5. Exercised the corrected terminal reference and followed its module, Proxmox and console navigation. Added offline action discovery, preference routes, optional resource readings and guarded destination selection and creation. Updated the manual, release catalogue, installer pins, version and operator documentation.

## Files created or updated

- `CHANGELOG.md`
- `COMPONENTS.md`
- `IMPORT_ORDER.md`
- `Microsoft.PowerShell_profile.ps1`
- `README.md`
- `components/containers/containers.ps1`
- `components/core/powerflow.ps1`
- `components/core/releases.json`
- `components/core/whats-new.ps1`
- `components/git/release.ps1`
- `components/github/command.ps1`
- `components/help/menu.ps1`
- `components/help/registry.ps1`
- `components/navigation/nav.ps1`
- `components/network/servers.ps1`
- `components/proxmox/command.ps1`
- `components/proxmox/config.ps1`
- `components/proxmox/help.ps1`
- `components/proxmox/resource-pool-catalog.ps1`
- `components/proxmox/resource-pool-change.ps1`
- `components/proxmox/resource-pool-read.ps1`
- `components/proxmox/resource-pool-tree.ps1`
- `components/proxmox/shared.ps1`
- `components/system/health.ps1`
- `components/system/storage.ps1`
- `components/system/team-room.ps1`
- `components/yubikey/catalog.ps1`
- `config/PowerFlow.settings.ps1`
- `docs/features.md`
- `docs/proxmox-resource-pools.md`
- `docs/proxmox.md`
- `install-gui.sh`
- `install.ps1`
- `install.sh`
- `platform/common/proxmox-management.ps1`
- `platform/linux/adapters/proxmox-management.ps1`
- `platform/windows/adapters/proxmox-management.ps1`
- `platform/windows/bindings.ps1`
- `tests/core/command-compatibility.ps1`
- `tests/core/fixtures/public-routes.json`
- `tests/core/pfw-routing.ps1`
- `tests/core/release-catalogue.ps1`
- `tests/core/run.ps1`
- `tests/core/whats-new.ps1`
- `tests/proxmox/guest-packaging.ps1`
- `tests/proxmox/resource-pool-changes.ps1`
- `tests/proxmox/resource-pool-existing.ps1`
- `tests/proxmox/resource-pool-fixture.ps1`
- `tests/proxmox/resource-pool-model.ps1`
- `tests/proxmox/run.ps1`
- `tests/yubikey/run.ps1`
- `components/help/catalog.ps1`
- `components/proxmox/resource-pool-metrics.ps1`
- `components/proxmox/resource-pool-search.ps1`
- `docs/log/2026/December/26 Sat/log-13.md`
- `docs/plan/v5.9.6/checklist.md`
- `docs/plan/v5.9.6/command-coverage.md`
- `docs/plan/v5.9.6/command-inventory.md`
- `docs/plan/v5.9.6/implementation-notes.md`
- `docs/plan/v5.9.6/implementation-plan.md`
- `docs/plan/v5.9.6/verification.md`
- `platform/common/proxmox-metrics.ps1`
- `tests/core/help-actions.ps1`
- `tests/proxmox/resource-metrics.ps1`
- This log and the local master planning checklist

## Verification and decisions

See the [verification record](../../../../plan/v5.9.6/verification.md). The owner assigned this patch number and requested publication. Used the existing version writer in isolation to avoid including unrelated edits. Preserved the separate storage work and protected plans. The release contains no private HTML, briefing documents or live host captures.

Fixed completion for PowerShell's dash handling, a width mismatch in the manual, error handling in the finder and an adjacent-letter typo in pool search. Reviewed paths and package contents and used simulated transports. No live infrastructure changes.

No bug reported by user

## Commit message

`vr-commit (v5.9.6) - Unify command help and add resource trees and guarded pool moves`
