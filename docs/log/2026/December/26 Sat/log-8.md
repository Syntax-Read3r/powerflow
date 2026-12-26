# Log 8 — December 26, 2026 — 19:23:24 UTC

Reviewed the implementation and received explicit approval to release PowerFlow v5.9.4. The local and remote base was v5.9.3 at `3f81a4f`. The version and all three installer pins already select 5.9.4. Use the reviewed release file list and the pre-implementation snapshot to separate overlapping edits. Preserve local storage drill-down work and planning migration changes. The interactive version picker would bump the version again and stage unrelated files.

## Files and decisions

- `CHANGELOG.md` lines 5–17 date the release, describe the update path and explain the remote deletion prompt.
- `docs/plan/v5.9.4/implementation-plan.md` line 3, `checklist.md` section 6 and `verification.md` introduction and inventory record approval and scope. Update the local master checklist at `docs/plan/README.md` lines 20–30 without publishing the unrelated reorganisation.
- [Implementation file inventory and decisions](log-7.md) cover product, installer, tests, CI and documentation. This log records the release attempt. Verify the isolated candidate, archive, publication, asset integrity, installation and upgrade before reporting success.

No bug reported by user

Commit message — `vr-commit (v5.9.4) - Improve command discovery, Git safeguards and shared runtime checks`
