# Log 10 · 26 December 2026 · 19:42:05 UTC

## Work performed

Began the next approved patch after v5.9.4. Reproduced inaccurate capacity, state and guest counts from isolated fixtures before implementing the six phases. Added validated readings and shared terminal layout. Updated node, storage, guest, disk, network, pool, console, system, server, container, help and upgrade views. Recorded [regression checks and remaining manual work](../../../../plan/v5.9.5/verification.md).

## Files modified

These ranges enclose the edits relative to the working tree at the start of this task.

- `.github/workflows/release-bundle-archive.yml` (60–80)
- `CHANGELOG.md` (5–13)
- `COMPONENTS.md` (50–280)
- `components/containers/containers.ps1` (100–609)
- `components/core/releases.json` (6–12)
- `components/core/whats-new.ps1` (7–163)
- `components/help/menu.ps1` (105–253)
- `components/network/servers.ps1` (309–320)
- `components/proxmox/console-inventory.ps1` (98–183)
- `components/proxmox/console.ps1` (145–151)
- `components/proxmox/disk-model.ps1` (80–83)
- `components/proxmox/host.ps1` (12–220)
- `components/proxmox/network-view.ps1` (128–250)
- `components/proxmox/resource-pool-read.ps1` (86–132)
- `components/proxmox/resource-pool-tree.ps1` (7–150)
- `components/proxmox/resource-readings.ps1` (1–119)
- `components/proxmox/shared.ps1` (16–75)
- `components/proxmox/vm-read.ps1` (16–264)
- `components/proxmox/zfs.ps1` (15)
- `components/shared/terminal.ps1` (1–205)
- `components/shared/volumes.ps1` (96–97)
- `components/system/apps.ps1` (21–391)
- `components/system/health.ps1` (29–549)
- `components/system/storage.ps1` (40–545)
- `config/PowerFlow.settings.ps1` (12)
- `docs/plan/README.md` (31–39)
- `docs/plan/v5.9.5/checklist.md` (3–37)
- `docs/plan/v5.9.5/execution-notes.md` (1–32)
- `docs/plan/v5.9.5/implementation-plan.md` (3–7)
- `docs/plan/v5.9.5/terminal-previews.md` (5)
- `docs/plan/v5.9.5/verification.md` (1–106)
- `docs/proxmox.md` (8–839)
- `docs/terminal-views.md` (1–46)
- `IMPORT_ORDER.md` (83–112)
- `install-gui.sh` (31)
- `install.ps1` (135–195)
- `install.sh` (550)
- `Microsoft.PowerShell_profile.ps1` (125–193)
- `platform/common/powerflow-update.ps1` (23–41)
- `platform/linux/adapters/apps.ps1` (295–534)
- `platform/linux/adapters/proxmox.ps1` (7–93)
- `platform/linux/first-boot/install.sh` (24)
- `platform/windows/adapters/apps.ps1` (326–530)
- `platform/windows/adapters/proxmox.ps1` (16–19)
- `README.md` (699)
- `tests/containers/behaviour.ps1` (330–347)
- `tests/containers/test-helpers.ps1` (1)
- `tests/core/fixtures/public-routes.json` (2)
- `tests/core/release-source.ps1` (43–56)
- `tests/core/run.ps1` (19–38)
- `tests/core/terminal-layout.ps1` (1–66)
- `tests/core/upgrade-state.ps1` (27–99)
- `tests/core/whats-new.ps1` (25–37)
- `tests/network/public-output.ps1` (37–45)
- `tests/network/test-helpers.ps1` (1)
- `tests/proxmox/console-inventory.ps1` (78–103)
- `tests/proxmox/fixtures/resource-readings.json` (1–21)
- `tests/proxmox/lifecycle-storage.ps1` (33–35)
- `tests/proxmox/network-contracts.ps1` (182–194)
- `tests/proxmox/output-contracts.ps1` (95–124)
- `tests/proxmox/resource-readings.ps1` (1–137)
- `tests/proxmox/run.ps1` (4)
- `tests/proxmox/setup-fixture.ps1` (6)
- `tests/storage/root-report.ps1` (1–129)
- `tests/storage/storage-behaviour.ps1` (30–285)
- `tests/storage/volume-contracts.ps1` (169–211)
- `tests/yubikey/run.ps1` (20)
- `docs/log/2026/December/26 Sat/log-10.md` (created)

## Decisions

Keep JSON and planning data separate from display. Preserve zero, missing, invalid, conflicting and unavailable readings. Reuse one cluster response. Count missing console replies as unknown. Preserve original selections behind sanitised labels. Keep the existing local folder work in place.

The current patch adds no public commands. Archive and install tests ran in disposable profiles. Live infrastructure, existing enrolment plans and publication were outside the request.

## Reflection

Testing the actual adapters uncovered missing counters already converted to zero before formatting. Testing from the command router through the renderer helped distinguish retrieval problems from display problems.

## Bug status

No bug reported by user

## Commit message

No commit — awaiting publication approval
