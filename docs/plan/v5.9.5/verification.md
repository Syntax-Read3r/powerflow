# v5.9.5 verification · 26 December 2026

**Publication approved on 26 December 2026.** The published comparison is v5.9.4 at `c5efbd7`. This is a maintenance patch. The public command inventory stays at the v5.9.4 baseline. The settings, bootstrap pins and offline catalogue target v5.9.5. The changelog is dated 26 December 2026.

[Before implementation](execution-notes.md) · [Acceptance](checklist.md) · [Reference](terminal-previews.md) · [Reading the output](../../terminal-views.md)

## What changed on screen

I ran the original and revised managed views with the [same synthetic responses](../../../tests/proxmox/fixtures/resource-readings.json). In the partial response only the available bytes were known for image-c. Its explicit inactive state takes precedence over the former fallback. The old arithmetic also filled in 60 GiB for image-d without a measurement.

```text
v5.9.4
  Memory        0 B of 8 GiB
  Root disk     12 GiB of 64 GiB
  STORAGE            TYPE               USED   AVAILABLE       TOTAL  STATE
  image-c            dir                 0 B         0 B         0 B  active
  image-d            dir              40 GiB      60 GiB     100 GiB  active

v5.9.5
  Resource      Used  Available   Total   % used
  Memory     Unknown    Unknown   8 GiB  Unknown
  Root disk   12 GiB     48 GiB  64 GiB    18.8%
  Memory  Free  2 GiB

  Storage ID  Type  State          Used  Available       Total   % used
  image-c     dir   inactive    Unknown        0 B     Unknown  Unknown
  image-d     dir   Unknown   40.00 GiB    Unknown  100.00 GiB    40.0%
```

The first row has 2 GiB **free**. The source did not say how much was available or used. The 48 GiB of reported root availability leaves a 4 GiB gap after accounting for used space. The formatter preserves that gap. Missing CPU, CPU count and uptime also show `Unknown`.

With the four reference readings, the human views at 80 and 120 columns gave these results.

```text
demo-node  |  Proxmox VE
  Version       pve-manager/9.2.3/demo-build
  Kernel        7.0.12-1-pve
  Uptime        5d 19h
  CPU usage     0.0%
  Logical CPUs  16
  Load average  0.15  0.11  0.08

  Resource       Used  Available      Total  % used
  Memory     34.5 GiB    Unknown  124.4 GiB   27.7%
  Root disk   3.9 GiB    Unknown    6.9 TiB   0.06%

  VM storage    pmx storage list

demo-node  |  VM storage
Enabled storage for VM images

  Storage ID  Type     State        Used  Available     Total  % used
  image-a     dir      active   4.50 GiB   6.89 TiB  6.89 TiB   0.06%
  image-b     zfspool  active  38.04 GiB   6.89 TiB  6.93 TiB   0.54%
```

The two 6.89 TiB values on the first storage row round to the same string. Percentages use the original counters. Full build and kernel remain separate fields. Explicit `Unknown` also works without a legend, icons or colour.

| Terminal cells | Longest old line | Longest new line | Storage arrangement | Normalised capture SHA-256 prefix |
| ---: | ---: | ---: | --- | --- |
| 40 | 76 | 32 | One field per line | `0605888c2ae6` |
| 60 | 76 | 51 | Two fields per line | `9da81d14d7fd` |
| 80 | 76 | 69 | Table | `65ec81a8d897` |
| 120 | 76 | 69 | Table | `65ec81a8d897` |

Windows and Linux captures matched byte for byte after converting CRLF to LF. Reproduce with `pwsh -NoProfile -File tests/proxmox/resource-readings.ps1 -Captures <existing-directory>`. At 40 columns the first store reads as follows.

```text
image-a  |  dir  |  active
  Used       4.50 GiB
  Available  6.89 TiB
  Total      6.89 TiB
  % used     0.06%
```

## Data, routing and safety

- Managed `pmx`, `pmx status`, `pmx node` and `pmx node status` each made one status request. Both managed storage routes and both VM lists made one request each. The local dashboard made five fixture reads, down from six by reusing cluster status for identity and quorum. No timing claim follows from this count.
- Tested zero, invalid and overflowing byte and KiB counters, reserved space, opposite state flags, blank responses, permission failures, partial inventories and successful empty arrays. Missing fields survive the Windows volume and fallback adapters. The real folder sizing helper ran once per fixture directory. Root classification retained write-probe, bus and eligibility rules.
- Structured checks compare raw JSON, a 9,007,199,254,740,993 byte value, terminal controls, success and information streams, output overrides, disk properties and the historical one-object, multiple-object and empty storage shapes. Sanitisation and wrapping apply only to the display copy.
- The 1,000-guest tree fixture retained two inventory reads. Console tests covered current, pending, changed and removed sockets, identity checks, cancellation and handoff. The first row rendered before the batch ended. A truncated batch counted missing replies as unknown. Extra replies produced a warning. A configured socket still says nothing about guest login availability.
- Privacy and picker checks cover server lists, similar container names, cancellation, no match, help search, inert previews and interactive native streams. Upgrade checks cover redirected, failed and skipped notices, offline history and two real interactive Linux sessions in tmux.

## Regression evidence

| Check | PowerShell 7.6.10 on Windows | PowerShell 7.4.2 on Linux in Docker |
| --- | --- | --- |
| Proxmox | Pass, 130 OK lines | Pass, 131 OK lines including the Linux private-store case |
| Core and terminal | Pass, 417 core checks plus layout | Pass, 417 core checks plus layout |
| Profile loads | 150 registrations, 136 overview entries | 146 registrations, 132 overview entries |
| Storage, navigation, network, containers, flags and shell | All passed | All passed |
| YubiKey offline simulation | 208 assertions passed | 209 assertions passed |
| Platform checks | Prerequisites passed | Storage report and command resolution passed |
| Local workflow checks | 8 passed, 0 failed, 5 skipped | 8 passed, 0 failed, 5 skipped |

PowerShell parsed 323 scripts without errors. The five checks requiring GitHub expressions also passed in a separate local simulation with a hypothetical tag and a dated copy of the changelog. That exercise creates no tag and makes no claim about hosted CI.

The workflow archive contained 215 files including both new runtime helpers and the view guide. It excluded planning materials and logs. Archive verification, extraction, staged file checks and upgrade from v5.9.4 passed. The installed manifest moved from 194 to 196 paths. A fresh isolated Windows install loaded the commands. Uninstall restored the original profile and retained a neighbouring file. In Linux tmux, the upgrade appeared once, the second shell loaded normally and `pfw new` replayed the notice. Opening and switching windows and searching help worked.

## Remaining acceptance and publication

The reference is Markdown. Colour and glyph modes used controlled capabilities, including light and dark palettes, plain text, UTF-8, dumb output and `NO_COLOR`. Actual Windows Terminal fonts, contrast and a first-time reader study remain unverified. Ask the reader to identify memory usage, root usage, both totals, availability and the route to VM storage. Repeat at 40 and 80 columns. No external reader answers were collected.

For optional live confirmation use `pmx status`, `pmx storage list`, `pmx list` and `pmx tree`. On an authorised local Proxmox host also compare `pmx`, `pmx pools`, `pmx guests` and `pmx console --check`. Compare `pmx status --json` with the human readings. No real host, login, clone, configuration change or hardware operation was exercised.

The development build included pre-existing folder sizing edits. The release candidate starts from v5.9.4 and excludes those edits and the local planning reorganisation. The scan test passes a synthetic volume to the existing volume detail view. It verifies ordering, nested bytes and a single scan per directory. The physical theme and reader checks remain open.
