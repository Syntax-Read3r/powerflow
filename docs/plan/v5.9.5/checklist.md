# v5.9.5 | Terminal acceptance checklist

[Plan](implementation-plan.md) · [Investigation](implementation-notes.md) · [Results and captures](verification.md) · [Design previews](terminal-previews.md)

- [x] Trace local and managed route differences, reconcile all 37 display rows and illustrate synthetic readings.
- [x] Approve v5.9.5 separately and freeze the actual v5.9.4 inventory and public output contracts.

## 1–2. Data and output boundaries

- [x] Capture old human and machine outputs independently for the same synthetic local and managed fixtures. Record operation, query count, raw unit, presence, state, stream and exit behaviour.
- [x] Verify the four reference readings, equivalent KiB and byte fixtures, independently reported availability, reserved space, measured zero, absent fields, partial reads and mixed valid/invalid records.
- [x] Verify negative, zero, nonnumeric, overflowing and contradictory totals. Test B through PiB, unit boundaries, rounding, less than 0.01%, zero use, locale and exact JSON bytes.
- [x] Cover disabled, inactive, offline, unknown, permission denied, missing, partial and empty results. No fabricated activity, uptime, health, idle CPU, guest count or availability.
- [x] Keep root, VM storage, physical pool, resource pool and guest allocation separate. No capacity aggregation or guessed sharing. Preserve the managed image filter, state evidence and local extras.
- [x] Compare structured keys, types, shape, nullability, values, legacy display properties, errors and output modes. No decoration, prompt, extra host query or dependency installation.

## 3–4. Shared layout and first views

- [x] Compare before and after at 40, 60, 80 and 120 cells on Windows and Linux. Exercise simulated light and dark palettes, UTF-8, plain text, missing icons, dumb terminal, `NO_COLOR`, redirected output and unavailable width.
- [ ] Confirm actual font rendering and contrast on a physical terminal with both themes.
- [x] Test wide glyphs, combining marks, long labels and identifiers, hostile control sequences and identical visible prefixes. No split status, clipped target, missing units, merged fields, broken branches or colour-only meaning.
- [x] Verify bare `pmx`, `pmx status`, `pmx node`, `pmx node status`, `pmx storage`, `pmx storage list`, `pmx pools`, `pmx guests` and supported details. Keep full version and kernel, CPU count, load, uptime and quorum.
- [ ] Ask a first-time reader to identify memory used, root used, each total, actual available space and the VM storage route. Record misunderstood labels and repeat after changes. No external reader participated in this run.

## 5. Proxmox compatibility

- [x] Compare `pmx list`, `pmx vm list`, `pmx pool`, `pmx tree`, disk and network views. Check template separation, empty pools, incomplete branches, totals, guides, no VMID ranges and no change to clone or disk planning.
- [x] Exercise `pmx console --check` with current, pending-only, modified, removed, mixed, missing and unknown sockets. Preserve guest and socket counts, streaming, guidance and the unverified login distinction. No connection or mutation from display.
- [x] Verify keyboard selection, Escape, no match, invalid input, retry, help and native handoff via mocks. Keep a single complete `pmx help`. Capture query counts on narrow and wide renders.

## 6. Remaining families and delivery

- [x] Add fixture coverage under `tests/storage/storage-behaviour.ps1`, `tests/storage/volume-contracts.ps1`, `tests/network/public-output.ps1`, `tests/containers/behaviour.ps1`, `tests/core/whats-new.ps1` and proposed `tests/core/terminal-layout.ps1`. Include health rows, help and inert native previews.
- [x] Check folder sizing once, capacity thresholds, privacy filtering, `srv list` without authentication, container identity, prompts and interactive streams. Keep existing YubiKey help and hardware independence.
- [x] Test first and second interactive launches, redirect, offline replay, skipped versions and failed rendering before notice consumption. No duplicated banners or examples executed.
- [x] Run `tests/proxmox/run.ps1`, `tests/storage/run.ps1`, `tests/network/run.ps1`, `tests/containers/run.ps1`, `tests/core/run.ps1`, `tests/flags/run.ps1`, `tests/yubikey/run.ps1` and `tests/gates.ps1` on appropriate isolated Windows and Linux hosts. Include direct dependencies touched by common imports. Run `tests/linux/storage-report.ps1` on Linux.
- [x] Record sanitised before/after captures, fixture results, reader study status, pass/fail/skip counts and remaining manual checks. Verify documentation, shared view rules, changelog, catalogue and version decision. Release only on explicit instruction. Reconcile `config/PowerFlow.settings.ps1`, `components/core/releases.json` and `tests/core/fixtures/public-routes.json` against the approved target and actual previous release.

## Publication

- [x] Owner approved publication on 26 December 2026. Isolate this patch from the folder feature and planning reorganisation.
- [ ] Confirm the published tag, workflow, release notes, asset hashes and installation from the public downloads.
