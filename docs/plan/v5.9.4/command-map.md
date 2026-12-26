# v5.9.4 | Proposed discovery and compatibility map

[Plan](implementation-plan.md) · [Evidence](implementation-notes.md) · [Verification](checklist.md)

**Decision for v5.9.4** · [See the verification record](verification.md). Existing spellings remain available. No `files`, `tab`, `here copy`, `here open`, `pc` or `pfw edit` dispatcher ships in this patch. Use `cf` with one file and `pf` with an optional destination. For direct copies use the existing PowerShell `Copy-Item -LiteralPath` command. The historical proposals below are retained for a future scope decision.

These are **design examples**. Only the “Current” column describes existing spellings. Keep working spellings callable for at least one documented transition release and until any removal receives separate review. Approval to consolidate does not approve removal. Retain commands in search, command completion and the relevant full help page. Use one primary entry per task, show former names beside the destination and keep platform labels. Never advertise an unavailable binding. Help and completion must have no execution side effects.

Each row needs a data-driven case in proposed `tests/core/command-compatibility.ps1` checking original spelling, route, arguments, default, help, search, completion, error name, outcome and platform. The final column gives additional domain checks under `tests/`. Exercise examples through mocks. Never schedule, rename, push, publish, delete or open a live session to demonstrate a mapping.

## Files and navigation

Teach copy and paste first. Introduce `files` only if the full set replaces multiple featured rows, the name is free, the safe handlers pass and new features are authorised under the release policy. Otherwise retain the existing commands and group the help.

| Current | Proposed destination and example | Retained behaviour and domain checks |
| --- | --- | --- |
| `cf`, `copy-file` | `files copy 'one file.txt'` or `files copy a.txt b.txt` | One source writes a path for paste. Two paths copy directly without reading or changing clipboard or held state. Legacy wrapper keeps its one-path binding. `files/clipboard-results.ps1`, `files/replacement.ps1` |
| `pf`, `paste-file` | `files paste [destination]`, e.g. `files paste .` | Original name goes through shared flags. Preserve default directory, conflict prompts and force policy. `files/silent-failure.ps1`, `files/command-names.ps1` |
| `mvf`, Windows `mv` | `files cut a.txt` or `files move a.txt b.txt` | Zero arguments still show legacy status. One holds a move, multiple actually move. Keep GNU options, unambiguous space handling and original diagnostics. `files/gnu-args.ps1` |
| `mv-t`, `mv-c` | `files put`, `files cancel` | Put into current folder. Cancel releases only the pending move. Visually distinguish held file from clipboard. Test missing or changed source and retry in `files/replacement.ps1`. |
| `rn` | `files rename 'one file.txt'` | Keep direct and picker paths, explicit mode and `--chmod` binding. `files/command-names.ps1` and `files/replacement.ps1` |
| `..`, `...`, `....`, `.....` | Same spellings, e.g. `... reports` | Depth 1–4 via one helper. Preserve root behaviour, relative target and fallback listing. `navigation/outcomes.ps1` |
| `back`, `cd-` | Keep both, e.g. `back` | Prove clean-session previous-location behaviour and no-history guidance. Preserve an existing compatible history source. `navigation/outcomes.ps1` |
| `here`, `copy-pwd`, `open-pwd`, `op` | `here`, conditional `here copy` and `here open` | Bare view retains summaries. Copy confirms success, open uses platform file manager. Respect an existing `op` app or alias. `navigation/outcomes.ps1` |
| `la`, `ll`, `ls` | One `ls` row, e.g. `ls -a` and `ls -lh --tree --depth 2` | Preserve injected presets, argument order, roots, recursion and tree flags. `files/gnu-args.ps1`, `linux/coreutil-resolution.ps1` |

## Terminal, management and system

| Current | Proposed destination and example | Retained behaviour and domain checks |
| --- | --- | --- |
| `open-nt`, `next-t`, `prev-t` | Conditional `tab new [shell]`, `tab next`, `tab prev` | Preserve default pwsh and directions. Mock Windows Terminal, Linux tmux, missing session and launch failure in proposed `shell/command-routing.ps1`. |
| `open-t`, `close-t` | Conditional `tab go 3`, `tab close 3` | Keep 1–9 bounds, refusal outside range and index-specific actions. Verify with fake adapter in `shell/command-routing.ps1`. |
| `close-ct`, `send-keys` | Separate `close-ct` and `send-keys 'text'` | First exits the calling shell. Second sends explicit keys. Never invoke either from help or tab fallback. Test in child process or mock. |
| `pwsh-exit` | Retain `pwsh-exit` | Linux launches Bash then exits PowerShell on return. Keep unavailable-Bash and Windows guidance. Distinguish tab closing and login configuration. `shell/command-routing.ps1` |
| `open-ubuntu`, `open-wsl-simple` | Shared Windows launcher, e.g. `open-wsl-simple -ProfileName 'Demo Linux'` | Keep parameter and default intent. Replace hard-coded profile GUID/version with configured or uniquely resolved profile. Refuse ambiguity. Check spaces, quotes, unsupported paths, clipboard and missing profiles. `shell/command-routing.ps1` |
| `pwsh-profile`, `pwsh-starship`, `pwsh-settings` | Conditional `pfw edit profile`, `pfw edit starship`, `pfw edit terminal`, also `powerflow edit` | One allowlisted lookup and editor. Terminal settings Windows-only. Keep missing-file guidance and `pwsh-config` as a separate OS configuration action. `core/pfw-routing.ps1` |
| `pfw`, `powerflow` and earlier management commands | Already grouped. Examples `pfw -u`, `powerflow --update`, `pfw version`, `pfw help`, `pfw reminders`, `pfw recovery`, `pfw new` | Preserve `powerflow-update`, `powerflow-version`, `pwsh-h` and prior management spellings, overview, search, consent and replay. `core/run.ps1` |
| `installed-apps`, `i-a`, `disk-big`, `d-b` | Already delegate from `storage apps` and `storage big 2gb-4gb` | Bare `storage apps` requests overview. Legacy bare invocation retains its browser. Keep band arguments, measure and overview switches, and all volume/folder routes. `storage/storage-behaviour.ps1` and `storage/volume-contracts.ps1` |
| `pc-whoami`, `pc-cap`, `pc-name`, `pc-hostname` | Conditional `pc status --system`, `pc cap 85`, `pc cap restore`, `pc name <name>` | Retain health sections, explicit limits, undo, OS checks, rename safeguards. Bare status never mutates. `linux/hostname-rename.ps1` and `safety/decisions-safety.ps1` |
| `shutdown`, `s` | Keep `shutdown cancel` and `s c` | One cancellation operation. Keep scheduling bounds 10–360 minutes and native resolution. Verify cancellation never schedules and invalid time never reaches adapter. `shell/command-routing.ps1` |

## Development

| Current | Proposed destination and example | Retained behaviour and domain checks |
| --- | --- | --- |
| `create-n` | `create-next` | Keep zero-argument wrapper and v5.9.3 generator protections. `core/project-templates.ps1` |
| `gh-l`, `gh-l-org` | `github`, `github org <org>` | Already delegate. Preserve argument injection, review and migration output. `github/repository-review.ps1` |
| `gh-l-status`, `gh-l-reset` | `github token status`, `github token reset` | Keep token privacy and reset consent. Mock both routes in `github/run.ps1`. |
| `git-sh`, `git-r`, `git-b` | `git-stash`, `git-remote`, `git-branch` | One help row for each respective action. Preserve interactive menus and current argument behaviour. `git/interactive-outcomes.ps1` |
| `git-log`, `git-st`, `git-pick` | `git-l`, `git-s`, `git-p` | Viewer, status and hash copy remain independent tasks. Keep `git-pick` discoverable. `git/interactive-outcomes.ps1` |
| `git-rl`, `git-release` | `release`, `release setup`, `release help` | Legacy `-h` / `--help` still invoke setup with consent. Canonical help is read-only. `git/release-command.ps1`, `git/release-setup.ps1` |
| `git-a`, `git-rba`, `git-bd`, `git-bd-force` | Keep each spelling, e.g. `git-a` | Share internal steps only. Preserve rollback, push, branch choice, force and remote prompts. Keep `git-f` / `git-next` searchable under v5.9.3 restrictions. `git/run.ps1` |

## Learning and shell compatibility

Group the following **22** existing teaching names under one learning section. The pairs below give the native lesson topic in the same order. Example for every entry is `<name> --lesson`. In `tests/shell/command-routing.ps1` and `tests/linux/coreutil-resolution.ps1` assert lesson-only mode makes zero action calls even when passed action arguments. In ordinary mode verify the original argument vector, lesson preference, missing application guidance, streams and exit status using stubs.

| Names retained | Native topics |
| --- | --- |
| `changemode`, `changeowner`, `changegroup` | `chmod`, `chown`, `chgrp` |
| `whoamifull`, `mygroups`, `lookupentry` | `id`, `groups`, `getent` |
| `findfile`, `findtext`, `removefile`, `archive` | `find`, `grep`, `rm`, `tar` |
| `makelink`, `fileinfo`, `firstlines`, `lastlines` | `ln`, `stat`, `head`, `tail` |
| `dirsize`, `diskfree`, `listdisks`, `listports` | `du`, `df`, `lsblk`, `ss` |
| `listprocs`, `stopproc`, `service`, `systemlogs` | `ps`, `kill`, `systemctl`, `journalctl` |

Keep `defaultmode --lesson` and `listfiles --lesson` on their special paths. Test umask and listing separately. Preserve `export DEMO=1`, `unset DEMO`, `source .env`, `alias demo='ls -a'`, `unalias demo`, `jobs`, `fg 1` and `bg 1` as current defaults. Defer an optional compatibility pack until user-defined collisions, session scope, quoting, job state and migration are demonstrated in isolated shells. Leave native Linux applications accessible.
