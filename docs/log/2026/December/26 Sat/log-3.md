# Log 3 — 26 December 2026, 17:50:54 UTC

## Release preparation

The owner requested publication of v5.9.3. Checked GitHub's latest release and the remote main branch and confirmed the tag was available. Reviewed the release checklist and prepared an isolated export of the selected changes. Storage development, the broader planning reorganisation, unrelated edits, later plans and source archives stay out of the release.

## Files and decisions

- `CHANGELOG.md` lines 5–15 cover the upgrade from v5.9.2, recovery guide and compatibility notes. The release workflow adds versioned installation commands. Generated and inspected the actual release body and scanned the staged additions for private data.
- `config/PowerFlow.settings.ps1` line 12 and `components/core/releases.json` lines 5–11 identify this maintenance release. The installer pins, inventory and offline history match the tag.
- `components/files/replacement.ps1` lines 1–6 document the shared transfer functions and adapter. [Log 2](log-2.md) details the implementation and tests.
- `docs/plan/v5.9.3/` plan, investigation, checklist and verification identify approval and local verification scope. The local master checklist tracks publication separately.

## Verification

Windows and Linux parsed all 308 PowerShell scripts in the isolated export. The Linux file suite, core suite, native command checks and unattended installation and removal passed. The minimal Linux image skipped three optional Git assertions that passed in the earlier Git-enabled run. The five workflow checks requiring a tag passed with synthetic inputs. The bundle workflow produced a locally verified archive with 207 entries.

Use the release commit and lightweight tag convention on the explicitly selected files. Verify the GitHub workflow, published assets and clean installation after pushing.

No bug reported by user

Commit message — `vr-commit (v5.9.3) - Protect file transfers, installation ownership and Git cleanup`
