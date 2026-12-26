# Log 15 — 26 December 2026 — 22:25:32 UTC

## Work performed

Investigated the Linux installed-profile failure in the first v5.9.6 run. A module title omitted the familiar navigation label. Reproduced the failure locally with the other five manual matches passing. Restored the label and verified the unchanged workflow step against an isolated Linux installation. Kept all platform checks intact.

## Files changed

- `components/help/catalog.ps1` restores Navigation in the module name.
- `tests/core/help-actions.ps1` checks the headings in the regular profile tests at 40, 80 and 120 columns.
- This session log.

## Verification and decisions

GitHub did not publish the first candidate. Keep that commit in main history and advance the unpublished candidate to its direct successor under the same release number. Verify the exact remote commit and the absence of a published release before retrying.

No bug reported by user

## Commit message

`fix(help): retain the navigation heading in the v5.9.6 manual`
