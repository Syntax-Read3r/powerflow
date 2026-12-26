# v5.9.3 verification · 26 December 2026

[Implementation plan](implementation-plan.md) · [Acceptance checklist](checklist.md) · [User guide](../../installation-safety.md)

The owner approved implementation and subsequently authorised the v5.9.3 release. All six phases have code and automated coverage. The changelog is dated for the release attempt. See the [release](https://github.com/Syntax-Read3r/powerflow/releases/tag/v5.9.3) for publication status.

## What failed before the fix

I ran the two original handlers in disposable directories before changing the product. Both fixtures used different six-byte files. I injected a failure after overwrite approval. Each command reported failure and left the source intact, but the approved destination was already gone.

| Handler | Before | After on Windows and Linux |
| --- | --- | --- |
| `Invoke-PFPasteFile` | `injected=True source=True originalDestination=False` | `injected=True source=True originalDestination=True` |
| `Invoke-GnuMove` | `injected=True source=True originalDestination=False` | `injected=True source=True originalDestination=True` |

The permanent tests in `tests/files/silent-failure.ps1` inject at publication and re-read both originals. The same suite exercises the public wrappers. A separate binding probe showed that the filename in `rn "my file.txt"` reached the permission parameter. Direct filenames now bind to the remaining positional arguments, and only an explicit permission option selects a mode.

## Results

Windows used PowerShell 7.6.10. Linux used Ubuntu 22.04 with PowerShell 7.4.2 and Git 2.34.1 in disposable Docker containers. Test containers had networking disabled and the checkout mounted read-only. Ubuntu tools were prepared separately. No operations targeted a live project, guest, clipboard or package manager installation.

| Check | Windows | Linux |
| --- | --- | --- |
| `tests/files/run.ps1` | Passed, including Windows `mv` and a locked target | Passed, including a real move between the temporary volume and `/dev/shm` |
| `tests/core/run.ps1` | 407 checks passed | 407 checks passed |
| `tests/git/run.ps1` | Passed | Passed |
| GitHub, navigation, storage and flags suites | Passed, including 124 GitHub and 126 flag assertions | Passed |
| `tests/safety/run.ps1` | 554 assertions passed | Passed |
| `tests/yubikey/run.ps1` | 208 simulated assertions passed | 209 simulated assertions passed |
| `tests/gates.ps1` | Eight local gates passed | All locally runnable gates passed |
| `tests/windows/run.ps1` | All five scripts passed | Windows only |
| Linux core utility resolution, storage report and GitHub release download fixtures | Linux only | Passed |
| Shell bootstrap | LF checkout rules checked | Both scripts passed `bash -n` and the workflow ShellCheck command. Complete and edited launcher scenarios passed. |

The five workflow checks skipped by the local gate runner passed separately with synthetic v5.9.3 inputs on Windows. These covered tag parsing, required files, settings, dated changelog and bootloader syntax. The PowerShell parser also reported zero errors across 308 files. Hosted CI was not run.

## Behaviour exercised

- **Transfers.** Tested collision approval and cancellation, numbered copy names, manual conflicts, invalid names, hard links, source and destination identity, staging failures, byte mismatch, rollback, blocked restoration after an intervening edit, source cleanup failure and recovery evidence. Tested multiple paths, a trailing separator, non-colliding directory moves, literal `--detailed`, conflicting flags and held move retry and cancellation. Additional Linux probes refused a linked parent, detected a parent swap and handled a case-only rename. Permission calls were simulated.
- **Clipboard and pickers.** Used fake backends to exercise read and write errors, malformed input, no-match, cancellation, prefix collisions, direct names, whitespace, Unicode and Windows terminal launchers. The suite checks that failed copies do not print a success banner.
- **Generated projects.** Inspected generated templates with synthetic markers and verified Git ignore rules in a disposable repository. Both Compose configurations refused blank database values and passed `docker compose config --quiet` with test values. The current Compose client warns about the legacy `version` field. The generated CI shell check rejected missing settings and accepted synthetic inputs. A Windows checkout exposed carriage returns in that shell step. Templates now use LF.
- **Installation.** Exercised valid and malformed records, path escape attempts, forged ownership, changed confirmation, custom settings through reinstall and removal, private nested files, original profile restoration, interrupted transactions, rollback and a concurrent edit during rollback. Windows exercised Scoop root resolution, font behaviour, separate Scoop confirmation, prerequisite detection under `-NoDeps` and settings preservation. The existing Scoop installation stayed in place.
- **Release selection.** Fake metadata and local ZIPs covered wrong tags, draft and prerelease records, duplicate or absent assets, invalid digests, mismatched size or content, unsafe paths, links, duplicates, missing files and invalid catalogue entries. Update routing, refusal, approval, redirected output, skipped versions, notice consumption and offline replay passed.
- **Packaged upgrade.** Executed the bundle workflow's PowerShell step with a temporary output path and version input. The 207-entry archive passed the verifier. From a clean v5.9.2 tag export, the real child installer upgraded an isolated Linux profile using the local archive in place of the download. All 188 installed files verified and the upgrade record identified v5.9.2. The reopened profile displayed `pfw new` and both legacy Git help pages. Removal passed. An explicit purge removed the three intended data files and retained an unrelated file.
- **Git.** Disposable repositories had no remotes. Tests exercised staged and unstaged edits, protected and explicitly selected ignored files and lockfiles, cancellation, changed previews, nested repositories and simulated npm failures. Mocked checkout and picker tests covered ambiguous main/master, failure, cancellation and hash-only copying.

## Boundaries and next checks

- The local ownership receipt detects inconsistent local records. It cannot authenticate an attacker-controlled profile. Automatic pre-schema migration is limited to v5.9.1 and v5.9.2. The full migration run used v5.9.2.
- The initial bootstrap and explicit local sources remain trust decisions. GitHub asset digests share the publisher's trust boundary. The local package test substituted download bytes. Real redirects, hosted metadata, signed-in downloads and publishing were outside this run.
- Use disposable Windows volumes to check cross-volume moves, junctions, inherited ACLs and alternate data streams. Exercise other Linux filesystems, network shares and implementations without `renameat2` before expanding supported cases. Hashing and staging very large files cost time and disk space.
- Fault injection covered interrupted and failed writes. A real power loss, hostile concurrent filesystem changes, permanent disk exhaustion and native package-manager rollback remain unproven. External package actions cannot be rolled back by the file journal.
- Test a physical clipboard, WSL and desktop dialogs, real terminal colours and keyboard interaction, and a generated project's CI in an isolated environment. No secrets, database, remote repository, live package install or release were needed for the local checks.
- Review the remaining [acceptance items](checklist.md) before proceeding to v5.9.4. The v5.9.1, v5.9.2 and shelved v5.10.0 plan files and the supplied planning archive retained their original contents and timestamps.
