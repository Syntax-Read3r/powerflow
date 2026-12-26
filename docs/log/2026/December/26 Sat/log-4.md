# Log 4 — 26 December 2026, 17:57:22 UTC

The [first v5.9.3 workflow](https://github.com/Syntax-Read3r/powerflow/actions/runs/51985815956) stopped before publication. Its uninstall test expected the simulated Scoop manager but ran the repository uninstaller with its real adapter. Having Scoop installed locally hid that error. A fresh process with Scoop absent reproduced the same failure.

## Correction

`tests/windows/uninstall-scoop-safety.ps1` lines 46–111 now run the real entry point from the isolated installation, add the required helpers to its verified inventory, redirect local app data and record a marker when the test adapter is used. The original assertions on the message, absence of a prompt and absence of removal are retained. The corrected test passed without Scoop. The product and release contents are unchanged.

The GitHub release had not been created. Keep the requested version and advance the unpublished tag only if it still points to the failed run's commit.

No bug reported by user

Commit message — `test: isolate the Scoop uninstaller fixture from the host`
