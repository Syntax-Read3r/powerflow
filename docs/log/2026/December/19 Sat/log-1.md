# PowerFlow v5.3.0 guest management

Release preparation began on 19 December 2026 at 23:05 UTC.

## Work performed

Prepared the guest management release from v5.2.1. Checked the release candidate in an isolated checkout. All 43 command forms and the full PMX suite passed on Windows and Linux. The eight local release gates, PowerShell syntax checks and isolated installation and removal tests passed. See the [verification report](../../../../plan/v5.3.0/verification.md).

## Files modified

- `components/proxmox/guest*.ps1` adds the action catalogue, identity checks, Debian operations, change planning and routing. `components/proxmox/command.ps1` and `help.ps1` expose the public commands.
- `platform/common/guest-ssh.ps1` and the Windows and Linux adapters implement SSH transport, guest-agent reads and VM display-name changes. `Microsoft.PowerShell_profile.ps1` lines 186–190 load the guest components.
- `tests/proxmox/` covers the command inventory, simulated guest operations, transport and installer. The README, component list, load order, feature list and [guest guide](../../../../proxmox-guest.md) document the feature.
- `CHANGELOG.md` contains the dated release notes. The release command manages the version in `config/PowerFlow.settings.ps1` line 12.

## Decisions

The release includes only the guest management work and supporting documentation. Guest operations were simulated. Live authentication, privileged changes and recovery on a disposable guest remain open for separate verification.

No bug reported by user.

Implementation commit `feat: manage Debian guests and Proxmox VM display names`.
