# v5.9.3 investigation | Protect files and installations

[Plan](implementation-plan.md) · [Acceptance](checklist.md) · [Verification](verification.md)

These notes record the pre-implementation investigation. See [verification](verification.md) for the later handler failures, fixes and test results.

## Evidence shared by all three plans

Reviewed the six handoff files in `PowerFlow-v5.9.3-v5.9.5-Planning.zip` from a temporary directory. The three drafts are proposals. The searchable HTML and `reference/functions.json` contain the same 1,762 rows in the same order across all ten common fields. I used the JSON for grouping. The repository instructions, solved-problem notes, release checklist, current plans and working files take precedence over a stale location in that index.

The supplied baseline is `294ae3d34e1f0a99b68fff28b15497a36bf2a4b5`. The checked-out `main`, local `origin/main` reference and published v5.9.2 tag point to `64ef9a9`. The intervening diff touches `tests/yubikey/profile.ps1` and a session log. The fixture now includes the uninstaller. No local tags or existing plan directories claimed v5.9.3–5.9.5 at review. These are planning assignments only. The v5.9.1 and v5.9.2 records stay closed and v5.10.0 stays shelved.

| Snapshot | PowerShell scripts | Parse errors | Product definitions / names | Test definitions | Differences from index |
| --- | ---: | ---: | ---: | ---: | --- |
| Audit commit | 296 | 0 | 1,293 / 1,096 | 469 | All spans and static call counts matched |
| v5.9.2 tag | 296 | 0 | 1,293 / 1,096 | 469 | Same spans, two rows differ in test calls to `Test-Path` |
| Working files | 296 | 0 | 1,294 / 1,097 | 469 | Seven unmatched spans in `components/system/storage.ps1` including new `Show-StorageChildren`. 24 rows differ in call counts across `Assert-True`, `Format-StorageSize`, `storage` and `Test-Path` |

To repeat, parse the same script set from each tree with the PowerShell language parser, compare file, function, start and end line including conditional and nested definitions, then count literal command AST names separately in product and tests, excluding direct product self-calls. Compare non-nested adapters separately by name and body after newline normalisation. Dynamic invocation, aliases, script scope, completion, public callers and platform-specific loading require separate evidence. The supplied Linux session's 1,048 loaded definitions remain a reported observation. No fresh cross-platform load benchmark was performed.

| Disposition | Rows | Decision |
| --- | ---: | --- |
| Retain | 1,004 | Keep catalogue 1, container actions 26, deletion semantics 1, existing management 8, first boot 16, nested helpers 2, no clear merge 218, platform contracts 419, Proxmox 286, independent contexts 2, special lessons 2, specialist commands 4 and YubiKey 19. Test affected neighbours. |
| Test reference | 469 | Preserve fixtures and intentional mocks. Count no mock as removable production duplication. |
| Safety | 16 | Eight groups below |
| Consolidation | 236 | Grouped decisions and command map in the v5.9.4 plan |
| Presentation | 37 | Six groups and field sources in the v5.9.5 plan |

The working tree already contains documentation moves, flags, help, tests and storage work. Preserve these in place and rebase the evidence before each approved version. Folder drill-down has its own publication status. A local implementation does not establish that it shipped. The repository assigns new compatible features a minor bump. New public families in particular require a version decision before release. No tags, numbers or release metadata change in this review.

## Safety findings

Evidence combines source inspection with isolated PowerShell 7 probes on Windows. The probes replaced file mutation, clipboard and management operations in memory. The handoff reports actual byte loss in disposable directories. My independent probe recorded the order of attempted operations and injected failures without performing deletion. Real filesystem recovery is still unverified.

| Audit group | Rows | Finding and disposition |
| --- | ---: | --- |
| Safe replacement | 2 | **Planned.** `components/files/clipboard.ps1` 131–180 removes the old target before copying. `components/files/operations.ps1` 290–356 can remove recursively before moving. Forced trials recorded remove → copy fault and remove → move fault. Both printed a failure and no success. Reporting the error leaves the lost destination unresolved. |
| Clipboard result | 5 | **Planned.** `copy-file` requires a path despite the picker text at `clipboard.ps1` 204–247. A simulated unavailable writer still yielded “Copied file”. Windows needs terminating error handling. Linux needs backend availability and immediate native exit checks on reads and writes. **Already handled** in the working tree, `pf` and `paste-file` pass their own names to the same argument parser. Retain both. |
| Names containing spaces | 1 | **Planned.** `components/files/rename.ps1` near 71 extracts a non-space token from decorated text. A real file sharing the prefix could be renamed instead. Its later forced move also needs a fresh collision check. Follow the existing opaque picker identity pattern. |
| Project generator | 1 | **Planned.** `components/projects/create-next.ps1` around 250–277, 1022–1136 and 1273–1318 emits environment, Compose and CI material with literal or interpolated credentials. Review `config/PowerFlow.settings.ps1` 18–21 and the preservation path together. Exposure of any real value is unestablished. No values belong in evidence. |
| One uninstall plan | 1 | **Planned.** `components/core/recovery.ps1` 112–182 and `uninstall.ps1` 44–225 have different scopes. Fallback removal without a manifest, loading code from manifest-derived paths, recursive removal and retiring recovery data after a failed restore all need guards. `install.ps1` 273–286 replaces directories. Existing tool ownership carry-forward and settings restoration are useful but insufficient for individual files. |
| Version accuracy | 1 | **Partly handled.** `components/core/version.ps1`, `platform/common/powerflow-update.ps1` and `install.ps1` check installed identity, version and upgrade state. `tests/core/update-confirmation.ps1` and `upgrade-state.ps1` preserve this work. **Planned.** The common adapter around 144 executes an installer fetched from main. The installer around 177–193 can fetch main again. The shell bootstrap also has a moving source. Post-install checks cannot establish which code ran. |
| Destructive shortcuts | 2 | **Planned.** `components/git/reset.ps1` 11–52 combines fetch, hard reset and clean including ignored files, or removes a lockfile and continues to package installation. A later command can hide an earlier failure. Preserve entry points with guarded migration and specific previews. |
| Git help drift | 3 | **Planned.** `components/git/branches.ps1` near 263 assumes main while describing main/master. `components/git/interactive.ps1` around 146 and 319 copies a selected hash. Distinguish the `git-pick` / `git-p` copy action from cherry-pick and the `git-l` viewer. |

## Additional risks and unresolved cases

- `tests/files/silent-failure.ps1` exercises cmdlet behaviour and source patterns. Length and a terminating exception alone cannot prove both originals survived. Test equal-length different bytes through the handlers. Check absolute paths joined to the working directory, self-copy naming, manual names escaping the folder, links, concurrent changes and half-finished cross-volume moves. `mv-t` near 729 is a separate move path. Cancellation and failure must preserve the correct held state.
- A separate dispatch probe replaced `Invoke-GnuMove` with a recorder. At `operations.ps1` 383–418, `mvf --unsupported fileA fileB` warned and still dispatched. `mvf -- --detailed fileB fileC` silently lost the first literal source. `mvf -fi fileA fileB` forwarded force without interactive intent. Guard ambiguous options before the first change. No file operation ran.
- Ten component write sites span `components/files/clipboard.ps1`, `components/navigation/directory.ps1`, `components/git/branches.ps1`, `components/git/interactive.ps1`, `components/git/release.ps1`, `components/github/browser.ps1` and `components/system/apps.ps1`. Check Windows integration separately. A new Boolean on the success stream would change callers. Keep the adapter contract quiet and propagate an explicit failure.
- Review recovery option 5 separately from uninstall. Protect modified files, user backups and private state even during a reset. Legacy manifests may lack per-file ownership. Prefer a verified historic file list or a repair preview with no deletion. Decide supported filesystem guarantees from actual tests before permitting replacement on that volume.
- The release workflow creates a versioned package. Verify that the selected asset has trustworthy, independently retrieved digest metadata and a complete bootstrap path. A manifest read from the downloaded package cannot establish the package's own provenance. If verification is unavailable, the existing installation must still work offline. The bundle workflow includes the docs tree. Keep the supplied ZIP and any raw private evidence out of commits and distribution inputs.
- Earlier generated projects require private owner-led assessment if real values may have been used. Any inventory outside this repository, rotation or cleanup needs separate authorisation. No live credentials, previous projects, installs, repository resets or infrastructure were exercised.
