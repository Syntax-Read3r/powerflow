# v5.8.0 verification · 20 December 2026

[Captured manual, inline help, reset preview and local SSH walkthrough](verification-preview.txt) · [User guide](../../yubikey.md) · [Implementation plan](implementation-plan.md)

The v5.7.0 baseline returned “Nothing called 'yubi'”. The installed test profiles now display the eight rows once and retain existing `pmx` and `srv` help.

| Local run | Result |
| --- | --- |
| Windows PowerShell 7.6.10, `tests/yubikey/run.ps1` | 208 assertions passed |
| Linux PowerShell 7.4.2 in a network-disabled container, same script | 209 assertions passed, including the additional symbolic link case |
| `tests/flags/run.ps1` | 130 assertions passed |
| `tests/network/run.ps1` | Passed, including 23 askpass assertions |
| `tests/windows/run.ps1` | Passed prerequisite, settings, isolated installation and removal checks |
| `tests/gates.ps1` | Eight passed. Five GitHub-context checks skipped locally. |

## What ran

- **Y01–Y03 and Y12.** Exercise bare help, detail, aliases, completion, inline help, fallback and selected browser results. Check wrapping at 40, 60, 80 and 120 columns. A separate Windows `fzf --filter` run returned eight rows for `YubiKey`, the setup row for `install` and the SSH row for `hardware key`. The interactive selection test uses a stub. Help and profile loading trigger zero YubiKey probes.
- **Y04–Y11.** Count inaccessible and serial-less devices. Simulate swaps, blocked and uncertain states, failed PIN operations and both reset spellings. Assert fixed commands, native confirmation, no retry and separate results for reset and optional PIN. The reset executable never ran.
- **Y13–Y18.** Test package mappings and consent, stale paths, ownership, cancellation and repeated setup with a fake CLI. Load installed profiles in fresh processes after a simulated optional installation and a `-NoDeps` upgrade. Startup integrations and package managers are replaced in the temporary copy.
- **Y19–Y24.** Simulate OpenSSH, security-key public data, handles, enrolment and signing. Use real disposable directories, file moves and owner ACLs or modes. Check wrong public data, failed verification, changed challenge, cancelled signing, fresh resident identifiers, interrupted creation, collisions and cleanup. A PowerShell echo fixture round-trips binary stdin and a second subprocess checks failure classification even when stdout resembles success.

Run `pwsh -NoProfile -NonInteractive -File tests/yubikey/run.ps1` from the checkout. Both release workflows now run this suite.

## Remaining physical checks

No real YubiKey, CLI package installation, PIN, SSH key generation, signature or server was involved in the new suite. Hardware compatibility, actual OS prompts, publisher signatures, distro packaging and terminal appearance in different themes remain unverified. The terminal has no HTML or desktop UI to compare. Use an owner-approved spare key to check detection and optional local signing separately. Do not reset hardware as part of verification.

GitHub runs tag parsing, required-file checks for the release, version matching, dated changelog validation and the workflow bootloader check as part of publication.
