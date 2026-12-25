# PowerFlow v5.9.2 · Short commands and What’s new

**Implementation complete and release approved** · 25 December 2026 · [Investigation and baseline](implementation-notes.md) · [Proposed terminal views](terminal-previews.md) · [Verification](verification.md)

## Goal

Give PowerFlow one safe update path and show the commands gained since the last upgrade, once at the next successful interactive launch and on demand offline.

## Scope and public behaviour

The owner assigned v5.9.2. Use the existing release process for version metadata
when authorised. Keep `pf` bound to `paste-file`. Both `pfw` and `powerflow`
share one handler and accept the same actions. Teach verbs first.

| Primary form | Behaviour |
| --- | --- |
| `pfw` | Display the loaded version, platform and four compact lines of useful commands, entirely offline. |
| `pfw update` | Also accept `pfw -u`, `pfw --update`, `powerflow update`, `powerflow -u` and `powerflow --update`. Retain `powerflow-update`. |
| `pfw new` | Replay the full last upgrade offline. With no upgrade history, identify the current release explicitly. |
| `pfw new 5.9.1` | Accept an optional leading `v`. Show just the selected release. Explain unknown versions. |
| `pfw check` | Discover the published version once. Report update available, current, development, offline or rate limited. Never prompt, install or change reminder preferences. |
| `pfw version`, `pfw -v` | Reuse `powerflow-version`. |
| `pfw help [topic]`, `pfw -h` | Reuse the existing manual and topic lookup. `pwsh-help pfw` shows the family reference. |
| `pfw status`, `pfw find` | Delegate to `Get-PowerFlowVersion` and `pwsh-h -a` with the usual manual fallback. |
| `pfw reminders`, `pfw recovery` | Open existing controls interactively. No automatic changes. Reject unattended use with a useful hint. |

No new third-party dependency, live installation, publication, settings migration,
guest action, YubiKey work or change to the independent `pmx help` page. Preserve
unrelated changes. No access to a guest, real credentials or a private register
is needed.

## Approved implementation

### 1. Define the command surface and consent boundary

- Add `components/core/powerflow.ps1` with one passive list of forms, descriptions
  and completions, a strict argument reader and one dispatcher. Load it from
  `Microsoft.PowerShell_profile.ps1` after the shared flag and outcome helpers.
  Preserve argument types, including Boolean false. Validate the entire request
  before discovery, prompting or invoking any delegate.
- Register one available primary name and its available alias next to the handler.
  Check for functions, aliases, cmdlets and executables before binding either.
  Recognise PowerFlow's own bindings on reload. If one spelling belongs to the
  user, retain it and offer the other. If both are occupied, retain the legacy
  commands and explain the conflict without printing a misleading shortcut.
- In `components/core/version.ps1` route the legacy command through the same
  update validation. Use `components/shared/flags.ps1` for canonical binding
  after raw validation. Keep other commands' abbreviation rules intact.
  Require an exact update action and at most one explicit consent option.
  Preserve `--yes`, legacy `-Yes`, explicit Boolean forms including
  `-Yes:$false` and `--yes=false`, and the existing shared education convention.
  Reject abbreviated consent, conflicting or repeated actions, bare consent,
  invalid values, extra operands and typos before side effects. No action flag
  grants consent by itself.
- Register completion for the available names using `Register-ArgumentCompleter`.
  Complete actions, allowed switches and local catalogue versions only.
  In `components/help/menu.ps1` include all six spellings and the legacy route
  in the manual, topic, browser search and detail views using the same list.
  Keep the registry in `components/help/registry.ps1` as the source of ownership.

### 2. Share discovery, prompts and verified installation

- Refactor `components/core/version.ps1` to resolve one target per request.
  Keep redirect-first discovery, API fallback, reminder schedule and rate-limit
  cooldown. Pass the displayed target from startup to the update routine.
  Compare loaded, installed and published versions separately. If the files
  already contain the requested update, advise opening a fresh shell.
- Manual input accepts trimmed `y`, `yes`, `n` and `no` without regard to case.
  Enter declines. Invalid input reprompts. EOF and cancellation stop safely.
  Startup accepts 1, `y` or `yes` to install, 2 or Enter for tomorrow, 3 for a
  week and 4 to turn off reminders. Label the default and reprompt on typos
  without writing a snooze. Keep manual decline independent of reminder state.
- Use one adapter-backed interactive-session test for automatic messages and
  prompts. Skip automated startup checks that would prompt, snooze or consume
  the notice. Explicit unattended updates require affirmative consent.
  Keep interactive SSH terminals eligible. Exclude remoting automation, CI,
  redirected streams, pipelines, noninteractive flags, scripts, command and
  encoded-command invocations even when a pseudo-terminal is allocated.
- Keep the full-tree child `pwsh -NoProfile` installation and `-Yes -NoDeps`.
  In `install.ps1` support an optional expected version from new parents. Check
  the staged settings before replacing files. Detect disagreement with the
  selected release and abort early when possible. On return require a successful
  child exit and independently verify the correct installation root, new
  manifest, installed settings and expected files. An unchanged installation,
  mismatched version, failed download or partial replacement needs an honest
  diagnostic and recovery route. Never claim an unverified version or automatic
  rollback. Use one short progress line, the old and actual target versions,
  a local title when available, and a new-shell instruction.
- Change the labelled check in `components/core/recovery.ps1` option 8 to the
  shared read-only check. Leave repair choices manual. In
  `components/core/dependencies.ps1` suppress redundant routine chatter and
  keep actionable diagnostics. Keep the PowerShell runtime updater distinct.

### 3. Capture the real transition and deliver a notice safely

- In `install.ps1` capture the existing manifest before replacement. Read the
  shipped version from staged settings as data. Read it again from the completed
  installation. Preserve backup, settings, dependency ownership, location
  fields and uninstall compatibility. Write verified metadata atomically after
  successful copying. Handle old manifests with no notice fields directly.
- Add `platform/common/powerflow-update.ps1` with matching loaders in
  `platform/windows/adapters/powerflow-update.ps1` and
  `platform/linux/adapters/powerflow-update.ps1`. Share the version and manifest
  readers with the standalone installer, including the scriptblock installation
  path where `$PSScriptRoot` is empty. Resolve helpers from the staged source
  before replacement. Keep process, terminal and storage operations in adapters.
- Store the last verified transition and a separately identified pending range
  as optional manifest data. Store a small acknowledgement under
  `Get-PowerFlowDataPath`, scoped to this installation, outside replaced folders.
  Use the same per-installation exclusive lock for transition changes and notice
  claims. Re-read state under the lock, validate the loaded version against disk,
  render, then atomically acknowledge only that notice. Release the lock in
  `finally`. A competing terminal skips the notice without blocking startup.
  Preserve the notice after a failed render. A hard crash after output and before
  acknowledgement can cause a repeat. Prefer that to losing the announcement.
- First install shows the ordinary welcome and allows current-release replay.
  Same-version reinstall preserves existing history and any unread notice.
  Consecutive forward upgrades merge the oldest unread baseline with the newest
  target. Replay retains the combined range. A rollback invalidates incompatible
  forward state. Missing, corrupt, unrelated or development metadata cannot
  create a fabricated upgrade. Keep ordinary startup usable with a clear
  explanation on explicit replay.
- At the end of `Microsoft.PowerShell_profile.ps1` replace the ordinary welcome
  only when rendering a pending notice. Track required component lookup and
  load failures explicitly without wrapping dot-sourcing in a function. Do not
  consume a notice in a stale shell, a failed load, a script or a redirected
  session. Prioritise an unread notice over a second automatic update prompt
  on that launch. Do not let a failed optional network check block offline replay.

### 4. Bundle release history and render commands people can use

- Add `components/core/releases.json` with a schema version, release versions,
  titles, explicit fixes-only entries, stable feature and route identifiers,
  platform, syntax, example, explanation, prerequisites, safety notes, help
  destination and retirement information. Backfill v5.9.0 VMID and tree changes,
  v5.9.1 console access and v5.9.2 shortcuts from verified public syntax.
  The installer already copies `components/` recursively. Assert packaging.
- Add `components/core/whats-new.ps1` for validated data, selection and display.
  Load after shared helpers and before `powerflow.ps1`. Read only bundled JSON
  and verified state. Strip control sequences and invisible formatting. Treat
  examples as inert text. No command execution, shell interpolation or lookup
  over the network. Build release links from the known project and safe versions.
- Use numeric version ordering over `old < release <= installed`. Newest first,
  hide retired routes, deduplicate canonical syntax while preserving distinct
  examples, then filter by platform. Show Linux console examples with the host
  requirement. On Windows explain the Linux host requirement and point to
  `pmx help` without presenting a local console as available. Keep known entries
  across partial coverage and label gaps. Missing data gets a notes link.
  Reserve the one-line fixes message for explicit fixes-only coverage.
- Group by feature and show at most six visible example lines automatically.
  Count omitted examples after filtering. Keep safety notes with displayed
  examples, even at the cutoff. Replay is uncapped. Use green success, cyan
  commands, existing accent headings, normal descriptions and muted hints.
  Wrap descriptions below intact command text in narrow terminals. Respect
  plain output, inherited colours and `NO_COLOR`. No pause, clearing or prompt.

### 5. Exercise the update and first-launch journeys

- Add `tests/core/run.ps1`, `tests/core/pfw-routing.ps1` and
  `tests/core/update-confirmation.ps1`. Exercise every spelling, collisions,
  reloads, completion, fallback help, exact consent, explicit false, cancelled
  and invalid answers, unattended use, lookup counts and failed verifications.
  Test the real shared flag binder and use fake downloads and child processes.
- Add `tests/core/upgrade-state.ps1` and `tests/core/whats-new.ps1`.
  Use disposable profile roots and cross-process tests for previous-version
  migration, full reinstall, original backups, preserved settings, tool ownership,
  pending merges, rollback, damaged state, failed profile loads, retries,
  parallel claims, interrupted writes, platform filtering, missing releases,
  deduplication, retirement, omitted counts, long commands and hostile text.
  Use a real pseudo-terminal as well as redirected and scripted sessions.
  Assert zero example execution and zero calls for discovery during replay.
- Verify a tagged v5.9.1 profile invoking its own legacy updater against a
  synthetic installer source in isolation, then launch the new profile twice.
  Run the relevant flag, settings, packaging, help and adapter checks on Windows
  and Linux. Preserve `pf`, the 113 PMX actions, the single reference and CLI
  compatibility. Use synthetic captures in `docs/plan/v5.9.2/verification.md`.
  Report unsupported runners and any real-host checks separately.

### 6. Keep future release data and documentation accurate

- Add `tests/core/release-catalogue.ps1` and an independent
  `tests/core/fixtures/public-routes.json` inventory. Check catalogue schema,
  example syntax, implemented names and nested routes against the live command
  catalogues, including `Get-PmxCommandInventory`. Compare additions with the
  prior release's route inventory. Require examples for new public forms.
  Check explicit fixes-only declarations against the route diff. For commands
  without a machine-readable subcommand list, require reviewed fixture updates.
- Wire the focused tests into `.github/workflows/release-validate.yml` and
  `.github/workflows/release-validate-linux.yml`. Check the tag's entry in
  release validation. Keep local development checks usable before a version bump.
  Add catalogue maintenance and an upgrade smoke test to `docs/release-checklist.md`.
- Update `README.md`, `COMPONENTS.md`, `IMPORT_ORDER.md`, `CHANGELOG.md`,
  `docs/plan/README.md` and the dated activity log. Document the legacy
  bootstrap command, first-load behaviour, replay, scope of checks, recovery and
  acknowledgement limits. Keep v5.9.2 unreleased until separate publication
  approval. Use the project version writer for metadata.

## Rollback

Revert only this feature's routing, imports, update and installer changes,
catalogue, tests and documentation. Restore the previous full installer and
profile together. Old readers ignore optional manifest fields. Leave existing
settings, backups, tools, reminder preferences and unrelated user data intact.
Ignore stale notice receipts. Rerun the legacy update, settings, help and
uninstall fixtures before declaring rollback complete.
