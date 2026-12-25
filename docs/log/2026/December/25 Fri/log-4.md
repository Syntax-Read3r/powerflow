# Log 4 — 25 December 2026 — 15:31 UTC

## Work performed

Implemented the six approved v5.9.2 phases. Routed short and legacy commands
through one updater, verified installation, added offline upgrade notices and
replay, and exercised isolated Windows and Linux profiles. Each platform passed
318 core checks, 126 flag assertions, eight local gates and the 113-action
PMX reference. Five GitHub-only gates remain for publication.

## Files modified

- `Microsoft.PowerShell_profile.ps1` lines 56–104, 129–130 and 244–294.
- `components/core/powerflow.ps1` lines 1–136, `components/core/version.ps1`
  lines 58–225 and 276–306, `components/core/recovery.ps1` lines 36–100 and
  `components/core/dependencies.ps1` around line 35.
- `components/help/menu.ps1` lines 177–193 and 220–255,
  `components/core/whats-new.ps1` lines 1–196 and
  `components/core/releases.json` lines 1–85.
- `install.ps1` lines 19–231, 278–385 and 496–528,
  `platform/common/powerflow-update.ps1` lines 1–160 and both
  `platform/windows/adapters/powerflow-update.ps1` and
  `platform/linux/adapters/powerflow-update.ps1` lines 1–3.
- `tests/core/run.ps1` lines 1–38, `tests/core/pfw-routing.ps1` lines 1–47,
  `tests/core/update-confirmation.ps1` lines 1–102, `tests/core/upgrade-state.ps1`
  lines 1–134, `tests/core/whats-new.ps1` lines 1–50,
  `tests/core/release-catalogue.ps1` lines 1–68 and
  `tests/core/fixtures/public-routes.json` lines 1–76.
- `.github/workflows/release-validate.yml` lines 497–499 and
  `.github/workflows/release-validate-linux.yml` lines 128–130.
- `config/PowerFlow.settings.ps1` line 12, `CHANGELOG.md` lines 5–25,
  `README.md` lines 219–223, 806–813, 872–905 and 928, `COMPONENTS.md`
  lines 56 and 98–100, `IMPORT_ORDER.md` lines 73–76 and 171–186 and
  `docs/release-checklist.md` lines 15–29.
- `docs/plan/README.md` lines 5–12, `docs/plan/v5.9.2/implementation-plan.md`
  lines 3–35, `docs/plan/v5.9.2/verification.md` lines 1–100 and this log.

## Decisions

Validate explicit consent before flag binding. Keep a receipt outside the
replaced tree and acknowledge only after successful interactive display.
Retain the original profile backup and tool ownership across upgrades.
See the earlier [updater work](../../July/17%20Fri/log-1.md) and
[verification record](../../../../plan/v5.9.2/verification.md).
Preserved the supplied brief, unrelated edits and all v5.10.0 planning files.

**Bug status** — No bug reported by user. Investigation exposed and corrected
consent, reminder and update-verification defects.

**Commit message** — No commit — local implementation and verification only.
