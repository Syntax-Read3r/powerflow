# Log 1 — 25 December 2026 — 01:07 UTC

## Work performed

The owner requested publication of v5.9.1. Prepared a clean release checkout
from the previous main commit and selected the approved console feature, tests,
operator documentation and synthetic evidence. Kept unrelated work, private
briefs and deferred enrolment plans outside the release.

## Files modified

- `CHANGELOG.md` lines 5–20 date the release and describe all four commands,
  pending changes, guest authentication and safe detachment.
- `docs/plan/v5.9.1/implementation-plan.md` lines 3–5 and `verification.md`
  lines 1–23 record the release decision and outstanding live acceptance.
- `config/PowerFlow.settings.ps1` line 12 is the release command's version source.
- `docs/log/2026/December/24 Thu/log-2.md` lines 1–31 list the implementation,
  tests, documentation and affected line ranges in the feature commit.

## Decisions and checks

Run the PowerFlow release command in isolation because it stages all changes.
Keep the existing main branch and tag workflow. On Windows and Linux, 285 scripts
parsed, eight local gates passed and the sandboxed installer loaded 113 help
entries. Uninstall removed all 176 tracked files and kept pre-existing tools.
The Linux pseudo-terminal check passed with fake native processes. Live Proxmox
login, detachment and timings require a separately authorised environment.

No bug reported by user.

Commit messages

- `feat: open local Proxmox VM consoles and inspect current and pending sockets`
- `vr-commit (v5.9.1) - Open local Proxmox VM consoles and check current and pending serial sockets`
