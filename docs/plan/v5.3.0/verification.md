# v5.3.0 guest management verification

## Scope

PowerFlow v5.3.0 covers 43 public command forms and the collision-aware `guest` shortcut. The release checks use isolated profiles, synthetic endpoints and simulated guest operations.

## Evidence

- [Implementation notes and checklist](implementation-notes.md)
- [Rendered PMX overview, guest help, hostname mismatch and preview, and Docker diagnosis](verification-help.txt)
- [Independent help inventory](../../../tests/proxmox/fixtures/guest/expected-help.csv)
- [Guest fixture tests](../../../tests/proxmox/guest-management.ps1), [transport tests](../../../tests/proxmox/guest-transport.ps1), [packaging tests](../../../tests/proxmox/guest-packaging.ps1)

The hostname scenario uses VM 102 and synthetic evidence in the supplied kit. The fixture verifies association creation, readback, preview, cancellation, changed identity, uncertain execution, successful synchronization, repeat, explicit hostname setting and unlinking. The Docker fixture identifies the discrepancy between healthy state and configured publication with no live bind. Unknown network attachment counts and causes remain unknown.

## Automated checks

| Check | Environment | Result |
| --- | --- | --- |
| Supplied `Test-GuestEvidence.ps1` | Windows PowerShell 7.6.10, isolated extracted kit | Passed, data and reference decoder only |
| `pwsh -NoProfile -File tests/proxmox/run.ps1` | Windows PowerShell 7.6.10 | Passed before implementation and after integration |
| `pwsh -NoProfile -File tests/proxmox/run.ps1` | Linux PowerShell 7.6.10, portable runtime under Ubuntu WSL | Passed after integration, including real POSIX shell syntax checks |
| `tests/proxmox/guest-management.ps1 -EvidencePath .../verification-help.txt` | Windows | Independent 43-form inventory, inline help in three spellings, actual public dispatch, mocked mutation/read evidence |
| `tests/proxmox/guest-transport.ps1` | Windows and Linux | Child-process capture, output cap, timeout, redaction, pinned host-key argument fixture, atomic local association persistence and concurrent-write refusal |
| `tests/proxmox/guest-packaging.ps1` | Windows and Linux | Shared no-dependency installer in a temporary profile directory, file manifest, actual profile reload and shortcut collision |
| `tests/gates.ps1` | Windows | Eight applicable gates passed. Five tag or CI-context checks skipped |
| PowerShell parser | PowerShell 7.6.10 on Windows and Linux | All 212 scripts in the isolated release checkout parsed |
| Script block install, help and uninstall | Windows and Ubuntu WSL | Loaded PMX and the shortcut, checked rename help, removed all 136 tracked files and retained pre-existing tools |
| Linux installer and coreutils | Network-isolated PowerShell container | Loaded the installed guest help, confirmed native commands still resolve and uninstalled with pre-existing PowerShell intact |
| Windows PowerShell 5.1 parser | Windows | Ten new guest and bootloader scripts parsed. Guest runtime requires PowerShell 7 |
| `git diff --check` | Windows | Passed |

The Linux regression suite used a temporary portable PowerShell installation in Ubuntu WSL. The packaging test invokes the shared Linux copy path with `-NoDeps` on both platforms and then loads the fixture profile on the actual OS. Separate release checks used each native installer path. The Windows packaging run produced the existing Starship dumb-terminal message and still passed.

## Remaining live verification

The guest SSH terminal, key and password authentication, interactive sudo, the native guest agent, package execution and service transitions have only been simulated. The shell framing and subprocess bounds were verified locally. The actual configuration and guest changes were never sent to a real Proxmox server or Debian VM. No production password, host key, service, VM configuration or package state was changed.

Conservative behavior in this version includes:

- The default OpenSSH known-hosts file must contain the independently verified key for the `srv` alias. The implementation pins its current key material and uses default keys or the existing SSH agent. Custom OpenSSH configuration and identity file selection need separate compatibility validation.
- Privilege-dependent account inspection must establish the local UID, password state and administrator policy. Without sufficient read privileges, account mutations stop before writing. Cloud-init configuration requires hostname ownership review before changing the name.
- A successful native password command is reported as accepted. A service reload with a successful native completion and active service is also reported as accepted when the effective configuration cannot be independently demonstrated. Neither claims verification of an unobservable result.
- Cached package metadata has a conservative seven-day freshness limit. Ambiguous, stale, removing or otherwise unsafe upgrade plans cannot be applied. Real Debian package-manager prompts, lock contention and package signatures require disposable-guest validation.
- Agent read execution can report pending when Proxmox returns a PID at the timeout. The implementation does not retry the operation or claim completion. Read availability varies with the installed Proxmox and guest agent versions.
- The test fixture uses the standard Debian hostname and hosts-file layout. External configuration management is grounds for review.

Live verification on a disposable Debian 13 guest remains a separate follow-up, including interactive prompts and recovery. The [guest guide](../../proxmox-guest.md) contains the read-only starting sequence and preview commands.
