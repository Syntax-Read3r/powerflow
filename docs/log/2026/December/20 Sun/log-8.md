# Log 8 — 20 December 2026 — 17:48 UTC

## Work performed

Prepared PowerFlow v5.7.0 in a clean checkout based on v5.6.0. The Windows and Linux PMX suites, eight local gates, isolated Debian file checks and installed helper simulation passed. The release workflow runs the checks that need GitHub context.

## Files modified

- `CHANGELOG.md` lines 5–34 contain the dated release notes and links to the tagged guide and evidence.
- `README.md` lines 108–110 and 657–659, `COMPONENTS.md` lines 253–255 and `docs/proxmox.md` lines 67–157 cover clone options, the optional helper, verification and recovery.
- `docs/plan/v5.7.0/implementation-plan.md` lines 9–14 and `verification.md` lines 24–31 record the open lab demonstration. The [implementation log](log-7.md) lists the code and regression changes.
- The release command updates `config/PowerFlow.settings.ps1` line 12. This entry records the release work.

## Decisions

Keep unrelated changes and private inputs out of the public archive. The requested release identifies first-boot setup as experimental. Real Proxmox hook timing, deployment and a second boot remain unverified. No live VM action was performed.

No bug reported by user.

Implementation commit `feat: start verified Proxmox clones and register one-time Debian setup`.

Release commit `vr-commit (v5.7.0) - Start verified Proxmox clones and register one-time Debian setup`.
