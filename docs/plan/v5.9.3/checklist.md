# v5.9.3 | Safety acceptance checklist

[Plan](implementation-plan.md) · [Investigation](implementation-notes.md) · [Verification](verification.md)

- [x] Cross-check 16 findings in eight groups and distinguish simulated failures from filesystem verification.
- [x] Obtain v5.9.3 implementation approval and refresh working-tree evidence.

The owner approved implementation on 26 December 2026. [Verification](verification.md) records the evidence and the limits of each test. Open items include partial coverage and checks that require a separate environment.

## 1. Regression baseline

- [x] Record both failing handler tests first using disposable originals of equal length and different bytes. Record the same tests passing after the fix. Keep both under `tests/files/run.ps1`.
- [x] Guard the fixture root, deletion scope, external calls and captured output. Exercise primary and legacy names, direct handlers and Windows bindings.

## 2. Files and clipboard

- [x] Inject denied access, locks, full disk, interruption, short/corrupt transfer, changed source, target or parent, failed verification and failed rollback. Verify bytes, type checks, residual staging, recovery instructions and no false success. Disk-full and interruption tests use injected errors.
- [ ] Cover missing source, same file by absolute/relative spelling and link, case-only names, links and junctions, unsupported volumes, file/directory collision, trailing separators, multiple sources, same-volume and cross-volume moves. A Linux cross-volume move passed. Windows cross-volume, junction and extended metadata checks remain open.
- [x] Test literal paths and explicit multiple inputs, spaces, brackets, Unicode, leading hyphens, `--`, `-f`, `-n`, `-v`, auto-copy, conflicting manual name, rejected traversal, cancellation and no results. Verify the exact selected file even when a prefix also exists. Assert that unknown options and conflicting force/interactive intent never dispatch. Verify `--detailed` after `--` is a filename.
- [x] Verify held move retry, successful clear, explicit cancel, direct and picked rename, chmod and unchanged Linux native tools. Permission changes were simulated.
- [ ] Exercise Windows and Linux clipboard success, missing utility, nonzero exit, access failure, empty or multiline input and malformed markers. Verify every caller, WSL handoff and stream shape. No real clipboard in automation.

## 3. Generated projects

- [x] Validate Compose, example environment, CI and generated source with synthetic sentinels. Confirm placeholder syntax, local ignores, no tracked values or leaks, existing-file preservation and safe failure before tool use.
- [x] Document conditional remediation separately. No publication of credentials or unsupported claim of exposure.

## 4. Installation ownership

- [ ] Compare both uninstall previews, Linux launcher and recovery reset. Check missing, malformed, legacy, forged, out-of-root, symlinked and stale inventory with zero unsafe actions.
- [x] Preserve nested user files, edited settings, profile backups, previous tools, private data and unowned directories. Verify explicit purge, keep-dependencies, separate Scoop consent, optional font and `-NoDeps` rules.
- [ ] Test concurrent attempts, staged replacement, failed restore, interrupted upgrades and uninstall, restart, retry, rollback and verified final state in disposable homes. Never change the running user's installation.

## 5. Verified release

- [ ] Test version drift, wrong asset, digest absent or mismatched, archive layout, malicious entries, incomplete catalogue, offline startup, cancelled approval, skipped versions, concurrent replacement and failures on both sides of publish. Assert no unverified code runs and no second source is fetched.
- [x] Verify `pfw -u`, `powerflow --update`, `powerflow-update`, explicit yes, explicit false, refusal, redirects, first interactive consumption, normal second start and `pfw new` offline. Restore the prior receipt on failure.
- [x] Inspect the proposed bundle and bootstrap scripts locally. Exclude private planning input, machine data and credentials.

## 6. Git and delivery

- [x] In local disposable repositories test ignored and untracked files, dirty index, modified lockfiles, nested repositories, changed preview, no remote, failed native steps and refused scope. No actual remote fetch, package install or release.
- [x] Verify main-only, master-only, ambiguous or missing branch, failed checkout, picker cancel, copy failure, hash-only behaviour, help and legacy discovery.
- [x] Run `pwsh -NoProfile -File` against `tests/files/run.ps1`, `tests/core/run.ps1`, `tests/git/run.ps1`, `tests/github/run.ps1`, `tests/navigation/run.ps1`, `tests/storage/run.ps1`, `tests/flags/run.ps1`, `tests/safety/run.ps1` and `tests/gates.ps1` in isolated Windows and Linux environments. Use `tests/linux/coreutil-resolution.ps1` and `tests/linux/github-release-download.ps1` where applicable.
- [x] On Windows verify `tests/windows/run.ps1`, including `install-settings-preserved.ps1`, `install-prerequisite-roundtrip.ps1`, `uninstall-scoop-safety.ps1`, `scoop-root-resolution.ps1` and `font-prerequisite.ps1`. Confirm actual coverage of each file.
- [x] Record per-platform pass, failure, skipped and untested cases, including workflow-only gates and native filesystem limitations. Recheck help, docs, catalogue, changelog, imports and version policy. See [the test record](verification.md).

## Remaining acceptance

- [ ] Verify Windows cross-volume behaviour, junctions and unusual permissions on disposable test media. Confirm Windows and Linux terminal clipboard behaviour and interactive prompts in a real display session.
- [ ] Review crash recovery on an expendable installation and check release service metadata during an authorised release. Check the generated CI workflow in an isolated project with disposable credentials.
- [x] Obtain separate instructions to publish v5.9.3 on 26 December 2026.
- [ ] Verify publication, assets and the clean installation path.
- [ ] Obtain separate approval before starting v5.9.4.
