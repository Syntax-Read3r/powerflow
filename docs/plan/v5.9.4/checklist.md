# v5.9.4 | Consolidation acceptance checklist

[Plan](implementation-plan.md) · [Notes](implementation-notes.md) · [Route decisions](command-map.md) · [Master](../README.md)

- [x] Reconcile 236 rows, verify duplicate adapter bodies and document every command group and workflow candidate.
- [x] Accept v5.9.3 safety evidence, approve v5.9.4 separately and settle the public-feature version decision before adding names.

[Local results, timing matrix and scope](verification.md) · Checked items refer to automated or isolated coverage. Hardware and live acceptance are tracked separately below. The approved patch retains existing routes and defers proposed public additions.

## 1. Public contract

- [x] Capture fresh and repeated Windows and Linux profiles, disabled optional checks, pre-existing aliases, functions and native applications. Compare actual invocation, registry, search, help and completion before and after.
- [x] Give each route in the map an expected destination, examples, defaults, original-name diagnostics, platform, result and domain test. Record any conditional route held back. Preserve old spellings through at least one documented transition release.
- [x] Verify `-x`, `--word`, documented legacy flags, `--`, quoting, spaces, hyphens, arrays, unknown options, cancellation and noninteractive refusal. No surprise execution from help or completion.
- [x] Keep Windows bindings and Linux native utility resolution. Keep `pf` paste distinct from `pfw`. Do not displace user-owned commands.

## 2. Adapter batches

- [x] Test management, container and SSH independently before combining. Compare signatures, isolation, repeated imports, parallel scopes, first boot, profile visibility, archive contents, update validation, native arguments and output streams.
- [x] Preserve first-boot packaging and privilege checks, disconnected behaviour, parser errors, private session boundaries, credential handling, native terminal input, cleanup and explicit mutation consent.
- [x] Record which of the 40 priority pairs were extracted or retained and why. Retain small stubs, differing contracts, nested definitions and test mocks unless independently justified.

## 3. Commands

- [x] Verify the clipboard marker, held moves, retry and cancellation, rename identity and v5.9.3 regression cases. Direct two-path copy remains a deferred proposal.
- [x] Check parent depths 1–4, previous location after normal navigation, missing history, deleted directory, `here` summary and existing separate folder commands, listings and storage folder drill-down.
- [x] Verify Windows Terminal and Linux tmux discovery, missing sessions, index bounds, shell exit, Bash handoff, explicit key input, WSL quoting and missing profiles. Check the three existing editor wrappers and unavailable files. The proposed management subcommands remain deferred.
- [x] Keep distinct storage defaults, health, CPU restore, hostname and shutdown guards. Check both cancellation spellings and scheduling limits through fakes.
- [x] Verify all Git and GitHub migrations, release help versus setup, project generation, 22 teaching forms, two specialist lessons and eight compatibility commands. Lesson-only paths make zero native action calls.

## 4. Shared decisions

- [x] Compare exact selected Git paths, failure order, rollback checks, force and independent remote deletion consent without contacting a remote.
- [x] Test a prior failed native exit followed by no command, empty output, stdout and stderr, exceptions, successful and unsuccessful native calls. Preserve payload and verdict separately.
- [x] Check bounded single and parallel probe outcomes, timeouts and private output. Verify `srv list` never authenticates and `srv <alias> info` remains explicit.
- [x] Cover malformed, missing, duplicate and Boolean agent values, inventory versus runtime, unknown and pending states. Keep CPU and memory bounds, locks, drift and readback independent.
- [x] Verify `pmx console`, `pmx guest`, `pmx guests`, `pmx vm list`, `pmx pool`, `pmx pools`, `pmx tree`, clone safeguards, `srv`, `yubi`, `dkr` and `pman`. Preserve complete `pmx help`.

## 5. Performance and delivery

- [x] Record ≥10 comparable runs per OS, state and condition with median and slowest prompt, first use and repeat. Keep samples local. Compare baseline, eager refactor and individual trials against the declared decision rule.
- [x] Verify private-state discovery, completion, key bindings, umask, repeated loading, notice recovery, redirected sessions and offline replay. Keep eager loading for inconclusive results.
- [x] Run each applicable `tests/<domain>/run.ps1` for core, files, navigation, shell, flags, storage, Git, GitHub, network, containers, Proxmox, safety, YubiKey and Windows. Run `tests/linux/coreutil-resolution.ps1`, `tests/linux/perms-features.ps1`, `tests/linux/hostname-rename.ps1` in appropriate isolated fixtures and `tests/gates.ps1` on both platforms. Distinguish failed, passed, skipped and untested checks.
- [x] Verify earlier release catalogue entries, update documentation, `config/PowerFlow.settings.ps1`, `components/core/releases.json` and the verified preceding-release baseline in `tests/core/fixtures/public-routes.json` at the agreed version, then hand the accepted command inventory and remaining deferrals to v5.9.5. Require separate approval for the next implementation and for publication.

## 6. Outstanding acceptance

- [ ] Inspect the interactive terminal, fzf, Windows Terminal and tmux sessions, clipboard and WSL with real local profiles. Verify enabled dependency checks and upgrade notices in the user's interactive environment.
- [ ] Confirm live behaviour separately where authorised. All network, infrastructure and privileged actions were isolated or simulated.
- [x] Obtain publication approval on 26 December 2026.
- [ ] Verify the tag workflow, published downloads and upgrade path.
