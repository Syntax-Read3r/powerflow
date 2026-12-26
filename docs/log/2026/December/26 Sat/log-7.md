# Log 7 — December 26, 2026 — 18:13:39 UTC

## Work performed

Began the next approved release after publication of v5.9.3. Compared the working files with the prior tag. Reproduced history, op binding and guest agent discrepancies. Recorded findings before the execution sequence. Implemented v5.9.4 and prepared the maintenance catalogue, installer pins, changelog, references and workflow checks.

Tested each shared adapter boundary, compatibility, isolated profiles and upgrade behaviour. Built the archive locally twice and loaded the result after upgrading an isolated v5.9.3 installation. Recorded [tests, measurements and outstanding acceptance](../../../../plan/v5.9.4/verification.md). The working tree included unrelated changes and existing folder sizing work. Line references below describe changes against the pre-task copy, including the insertion points of extracted blocks.

## Decisions

Keep public additions deferred for the assigned patch. Keep transport, privilege decisions, native streams and SSH askpass cleanup in their adapters. Preserve the existing subtree staging contract and treat fzf as a message prompt. Retain eager startup because the paired trial results were inconsistent and the first-use cost was material. Leave previous and shelved plans unchanged. No releases, live mutations, remote pushes or account changes.

## Files modified

| Path | Current lines |
| --- | --- |
| `components/core/powerflow.ps1` | 126 |
| `components/core/releases.json` | 5–11 |
| `components/files/clipboard.ps1` | 26, 32, 35, 38, 42–46, 150–152 |
| `components/files/listing.ps1` | 311–313, 314 |
| `components/git/branches.ps1` | 23–25, 30–31, 33, 64, 70–72, 78, 103–106, 151–163, 171–175, 178–179, 234–245, 265, 268, 307, 329 |
| `components/git/commit.ps1` | 11–18, 20–21, 53, 55, 86–90, 103, 106, 110–111, 114, 120, 123, 126–180, 216–218, 220, 227, 230, 252 |
| `components/git/interactive.ps1` | 326 |
| `components/git/release.ps1` | 589–590 |
| `components/git/rollback.ps1` | 8, 33, 37, 60, 63 |
| `components/github/command.ps1` | 156–159 |
| `components/help/menu.ps1` | 79, 125, 130, 178–190, 268 |
| `components/help/registry.ps1` | 77–79, 88–90, 100–101, 118–137 |
| `components/navigation/directory.ps1` | 50–60, 64–67, 69–70, 71, 73–74, 75, 77–78, 80, 82, 84–95, 111 |
| `components/network/servers.ps1` | 18, 60, 63, 72, 442 |
| `components/proxmox/guest-connection.ps1` | 132 |
| `components/proxmox/network-config-model.ps1` | 92–98 |
| `components/proxmox/network-read.ps1` | 134, 212–214 |
| `components/proxmox/shared.ps1` | 307–312, 315–320 |
| `components/proxmox/vm-change.ps1` | 721, 732–738, 741, 742, 744–775, 778–788, 791–796, 798–799 |
| `components/shared/outcome.ps1` | 99–100, 106–107, 110–126, 128–129 |
| `components/shell/bash-compat.ps1` | 128–129, 171–182, 191–215, 217–218 |
| `components/shell/brothers.ps1` | 38–39, 48, 83 |
| `components/system/apps.ps1` | 594–595 |
| `components/system/config-files.ps1` | 12–31, 34–36 |
| `components/system/shutdown.ps1` | 79 |
| `components/system/storage.ps1` | 578 |
| `components/terminal/tabs.ps1` | 41–47, 51, 61, 69–74 |
| `config/PowerFlow.settings.ps1` | 12, 34 |
| `platform/common/container.ps1` | new 1–413 |
| `platform/common/powerflow-update.ps1` | 72–76 |
| `platform/common/proxmox-management.ps1` | new 1–559 |
| `platform/common/reachability.ps1` | new 1–48 |
| `platform/common/ssh-session.ps1` | new 1–6 |
| `platform/linux/adapters/container.ps1` | 65, 217, 421 |
| `platform/linux/adapters/openers.ps1` | 18, 21, 39, 41 |
| `platform/linux/adapters/power.ps1` | 15–26, 27, 31–33, 35–36 |
| `platform/linux/adapters/proxmox-management.ps1` | 16, 24, 106, 309 |
| `platform/linux/adapters/reachability.ps1` | new 1–1 |
| `platform/linux/adapters/ssh-session.ps1` | 34 |
| `platform/linux/first-boot/install.sh` | 23 |
| `platform/windows/bindings.ps1` | 41–46, 67, 71–72, 76 |
| `platform/windows/adapters/container.ps1` | 50, 183, 359 |
| `platform/windows/adapters/openers.ps1` | 23 |
| `platform/windows/adapters/power.ps1` | 13 |
| `platform/windows/adapters/proxmox-management.ps1` | 16, 75, 273 |
| `platform/windows/adapters/reachability.ps1` | new 1–1 |
| `platform/windows/adapters/ssh-session.ps1` | 45 |
| `platform/windows/adapters/terminal.ps1` | 30–31, 36–71, 80, 83, 88, 95, 102 |
| `windows-only/wsl.ps1` | 5, 8, 10, 12, 14, 16–17, 22 |
| `tests/containers/adapter-contract.ps1` | 18, 36, 165, 179 |
| `tests/containers/behaviour.ps1` | 212, 235 |
| `tests/containers/test-helpers.ps1` | 101–107 |
| `tests/core/command-compatibility.ps1` | new 1–127 |
| `tests/core/release-source.ps1` | 43, 51–55 |
| `tests/core/run.ps1` | 38 |
| `tests/core/startup-measurements.ps1` | new 1–108 |
| `tests/core/upgrade-state.ps1` | 27–34 |
| `tests/core/whats-new.ps1` | 29, 36 |
| `tests/core/fixtures/command-compatibility.json` | new 1–71 |
| `tests/core/fixtures/public-routes.json` | 2 |
| `tests/files/clipboard-results.ps1` | 51, 53–54 |
| `tests/git/run.ps1` | 9–10 |
| `tests/git/shared-actions.ps1` | new 1–59 |
| `tests/navigation/outcomes.ps1` | 97–137 |
| `tests/network/adapter-contract.ps1` | 11, 16–25 |
| `tests/network/reachability.ps1` | new 1–60 |
| `tests/network/run.ps1` | 8–9 |
| `tests/proxmox/agent-states.ps1` | 89–93 |
| `tests/proxmox/guest-packaging.ps1` | 14–15 |
| `tests/proxmox/mutation-safety.ps1` | 59–100 |
| `tests/proxmox/network-contracts.ps1` | 107–109, 139–146 |
| `tests/proxmox/parse-diagnostics.ps1` | 118–121 |
| `tests/proxmox/run.ps1` | 4, 8 |
| `tests/shell/command-routing.ps1` | new 1–133 |
| `tests/shell/run.ps1` | 6–7 |
| `.github/workflows/release-bundle-archive.yml` | 74–78 |
| `.github/workflows/release-validate-linux.yml` | 144–153 |
| `.github/workflows/release-validate.yml` | 509–512 |
| `docs/plan/v5.9.4/checklist.md` | 6–8, 12–15, 19–21, 25–29, 33–37, 41–50 |
| `docs/plan/v5.9.4/command-map.md` | 5–6 |
| `docs/plan/v5.9.4/execution-notes.md` | new 1–20 |
| `docs/plan/v5.9.4/implementation-plan.md` | 3–7 |
| `docs/plan/v5.9.4/verification.md` | new 1–94 |
| `CHANGELOG.md` | 5–16 |
| `COMPONENTS.md` | 37–38, 96–100, 103–111, 128, 295 |
| `IMPORT_ORDER.md` | 57–62, 100–101 |
| `README.md` | 524–529, 547–550, 575, 580, 582–583, 598–600, 834–851 |
| `install.ps1` | 128–134, 190 |
| `install-gui.sh` | 31 |
| `install.sh` | 550 |
| `docs/plan/README.md` | 20, 23–27 |
| `docs/log/2026/December/26 Sat/log-7.md` | new task record |

**Bug status** — No bug reported by user

**Commit message** — No commit — local implementation and verification only. Awaiting review and publication approval.
