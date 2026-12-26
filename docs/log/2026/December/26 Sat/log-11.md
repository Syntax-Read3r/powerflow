# Log 11 · 26 December 2026 · 20:57:27 UTC

## Release preparation

The owner approved publishing v5.9.5. The published baseline and remote main both pointed to `c5efbd7`. The settings and three installer pins already select v5.9.5. Assemble this release in an isolated checkout to avoid another version bump and keep prior planning and folder changes local.

## Files and decisions

- `CHANGELOG.md` lines 5–16 date the entry, explain the upgrade and describe the resource and console fixes.
- `docs/plan/v5.9.5/implementation-plan.md` line 3, `checklist.md` publication section and `verification.md` lines 3 and 106 record approval and scope. The local master checklist tracks publication separately.
- The [implementation inventory](log-10.md) records the changes across the shared renderer, adapters, views, install paths and tests. Preserve published volume targeting in `components/system/storage.ps1` and exercise single-pass sizing through the existing volume view in `tests/storage/storage-behaviour.ps1`.
- Rebuild the archive from the selected tree. Check installation and upgrade, the workflow, public downloads and their hashes before recording publication.

No bug reported by user

Commit message — `vr-commit (v5.9.5) - Correct resource readings and improve terminal layouts`
