# PowerFlow v5.9.2 · Investigation before implementation

25 December 2026 · `main` at `ea89107` (v5.9.1) · Planning evidence only

## What the user needs

Someone upgrading today knows `powerflow-update`. On their next interactive
launch they should see the commands they just gained. Someone returning later
should be able to ask `pfw new` without a network connection. Installing,
checking, reading about a change and consenting to installation are distinct
actions.

The supplied Markdown brief contains an inline terminal preview. There is no
separate HTML application or preview file in the version directory. The owner
assigned v5.9.2 despite the unassigned heading and the usual minor-version
convention for features. The existing updater cannot learn new shortcuts until
the new profile loads. The v5.9.0 → v5.9.1 sample is a historical replay.

I read `CLAUDE.md`, `docs/instructions.md` section 5a and the flag convention in `ETHOS.md`.
The brief's original ethos path moved. The worktree already contains a planning
reorganisation and other changes, including comment edits in the updater,
flags, clipboard and help files. Keep those edits and both sets of supplied
briefs intact. The separate v5.10.0 folder is out of scope.

## Evidence from the existing commands

I ran the actual v5.9.1 routing, shared flags, version and help functions with
substitutes for answers, release discovery, downloads, snooze writes, temporary
files and the child installer. The mock advertised v5.9.2 and exited zero
without installing anything. Windows used PowerShell 7.6.10 with redirected
input. Linux used PowerShell 7.4.2 in a network-disabled Docker pseudo-terminal.
These observations measure current behaviour. They do not certify the proposed
changes.

| Probe | Observed result |
| --- | --- |
| `pfw`, `powerflow`, `pwsh-help pfw` | Neither public name resolved. The help lookup returned “Nothing called 'pfw'”. `pf` was a function registered under `paste-file`. |
| Manual `yes`, `y`, `no`, Enter and a typo | Only `y` invoked the child. A typo cancelled after one answer. Even redirected Windows input reached the prompt substitute. |
| `powerflow-update --yes` and `-Yes` | Both skipped the prompt and invoked the child once. |
| `--ye` or `--yes extra` | Both ran the child without prompting. `--yess` correctly failed before lookup. |
| Windows `-Yes:$false` | The parser emitted positional `"-Yes:"` and Boolean false. Array splatting bound the switch true and left false in the target's extra arguments. The simulated installer ran. `--yes=false` requested confirmation normally. |
| Linux startup `yes`, a typo or Enter | Each snoozed for one day. Choices 2 and 3 snoozed for one and seven days. |
| Linux startup choice 1 | Two release lookups, one child. The version confirmed by the user can change between those lookups. |
| Redirected startup | A lookup and one-day snooze without prompting. This can suppress the next interactive reminder. |
| Successful child exit without any file change | The updater announced v5.9.2 as installed despite having no proof of installation. |

I also streamed the tagged v5.9.1 tree into a disposable offline Linux container,
installed with `-Yes -NoDeps` into a temporary profile, disabled startup checks
there, reinstalled and loaded the profile with redirected input and output.
Both manifests listed 176 files at v5.9.1. All three disabled settings survived.
The profile still printed its welcome in automation, `pmx` reported 113 actions,
and the installed tree contained no release catalogue. The manifest recorded
version, platform, installation time, profile and root, backup, files and tool
ownership. It carried no previous version, last upgrade or unread notice.

No real installer was run against a user's profile. No real update lookup,
guest operation or publication took place. The v5.10.0 file hashes still
match the pre-v5.9.1 record.

## Where each behaviour belongs

- **Parsing.** `components/shared/flags.ps1` resolves unique prefixes, folds
  hyphens, collapses repeated named flags and forwards remaining positional
  tokens. Those conveniences are unsafe as proof of consent. Validate the raw
  update grammar at the public boundary before normalising known switches.
  Preserve the shared parser for other commands. Keep `--update` as an explicit
  compatibility spelling for the verb requested by the owner.
- **Update prompts.** `components/core/version.ps1` lines 58–129 and 152–220
  contain separate discovery and prompt paths. The startup default currently
  consumes every unknown answer, and manual confirmation accepts only one
  letter. The manual path equates a zero exit with success and promises a
  backup even on a reinstall. `components/core/recovery.ps1` option 8 is
  labelled “Check for updates” but invokes the installer-capable command.
- **Full installation.** The [July updater investigation](../../log/2026/July/17%20Fri/log-1.md)
  explains why a child process and dependency ownership matter. The latest
  published release is discovered by redirect with an API fallback. Both
  installer and source archive come from `main`. They can disagree with the
  selected release. `install.ps1` currently reads the manifest in several
  places, replaces the component and settings trees, preserves user settings
  and writes the new manifest at the end. It is the only shared point that
  can capture upgrades initiated by an older shell. The old parent can still
  print its own misleading line until that shell is replaced.
- **Installation state.** The loaded version, the installed version and the
  published version can all differ. The installer must record the actual
  transition. A stale shell should recommend a new shell when that version
  is already installed. Store pending and replay information separately from
  temporary reminder markers. A notice must survive a same-version reinstall.
- **Startup.** `Microsoft.PowerShell_profile.ps1` warns and continues on a
  missing component, runs three startup checks and always prints a welcome.
  Merely reaching the last line does not prove a healthy load. A startup
  update can replace files while the old profile is still running. That old
  session cannot own the new notice. Keep dot-sourcing at bootloader scope
  per the [documented PowerShell scope issue](../../solved-problems/powershell-dot-source-function-scope.md).
- **Help.** The manual chapter renderer prints names, aliases and synopses.
  Examples alone appear in the detail view. The fzf browser expands selected
  families and otherwise searches only the command name and synopsis. Extend
  all three views from one route list. Reuse the existing registration and
  completion approach. Keep the independent `pmx help` surface unchanged.
- **Presentation.** `components/core/dependencies.ps1` emits “Checking
  dependencies” even when nothing changes. `components/core/version.ps1`
  and the installer also print overlapping progress. Quiet redundant lines
  without hiding genuine work or errors. A genuine interactive SSH shell on
  a Proxmox host should see notices. An SSH command or automated session must
  not claim one.

## Decisions to carry into the plan

Teach `pfw update`. Keep the six equivalent update requests separate from the
explicit consent switch. Preserve explicit false values and reject malformed
or duplicated consent. Keep Enter on startup as “tomorrow”, clearly labelled,
and Enter at manual confirmation as decline. Use `pfw check` for the read-only
recovery choice. Include the suggested wrappers where they delegate safely.

Treat the first notice as a receipt for a verified installation. Keep its
contents offline, its claim exclusive and its examples inert. Show what is
known across missing history and link to the missing release notes. Present
a Linux-only host requirement honestly on Windows. Never infer that a release
was fixes-only from an empty list.
