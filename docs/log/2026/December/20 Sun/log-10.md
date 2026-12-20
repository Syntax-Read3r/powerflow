# Log 10 — 20 December 2026 — 18:29 UTC

## Work performed

Prepared PowerFlow v5.8.0 from the published v5.7.0 commit in a clean checkout. Ran the YubiKey scenarios on Windows and Linux, the flag, server privacy and Windows installer suites, and the eight local release gates. All passed. Both platforms parsed 263 scripts and completed an isolated install, help check, redirected-input check and uninstall. The [verification record](../../../../plan/v5.8.0/verification.md) distinguishes simulated operations from physical checks.

## Files modified

- `CHANGELOG.md` lines 5–28 contain the dated release notes and tagged documentation links.
- `README.md` lines 64–70 and 639–652 cover setup and the eight commands.
- `docs/plan/v5.8.0/implementation-notes.md` line 3, `implementation-plan.md` lines 3–13 and `verification.md` lines 3–29 describe scope and release checks. The [implementation log](log-9.md) covers the feature and tests.
- PowerFlow’s release command updates `config/PowerFlow.settings.ps1` line 12.

## Decisions

Keep unrelated workspace changes and the original planning inputs out of the release. Document the CLI version and model restrictions on reset. Hardware operations and SSH signing were simulated. No live credentials or server access changed.

No bug reported by user.

Release commit `vr-commit (v5.8.0) - Set up a YubiKey and verify hardware-backed SSH keys locally`.
