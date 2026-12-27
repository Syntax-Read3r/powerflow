# Release Checklist

**Work through this top to bottom before every `release`. Every item on this list exists
because skipping it shipped (or nearly shipped) a real failure — the incident is named so
nobody relitigates the item.**

Apply the owner's testing scope: validate the changed work and its direct dependencies;
do not run every suite or investigate unrelated failures unless explicitly requested.
The behavior checks below apply to the features affected by the release.

---

## 1 · Code gates (run these, don't trust memory)

- [ ] For each changed action or option, verify both discoverability and results.
  Compare dispatch, offline help, available aliases, finder previews, completion
  and independent route fixtures. Record a first reader's understanding of a
  normal and an exceptional result in plain and styled output. Verify prompts,
  cancellation, privacy, query counts, JSON, pipeline types and native streams.
- [ ] Match the version in `config/PowerFlow.settings.ps1` to the standalone
  installer pins in `install.ps1`, `install.sh` and `install-gui.sh`. Exercise
  the archive step locally. Verify both platform adapters and `docs/git-rl`
  are present and the planning input and session logs are absent. Check the
  release assets have SHA-256 digests before directing users to upgrade.
- [ ] Update `components/core/releases.json` alongside the changelog. Set the
  release version, immediate predecessor, title and feature rows. Include
  canonical syntax, runnable synthetic examples, prerequisites, safety,
  platform and help. Keep earlier records. Retire obsolete forms by adding
  `featureId.commandId` to `retired`. A maintenance release with no new
  commands can set `"fixesOnly": true` and `"features": []`.
- [ ] Roll `tests/core/fixtures/public-routes.json` forward using the **previous
  release** as the baseline. Record registered names, PMX inventory IDs and
  canonical shortcut syntax. List new routes without a machine-readable
  inventory in `reviewedAdditions` after reviewing the command changes.
  Run `pwsh -NoProfile -NonInteractive -File tests/core/run.ps1` on both
  platforms. Tagged builds require a matching release entry. Exercise one
  upgrade in a disposable profile. Confirm scripts leave the notice pending,
  one interactive launch shows it, the next shows the welcome and `pfw new`
  still works offline.

- [ ] Run `pwsh -NoProfile -NonInteractive -File tests/gates.ps1` without a filter.
  Check the cancellation and fzf rule as well as adapter parity. Validate the
  skipped tag and file checks with the candidate version and workflow paths.

- [ ] **Architecture gate** — the exact CI regex, locally:
  ```powershell
  $forbidden = 'Set-Clipboard|Get-Clipboard|explorer\.exe|\bscoop\b|Start-Process "wt"|WindowsPrincipal|shutdown\.exe|SetEnvironmentVariable|System\.Windows\.Forms|winget|\bpowercfg\b|Get-CimInstance|Get-WinEvent|\$env:(TEMP|USERPROFILE|LOCALAPPDATA|APPDATA|SystemRoot)'
  Get-ChildItem components -Recurse -Filter *.ps1 | Where-Object Name -ne 'create-next.ps1' |
      Select-String -Pattern $forbidden | Where-Object { $_.Line -notmatch '^\s*#' }
  ```
  *Incident: the gate caught bash-compat.ps1 calling `SetEnvironmentVariable` before it shipped.*

- [ ] **Every `.ps1` parses** (Windows pwsh AND Linux pwsh — CI parses on Linux):
  ```powershell
  Get-ChildItem -Recurse -Filter *.ps1 | ForEach-Object {
      $e=$null; [Management.Automation.Language.Parser]::ParseFile($_.FullName,[ref]$null,[ref]$e)|Out-Null
      if($e){ "$($_.Name): $($e[0].Message)" } }
  ```
  *Incident: `$(?:` inside a double-quoted string parsed as a subexpression and killed a whole file.*

- [ ] **Adapter parity** — every contract function exists on BOTH platforms. **Nothing to
  update by hand:** the gate is derived, computing the contract as the set of adapter-defined
  functions that `components/` actually calls. It also fails on a Verb-Noun call that resolves
  nowhere. Run it locally:
  ```powershell
  pwsh -File tests/gates.ps1 -Filter Adapter
  ```
  *Incident (resolved): this used to be a hardcoded ~120-name regex, and it drifted — two
  container functions shipped uncovered because a human had to remember to add them. This very
  checklist item warned that the list was not automatic, which is exactly why the gate was
  rewritten to derive it: a rule that depends on remembering is a rule that eventually fails.*

- [ ] **New command shadows nothing on Linux** — `rm/mv/cp/cat/mkdir/touch/rmdir/which/grep`
  must resolve to `Application`, and any new function wrapping a real command name is wrong
  by default:
  *Incident: a wrapped `grep` would have made `cat f | grep x` hang — a function does not forward stdin.*

## 2 · Behaviour verification (real machines, not assertions about code)

- [ ] **Windows**: profile loads under `pwsh -NoProfile`; every new command resolves; the
  new feature exercised for real.
- [ ] **Linux (Docker)**: install from the working tree → profile loads → new feature
  exercised → degradation paths honest → **uninstall leaves nothing and keeps pre-existing
  tools**.
  *Incident: reinstall+uninstall left a dead profile; a re-install disowned every dependency. Both found only by running the sequence.*
- [ ] **Anything that prompts**: run it with **stdin redirected** (`</dev/null`). No
  `Read-Host`/`read` may hang or mis-answer in a pipe.
  *Incident: `curl | bash` upgrades could never succeed — Read-Host read EOF and cancelled; the login-shell `read` made a SUCCESSFUL install exit 1.*
- [ ] **The Windows one-liner** (`irm … | iex`): run `install.ps1` as an iex-equivalent
  scriptblock — `& ([scriptblock]::Create((Get-Content install.ps1 -Raw))) -Yes -NoDeps`
  with `$PROFILE` redirected to a sandbox. Under `iex` there is **no script file**, so
  `$PSScriptRoot` is empty — any unguarded `Join-Path $PSScriptRoot …` kills the install.
  *Incident: v3.5.0's published install.ps1 died on exactly that, right after printing the install location. The documented Windows install had never been exercised in its piped form.*
- [ ] **Anything that changes state**: verify by reading the state back, and verify the
  undo path restores it.
  *Incident: `touch` truncated existing files to zero bytes; a "temporary" CPU cap was left behind with no record.*

## 3 · Docs that ship with the release

- [ ] **Help registry** — every new user-facing command has a `Register-PFCommand` beside
  its definition (CLAUDE.md's Help Registration Rule). The CI gate enforces it; run it
  locally rather than discovering in the release run.
  *Incident: the old hand-drawn menu let 4 commands vanish and one row go false.*
- [ ] **`COMPONENTS.md`** — new files, new functions, Platform column, footnotes for any
  non-obvious design decision.
- [ ] **`README.md`** — feature list AND command tables. Check specifically that no
  existing row has become **false** (not just incomplete).
  *Incident: README documented `ls -t` as "tree view" for a full version after 3.3.0 made `-t` GNU time-sort.*
- [ ] **`CHANGELOG.md`** — new section complete; **no stale `Unreleased` headers on
  versions that shipped**; date the section.
  *Incident: 3.3.2 sat as "Unreleased" for three days — which is how its failed release went unnoticed.*
- [ ] **Session log** under `docs/log/YYYY/Month/DD Day/log-N.md`.
- [ ] **Plan doc** (if the release implements one) — confirm it is assigned to
  `docs/plan/vX.Y.Z/`, update its status and record deviations and verification.
  Update `docs/plan/README.md` and retain the version folder after publication.

## 4 · The cut itself

- [ ] **No private data in the diff or the description.** Grep the staged changes AND the
  release description for real IPs, usernames, hostnames, and paths that identify a
  machine. Example text uses placeholders (`you@192.168.1.50`) — a doc example never
  needs a real address to teach.
  ```powershell
  git diff --cached | Select-String -Pattern '\b\d{1,3}(\.\d{1,3}){3}\b' | Where-Object { $_ -notmatch '127\.0\.0\.1|192\.168\.1\.50|192\.0\.2\.|0\.0\.0\.0' }
  ```
  *Incident: v3.5.0's examples, CHANGELOG, README and commit message all carried the author's real username + server address. Scrubbing the tree and release bodies afterwards is easy; a pushed commit message is forever without a history rewrite.*

- [ ] **`git status` is clean** of everything that belongs in the release — `release`
  commits the tree, and the tag points wherever HEAD is.
  *Incident: the first v3.3.0 tag was cut before half the work was committed. It pointed at the file-destroying `touch`. The failing CI was the only thing that stopped it shipping.*
- [ ] Run `release` with a description (it becomes the commit message; the GitHub release
  body comes from CHANGELOG automatically).

## 5 · After the tag — the release is not done until this passes

- [ ] **Watch the run to completion**: `gh run watch $(gh run list --limit 1 --json databaseId --jq '.[0].databaseId') --exit-status`
- [ ] **Confirm the release is actually published with assets**:
  ```bash
  gh release view vX.Y.Z --json assets --jq '.assets[].name'
  ```
  *Incident — twice: v3.2.0 and v3.3.2 both failed CI silently and sat unpublished (3.3.2 for three days). A green tag push is not a release.*
- [ ] **If a leg failed**: read the actual step output before changing anything — two of
  this project's CI failures were the *test's* bug (the lockout test moved one of two
  pwsh installs) and one was transient infrastructure (anonymous API 403). `gh run rerun
  <id> --failed` is the right first move for a transient.
- [ ] **Post-release smoke** (clean container, the real user path):
  ```bash
  curl -fsSL https://github.com/Syntax-Read3r/powerflow/releases/latest/download/install.sh | bash -s -- --yes
  ```
