# v5.9.5 | Proposed terminal views

[Plan](implementation-plan.md) · [Findings](implementation-notes.md) · [Acceptance](checklist.md)

These previews illustrate the proposed design. Compare the [actual before and after captures](verification.md). The names and exact integers are synthetic. Their rounded values reproduce the supplied examples without identifying a host or claiming access to its original measurements.

## Wide node view · 80 or 120 columns

```text
❯ pmx status

⚡  demo-node  ·  Proxmox VE 9.2.3
  Uptime     5d 19h
  CPU usage  0.0%    16 logical CPUs
  Kernel     7.0.12-1-pve

  Resource       Used  Available      Total  % used
  Memory     34.5 GiB          —  124.4 GiB   27.7%
  Root disk   3.9 GiB          —    6.9 TiB   0.06%

  —  Available space was not reported.
  VM storage    pmx storage list
```

Keep the full build on a wrapped line if it cannot fit in the heading. Keep load, guests, storage counts, ZFS and cluster fields on the local dashboard when present. No new query is implied by the hint.

## VM storage · wide view

```text
❯ pmx storage list

🗄  demo-node  ·  VM storage

  Storage ID  Type     State        Used  Available     Total  % used
  image-a     dir      active   4.50 GiB   6.89 TiB  6.89 TiB   0.06%
  image-b     zfspool  active  38.04 GiB   6.89 TiB  6.93 TiB   0.54%
```

Do not sum the rows. If an already available mapping proves the relationship, add “Shares capacity with image-a” under the other row. Without that evidence omit the hint. In the local view give physical pools a separate heading with pool name, health, allocated, free, size, capacity and fragmentation where reported. Resource pools keep their membership tree.

## Compact layout · 60 columns

```text
demo-node  ·  VM storage

image-a  ·  dir  ·  active
  Used       4.50 GiB      Available  6.89 TiB
  Total      6.89 TiB      % used     0.06%

image-b  ·  zfspool  ·  active
  Used       38.04 GiB     Available  6.89 TiB
  Total      6.93 TiB      % used     0.54%
```

## Plain text · 40 columns

```text
demo-node  |  Proxmox VE 9.2.3
  Uptime        5d 19h
  CPU usage     0.0%
  Logical CPUs  16
  Kernel        7.0.12-1-pve

Memory
  Used          34.5 GiB
  Available     Unknown
  Total         124.4 GiB
  % used        27.7%

Root disk
  Used          3.9 GiB
  Available     Unknown
  Total         6.9 TiB
  % used        0.06%

VM storage    pmx storage list
```

```text
demo-node  |  VM storage

image-c  |  dir  |  inactive
  Used          Unknown
  Available     0 B
  Total         Unknown
  % used        Unknown

image-d  |  dir  |  Unknown
  Used          40.00 GiB
  Available     Unknown
  Total         100.00 GiB
  % used        40.0%

Some readings were not reported.
```

## Exact proposed arithmetic fixtures

| Input | Unit | Used | Available | Total | Expected used |
| --- | --- | ---: | ---: | ---: | ---: |
| Node memory | bytes | 37044092928 | absent | 133573482496 | 27.7% |
| Node root filesystem | bytes | 4187592704 | absent | 7586630232064 | 0.06% |
| image-a from text | KiB | 4718592 | 7398081167 | 7402799759 | 0.06% |
| image-b from text | KiB | 39887831 | 7398081167 | 7437968998 | 0.54% |
| image-a from API | bytes | 4831838208 | 7575635115008 | 7580466953216 | 0.06% |
| image-b from API | bytes | 40845138944 | 7575635115008 | 7616480253952 | 0.54% |
| Reserved space | bytes | 12884901888 | 51539607552 | 68719476736 | 18.8% |
| Very small use | bytes | 1 | absent | 1048576 | <0.01% |

The reserved-space case must show **48 GiB available** even though the difference is 52 GiB. Use raw integers for ratios, round only for display and never replace a measured zero with Unknown. Equal rendered totals and available values can result from rounding. Preserve exact originals in supported machine output.

## Interaction checks after approval

Capture the old and proposed views from the same fixtures. Resize before first draw and between commands. Verify the four widths, bright and dark terminal backgrounds, no colour, missing glyphs and redirection. Check cancel, no selection and retry with long or similar names. Keep examples inert, native terminals interactive and the previous command's result visible. A reader should be able to identify what is used, what is available, which total belongs to which resource and how to inspect VM storage.
