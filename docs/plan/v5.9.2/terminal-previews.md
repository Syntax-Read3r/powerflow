# Proposed v5.9.2 terminal views

These are design examples for review. The [investigation](implementation-notes.md)
records what the current build actually printed. Use the existing terminal
palette with green success, cyan examples, yellow headings, inherited body text
and muted hints. The same words should remain readable with colour disabled.

## Quick orientation

```text
PowerFlow  ·  v5.9.2  ·  Linux
  pfw -u      Update              pfw new       What changed
  pfw check   Check for updates   pfw status    Installation details
  pfw -v      Version             pfw find      Search commands
  pfw -h      Manual              pfw recovery  Recovery options
```

At narrow widths keep each complete command together. Move the description to
the next line when necessary. Never truncate a command to fit a column.

## Manual update

A stock v5.9.1 shell starts with `powerflow-update` and its original prompt.
Use `y` there. These examples show the proposed updater after it is loaded.
The following v5.9.3 and v5.9.4 releases are fictional.

```text
❯ pfw update
PowerFlow v5.9.2 → v5.9.3  ·  Help improvements
Install now? [y/N]  maybe
Please enter y, yes, n or no. Enter cancels.
Install now? [y/N]  yes
Installing PowerFlow…
✓ PowerFlow v5.9.3 installed. Open a new shell to use it.
```

Show the title only if locally available. Enter or `no` returns to the prompt.
`pfw -u` requests the same confirmation. `pfw update --yes` supplies consent.
An unavailable release lookup on an explicit check gives a brief reason and a
retry command. A download mismatch before copying should look like this.

```text
Expected v5.9.3. The downloaded files report v5.9.4.
Installation stopped before replacing files. Run pfw check and review the release.
```

After a partial replacement, report what the manifest and installed files
actually show and point to recovery. Never promise that files are untouched
unless the installer stopped before writing.

## Interactive startup offer

```text
PowerFlow v5.9.2 → v5.9.3
  1  Install now  (y or yes)
  2  Remind me tomorrow  (default)
  3  Snooze for a week
  4  Turn off update reminders

Choose 1–4 [2]  typo
Please choose 1–4, y or yes. Enter means tomorrow.
Choose 1–4 [2]
```

No state changes until the user makes a valid choice. EOF stops the interaction
without snoozing. A startup installation leaves the new notice for the new shell.

## First launch after v5.9.1 → v5.9.2

```text
✓ PowerFlow v5.9.2  ·  What’s new

  Short commands and offline help
  pfw update       Install an update after confirmation
  pfw check        Check without installing
  pfw new          Replay your last upgrade
  pfw new 5.9.1    Read one release offline
  pfw version      Show the loaded version
  pfw help pfw     See all shortcuts

  5 more examples  ·  pfw new shows all 11
```

The proposed full list adds `pfw`, `pfw status`, `pfw find`, `pfw reminders`
and `pfw recovery`. Count example rows after filtering. Equivalent aliases
do not inflate the count. The notice replaces the welcome and leaves the prompt
ready for input. Reopening the profile returns to the ordinary welcome.

## Historical replay and skipped releases

For v5.9.0 → v5.9.1 on Linux or `pfw new v5.9.1`, show one feature.

```text
✓ PowerFlow v5.9.1  ·  What’s new

  Proxmox VM consoles  ·  Run as root on the VM’s host
  pmx console            Choose a running VM
  pmx console 102        Open by VM ID
  pmx console lab-web    Open by full name
  pmx console --check    Inspect sockets without connecting

  A socket does not verify guest login.
  Sign out of your own guest session, then press Ctrl+O.

  pfw new  Replay    ·    pmx help  All Proxmox commands
```

For v5.8.0 → v5.9.1 on Linux, keep those four console examples and safety
lines first, then spend the remaining two lines on the earlier release.
The shortened example below assumes three curated v5.9.0 rows, with
`pmx tree --explain` in the full replay. The displayed count comes from
catalogue data, never a fixed constant.

```text
  v5.9.0  ·  Private VMID register
  pmx id                 Browse your local register
  pmx id add             Plan an ID, guest or range

  1 more example  ·  pfw new shows all 7
```

For a Windows-only view of the console release, state that the new commands
run on the owning Proxmox host and point to `pmx help`. Do not classify it as
a fixes-only release.

## Fallbacks

A verified fixes-only update takes one line.

```text
✓ PowerFlow v5.9.3 loaded  ·  Fixes and improvements
```

A missing catalogue explains the gap and offers a link. If only some releases
are missing, retain the available examples and identify the incomplete range.

```text
✓ PowerFlow v5.9.2 loaded
  Command history is unavailable for this release.
  https://github.com/Syntax-Read3r/powerflow/releases/tag/v5.9.2
```
