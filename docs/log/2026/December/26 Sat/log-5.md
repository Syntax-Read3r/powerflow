# Log 5 — 26 December 2026, 18:01:26 UTC

The [second v5.9.3 workflow](https://github.com/Syntax-Read3r/powerflow/actions/runs/51986305610) passed the Windows prerequisite suite and reported 407 successful core checks, then returned exit 1. Publication did not start.

## Findings and correction

Reproduced the GitHub Actions PowerShell wrapper in the isolated release export. It propagates the last native exit status after the script returns. Both the core and Git suites reported success and left 1 behind. The navigation and file suites returned 0.

- `tests/core/project-templates.ps1` lines 7–18 and 34–44 restore the pre-cancellation status and check the exact environment file visible to Git. The two private-file assertions remain in place.
- `tests/git/interactive-outcomes.ps1` lines 6–20 scope simulated Git and picker exit codes to the test. The failed checkout still has to suppress a success message.

Keep the product, archive and version unchanged. Verify the runner's exit status as well as test output before retrying the unpublished tag.

No bug reported by user

Commit message — `test: keep expected native exit codes inside regression fixtures`
