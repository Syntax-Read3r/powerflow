# Log 6 — 25 December 2026 — 16:29 UTC

## Work performed

The [first release run](https://github.com/Syntax-Read3r/powerflow/actions/runs/51814607949)
stopped before publication. Reproduced the failure in the existing offline
YubiKey installation test. Its synthetic source omitted `uninstall.ps1`,
which the full installer now verifies before replacing files.

## Files modified

- `tests/yubikey/profile.ps1` lines 11–17 and 59 stage the uninstaller,
  isolate the data directory and check the installed file.

## Decisions and checks

Preserve the installer checks. The corrected fixture passed 208 assertions
on Windows and 209 on Linux with simulated devices. The Windows prerequisite
tests passed. No enrolment plan or live device changed. Keep the requested
v5.9.2 version and advance only the unpublished tag and main to the correction.

No bug reported by user.

Commit message — `test: include the uninstaller in the isolated profile fixture`
