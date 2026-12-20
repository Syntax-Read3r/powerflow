# Log 9 — 20 December 2026 — 18:00 UTC

## Work performed

Reviewed the v5.8.0 handoff, reproduced missing help, wrote findings and an implementation plan and added local YubiKey workflows. Verified isolated installation, upgrade, passive startup and simulated device and SSH journeys on Windows and Linux. See the [verification record](../../../../plan/v5.8.0/verification.md).

## Files modified

- `docs/plan/v5.8.0/` contains the investigation, plan and verification captures.
- `Microsoft.PowerShell_profile.ps1` lines 213–216 and `components/help/{registry,menu}.ps1` lines 42–65 and 41–286 load and display the new module.
- `components/yubikey/` adds `catalog.ps1` lines 1–71, `command.ps1` lines 1–95, `setup.ps1` lines 1–248 and `ssh.ps1` lines 1–140.
- `platform/common/yubikey-native.ps1` lines 1–126 and `yubikey-ssh.ps1` lines 1–206 supply the process and file boundaries. `platform/{windows,linux}/adapters/yubikey.ps1` lines 1–149 implement platform checks. Package mappings live in the adjacent `packages.ps1` files, Windows lines 18–24 and Linux lines 57–61.
- `components/core/dependencies.ps1` lines 27–30 and `install.ps1` lines 16–36, 313–320 and 469–490 cover opt-in installation and ownership.
- `tests/yubikey/` adds the runner, adapter, device, fixture, profile and SSH checks. `.github/workflows/release-validate.yml` lines 401–409 and 461–463 and `release-validate-linux.yml` lines 128–130 run validation.
- `README.md` lines 64–70, `CHANGELOG.md` lines 5–21, `IMPORT_ORDER.md` lines 111–115, `COMPONENTS.md` lines 96–101, `docs/yubikey.md`, `docs/installation.md` lines 13–20, `docs/installed-packages.md` lines 12–23 and `docs/instructions.md` lines 239–244 document usage and maintenance.

## Decisions

Use the v5.8.0 folder convention. Keep VMID work separate. Preserve prior CLI ownership and SSH files. Restrict reset to a reviewed reinsertion implementation. Keep live hardware checks outside the offline suite.

No bug reported by user.

Implementation commit `feat: add local YubiKey setup and hardware-backed SSH checks`.
