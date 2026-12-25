# PowerFlow v5.9.2 verification

25 December 2026 · [PowerFlow v5.9.2](https://github.com/Syntax-Read3r/powerflow/releases/tag/v5.9.2) · [Plan](implementation-plan.md) · [Baseline](implementation-notes.md)

## Results

Windows ran PowerShell 7.6.10. Linux ran PowerShell 7.4.2 in temporary containers
with networking disabled. The tests used disposable installations and synthetic
release responses. No published release, user installation, VM or guest changed.

| Check | Windows | Linux |
| --- | --- | --- |
| `tests/core/run.ps1` including simulated tag v5.9.2 | 318 passed | 318 passed |
| `tests/gates.ps1` | 8 passed, 5 GitHub-only skipped | 8 passed, 5 GitHub-only skipped |
| `tests/flags/run.ps1` | 126 passed | 126 passed |
| `tests/windows/install-settings-preserved.ps1` | Passed | Passed |
| `tests/windows/install-prerequisite-roundtrip.ps1` | Installed and uninstalled in a sandbox, Scoop retained | Windows only |
| `tests/proxmox/help-surface.ps1` | 113 actions, single reference | 113 actions, single reference |
| `tests/proxmox/guest-packaging.ps1` | Installed tree, reload and collisions passed | Installed tree, reload and collisions passed |
| Interactive first load and second load | Temporary profile in a Windows pseudo-terminal | Tagged legacy installation in a Linux pseudo-terminal |

The core suite covers manual and startup defaults, response retries, every
update spelling, explicit false, conflicting flags, unattended use, offline and
rate-limited discovery, version disagreement, stale shells, unchanged and
partial installations, help, completion, collision handling and `pf`.
A staged version mismatch left the original manifest and settings intact.
The installer kept the original profile backup and managed tool ownership.

Three independent PowerShell processes synchronised before calling the notice
handler with the interactive predicate simulated. Exactly one printed the
notice. A busy lock, failed render or failed receipt left it unread. Consecutive
upgrades before acknowledgement merged the earliest baseline. The suite also
checked reinstall, rollback, development builds, corrupt data, control
characters, duplicates, retired routes, fixes-only releases and incomplete
history. Offline replay executed no example and requested no release lookup.

## Terminal journeys

The Linux test installed the source from tag v5.9.1. Its original
`powerflow-update -Yes` used a local replacement for the download and
launched the new installer in a child shell. The installed manifest recorded
v5.9.1 → v5.9.2. A redirected session and a simulated failure in the help
component left the notice pending. A terminal harness exited immediately after
profile loading. The next successful launch printed the following.

```text
✓ PowerFlow v5.9.2  ·  What’s new

  Short commands and offline help
  pfw update      Install an update after confirmation
  pfw check       Check without installing
  pfw new         Replay your last upgrade
  pfw new 5.9.1   Read one release offline
  pfw version     Show the loaded version
  pfw help pfw    See all shortcuts
  Review the version before approving an update.
  5 more examples  ·  pfw new shows all 11
```

The next terminal printed `✅ PowerFlow v5.9.2 loaded (linux). Type pwsh-h for help`.
A second Linux fixture exercised the new `pfw update --yes` through a real
child process. Repeating the request in the old shell advised reopening it.
The local release title appeared once.

In Windows, a synthetic prior version in a temporary installation produced the
same first notice, then the ordinary Windows welcome. A manual `pfw -u` with
a synthetic target reprompted after `maybe` and cancelled on `No`. The test
also exposed a split `pmx help` hint at 80 columns. The final rendering puts
it on its own line. Tests check intact commands at narrow widths. Starship
reported that the test terminal used `TERM=dumb`. These checks covered plain
output and layout, with no visual certification of terminal colour themes.

## Post-publication checks

After publication, use a disposable v5.9.1 shell for the actual download.
Run `powerflow-update`, answer `y` and open a new shell. Check for one notice,
then open another shell and verify the ordinary welcome. Run the following.

```powershell
pfw
pfw check
pfw help pfw
pfw new
pfw new v5.9.1
powerflow -v
```

On Windows, historical console replay points to the owning Linux host.
On Linux it lists examples and the guest login warning. No console is opened.
Live GitHub delivery, hosted release workflows, interactive SSH and physical
terminal themes remain unverified. The legacy parent cannot enforce an expected
version. New parents check the staged release before copying. Manifest and
receipt replacement are atomic. The full tree is copied in place and can need
manual recovery after interruption. A crash after display but before receipt
creation can repeat the notice.

Maintain the route fixture and release data together using the
[release checklist](../../release-checklist.md). Families without a public
inventory still require a human review for new nested commands. The supplied
brief and all three v5.10.0 planning files retained their original SHA-256 hashes.
