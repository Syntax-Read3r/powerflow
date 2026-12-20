# Log 4 — 20 December 2026 — 13:27 UTC

## Work performed

Prepared the v5.5.0 release at the owner's request. Isolated the ZFS changes from other work in progress. The Windows and Linux PMX suites passed on the release tree. All 235 PowerShell files parsed on both systems. Temporary installs loaded the help topics and refused unsupported hosts. Uninstall kept the existing shell. Eight local release gates passed.

## Files modified

- `CHANGELOG.md` lines 5–21 contain the dated release notes.
- `docs/plan/v5.5.0/implementation-plan.md` lines 5–7 and `docs/plan/v5.5.0/verification.md` lines 3–14 record release scope and validation.
- The release command updates `config/PowerFlow.settings.ps1` line 12. [Log 3](log-3.md) covers implementation and offline acceptance.
- Created `docs/log/2026/December/20 Sun/log-4.md` for the release.

## Decisions

Publish inspection, selection, protected previews and verification. Keep live additions disabled until the separate lab checks pass. No production pool was accessed. See the [release](https://github.com/Syntax-Read3r/powerflow/releases/tag/v5.5.0) for publication status.

No bug reported by user.

Implementation commit `feat: preview and verify local ZFS mirror expansion`.

Release commit `vr-commit (v5.5.0) - Preview and verify ZFS mirror expansion on Proxmox`.
