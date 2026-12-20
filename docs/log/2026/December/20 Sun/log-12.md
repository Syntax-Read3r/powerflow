# Log 12 — 20 December 2026 — 19:25 UTC

## Work performed

Prepared v5.9.0 in an isolated checkout of the published v5.8.0 commit. Reviewed the [register and pool tree verification](../../../../plan/v5.9.0/verification.md) and ran the Proxmox fixtures on Windows and Linux. Parsed 276 scripts on each platform. Both temporary installations loaded the 14 register forms and the connected tree, refused redirected changes, reopened a synthetic register and preserved it and PowerShell through uninstall. All eight local release gates and 130 flag assertions passed.

## Files modified

- `CHANGELOG.md` lines 5–26 date the release, describe live identity checks and link to tagged documentation.
- `docs/plan/v5.9.0/implementation-plan.md` lines 1–5 and `verification.md` under Limits distinguish local evidence from publication. The [implementation log](log-11.md) lists the code, documentation and tests.
- PowerFlow’s `release` command updates `config/PowerFlow.settings.ps1` line 12.

## Decisions

Use the minor release path. Include the synthetic fixtures and captures. Leave planning inputs, upcoming versions, local workspace changes and private records out of the release. Keep all infrastructure operations simulated.

No bug reported by user.

Release commit `vr-commit (v5.9.0) - Plan VMIDs privately and browse connected Proxmox pool trees`.
