# Reading PowerFlow terminal output

Run `pmx status` for the node and `pmx storage list` for the enabled VM image stores. They answer different questions. The table below uses synthetic readings.

```text
  Resource       Used  Available      Total  % used
  Memory     34.5 GiB    Unknown  124.4 GiB   27.7%
  Root disk   3.9 GiB    Unknown    6.9 TiB   0.06%

  VM storage    pmx storage list
```

Read across a row. Memory usage is 34.5 GiB and the machine has 124.4 GiB in total. Its root filesystem uses 3.9 GiB of 6.9 TiB. Neither reports an available value in this example. A reported `0 B` means zero. `Unknown` means a usable measurement was unavailable.

```text
  Storage ID  Type     State        Used  Available     Total  % used
  image-a     dir      active   4.50 GiB   6.89 TiB  6.89 TiB   0.06%
  image-b     zfspool  active  38.04 GiB   6.89 TiB  6.93 TiB   0.54%
```

- **Available** comes from the source. Reservations can reduce that number. A filesystem with 64 GiB total and 12 GiB used may report 48 GiB available. A separate **Free** value keeps its original label.
- **% used** comes from unrounded counters. Two rounded values can look the same. Very small positive usage appears as `<0.01%`. When the total is zero or the numbers conflict, the percentage is unknown.
- **Storage state** uses explicit evidence. Disabled storage takes precedence. Missing or conflicting information cannot establish activity. An enabled-image query cannot tell you which disabled stores exist.
- **VM storage** entries can draw on the same hardware. Adding the rows can double-count capacity. Use `pmx pools` locally for storage and physical ZFS pools, `pmx pool list` for resource pools and `pmx tree` for membership. A configured guest limit or provisioned virtual disk is separate from current usage.
- **Local capacity** in `storage`, `storage report` and health views uses powers of 1024. Existing selectors such as `storage apps 2gb-4gb` still work. The RAM cache reading can overlap available memory. Do not add those figures.
- **Guest readings** under `pmx -tsmc` count running VMs for filesystem usage and running guests, including containers, for RAM and CPU. A disk reading of `1 of 2` means one running VM supplied usable filesystem data. A missing reading contributes no usage estimate. The selected server's measurements are independent.
- **Console state** describes serial sockets. A configured socket cannot establish guest login readiness. `pmx console --check` is read-only and identifies pending changes separately. A stopped VM may still have a configured socket. A pending-only socket cannot open. Missing means no socket was found. Unknown means PowerFlow could not read the configuration. See `pfw help pmx console` for safe connection and exit instructions.

## Reading uncertain results

- `pfw help dkr stores` and `pfw help pman stores` explain how to locate resources. An unreachable store has unknown counts. An unbound port has no published host port in the inspect response. An unavailable port map cannot establish which bindings exist.
- `srv list` shows reachability. A timestamp can come from a port check. `srv <name> info` needs a successful SSH authentication against the same saved target.
- `team-room stop <name>` disarms the room and attempts to stop its watchers. `--all` also requests a scheduler change. If one step fails, check `team-room <name>` before trying again.
- A failed Git push can leave a local commit. A successful tag push still needs the publication pipeline to finish. Review the last completed step before retrying.

## Narrow terminals

PowerFlow measures visible text. When a comparison does not fit, the identity moves above its fields. At 40 columns, an inactive store with only one measured counter looks like this.

```text
image-c  |  dir  |  inactive
  Used       Unknown
  Available  0 B
  Total      Unknown
  % used     Unknown
```

Long identifiers continue onto the following line. Widen the terminal and rerun the command to compare columns. Status words work without colour. Where supported, use `--json` for automation and `--table` for a human view. Display wrapping leaves the original records and numeric sort keys intact.

## Adding or changing a view

Use one existing read and preserve its success, empty, partial and failed results. Keep the JSON return before presentation. Pass only permitted display fields to the renderer. Apply redaction before showing a native preview and keep actual arguments separate. Never interpret the preview as code.

Use `Get-PFView`, `Write-PFField`, `Write-PFTable` and `Write-PFLine` for flat views. Use tree guides for relationships. Validate capacities in their source units, then use `Format-PFCapacity` and `Format-PFUsedPercent`. Keep original identities for lookups, pickers and actions. Add synthetic fixture coverage for the new view, including 40, 60, 80 and 120 columns, absent fields, explicit zero, unsafe display characters, plain output and the query budget. Exercise JSON and the actual command route where available.
