# Log 2 — 26 December 2026, 16:27:43 UTC

## Work performed

Implemented the approved v5.9.3 safety plan across six phases. Reproduced both overwrite failures in disposable folders before editing the product. Added replacement and recovery checks, hardened the installer and Git commands, tested the packaged upgrade and recorded [results and limitations](../../../../plan/v5.9.3/verification.md). The Windows and Linux core suites each passed 407 checks.

## Files and areas changed

Line ranges refer to this working tree. New files and whole-script changes are listed in full.

- `Microsoft.PowerShell_profile.ps1` 155, `components/files/replacement.ps1` 1–162, `operations.ps1` 291–757, `clipboard.ps1` 45–148 and `rename.ps1` 23–225. Both `platform/{windows,linux}/adapters/file-replacement.ps1` files and both clipboard adapters.
- `components/git/branches.ps1` 78–81, 266–276 and 431, `components/git/interactive.ps1` 11–82 and the hash picker and registration, `components/git/reset.ps1` 1–167 and `components/help/menu.ps1` 124–125.
- `components/github/browser.ps1` 70–117, `components/navigation/directory.ps1` 232–235, `components/system/apps.ps1` 514–517, `platform/linux/adapters/pwsh-update.ps1` 63–66, `platform/windows/adapters/terminal.ps1` 50–80 and `windows-only/wsl.ps1` 18–61.
- `components/projects/create-next.ps1` 10–359, Docker, scripts and generated setup instructions through 1658. `config/PowerFlow.settings.ps1` 12–20 and `components/core/releases.json` 5–11.
- `install.ps1` 34–190, 217–457 and 617–659, `uninstall.ps1` 1–256, `install.sh` 22–89 and 344–578, `install-gui.sh` 18–48 and 132–160. `platform/common/installation-inventory.ps1` and `platform/common/legacy-installation.json` in full. `platform/common/powerflow-update.ps1` 64 and 144–164, `components/core/version.ps1` 137–172 and `components/core/recovery.ps1` 15–108.
- `.github/workflows/release-bundle-archive.yml` 52–82, `.gitattributes` 10–11 and `.gitignore` 24–26. The planning archive stays local.
- `tests/files/run.ps1`, `silent-failure.ps1`, `replacement.ps1` and `clipboard-results.ps1`. `tests/git/run.ps1`, `cleanup-safety.ps1` and `interactive-outcomes.ps1`. `tests/core/run.ps1` plus new `installation-inventory.ps1`, `installation-recovery.ps1`, `project-templates.ps1` and `release-source.ps1`. Updated `tests/core/fixtures/public-routes.json` 2–74, `update-confirmation.ps1` 17–20, `upgrade-state.ps1` 35–49 and `whats-new.ps1` 29–43. `tests/safety/decisions-safety.ps1` 180–201, `tests/windows/uninstall-scoop-safety.ps1` 61–86 and `tests/yubikey/profile.ps1` 15–19.
- `README.md` 907–917 and 1027, `COMPONENTS.md` 19, 33 and 236–248, `IMPORT_ORDER.md` 57–99, `CHANGELOG.md` 5–13. New `docs/installation-safety.md`, revised `docs/installation.md`, `docs/troubleshooting.md`, `docs/features.md` and `docs/release-checklist.md`. Updated `docs/plan/README.md` 9–17 and `docs/plan/v5.9.3/` investigation, implementation plan, checklist and verification. Created this log.

## Decisions

- Keep both originals available during replacement. Preserve uncertain files and a journal after partial operations. A clean recovery shell leaves the profile in place.
- Trust known v5.9.1 and v5.9.2 file digests for legacy migration. Use an ownership receipt on new installs. Retain private edits through reinstall and removal. Keep user-selected shells and altered launchers.
- Verify one selected archive and run its installer. The initial script remains a trust boundary. Legacy Git cleanup requires interactive, specific approval.
- Preserve earlier working-tree edits and shelved plans. Work stops at local verification for this version.

No bug reported by user

No commit — implementation and local verification only. Publication has not been requested.
