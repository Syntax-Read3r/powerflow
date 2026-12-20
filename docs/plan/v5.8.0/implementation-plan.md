# v5.8.0 · Local YubiKey support

Let a Windows or Linux user discover, set up and check a YubiKey and use a hardware-backed SSH pair locally. Follow the [investigation](implementation-notes.md). Keep VMIDs, servers and SSH policy out of scope.

1. Build the passive catalogue and strict router in `components/yubikey/catalog.ps1` and `command.ps1`. Wire both spellings into `Microsoft.PowerShell_profile.ps1`, `components/help/registry.ps1` and `menu.ps1`. Check every view, search, help at any position and completion.
2. Implement trusted discovery and fixed native actions in `platform/{windows,linux}/adapters/yubikey.ps1` and `platform/common/yubikey*.ps1`. Share package choices with `adapters/packages.ps1`. Add opt-in tracking to `components/core/dependencies.ps1` and `install.ps1`. Check missing, broken, stale and conflicting installations, consent and persistence.
3. Use `components/yubikey/setup.ps1` for discovery, status, setup and PIN. Isolate reset from setup. Check identity and state on both sides of writes. Exercise swaps, denial, lockout, uncertainty, interrupted steps and reruns with fakes.
4. Add `components/yubikey/ssh.ps1` and platform file helpers for local preflight, existing pairs, protected creation and independent signing tests. Check both storage modes, agent isolation, cancellation, partial results, permissions, collisions and cleanup.
5. Cover Y01–Y24 in `tests/yubikey/run.ps1` and `.github/workflows/release-validate.yml`. Run offline Windows and Linux tests and affected suites. Capture manual and preview evidence in this folder and record limits. Update `README.md`, `CHANGELOG.md`, `COMPONENTS.md`, `IMPORT_ORDER.md`, `docs/{yubikey,installation,installed-packages,instructions}.md`, the master checklist and the work log.

## Release status

All five steps are implemented for v5.8.0. [Offline verification](verification.md) covers simulated device and SSH operations on both platforms. Physical checks remain open. The release workflow owns the version bump, tag and [publication](https://github.com/Syntax-Read3r/powerflow/releases/tag/v5.8.0).

## Rollback

Revert the registration, alias, imports, platform files, optional installer hook, tests and associated help as a unit. Retain installed software, ownership records and every SSH file. Reverting software cannot undo a hardware reset.
