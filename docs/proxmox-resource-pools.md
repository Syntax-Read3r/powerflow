# Proxmox resource pools and VM startup

Use `pmx tree` to see the pools and guests Proxmox already knows about. Each view reads the cluster again. PowerFlow keeps no local inventory, creates no example groups and never rearranges guests on startup.

## Connect and inspect

Use PMX locally on a Proxmox host or use a saved `srv` SSH alias on Windows or Linux. If you already have the right management session, start with `pmx tree`. To select a different saved host, use `pmx config set host <srv-alias>` and check `pmx config validate`. If PMX asks for a node, select it with `pmx config set node <node>`. These actions use the host connection. They require neither a guest login nor a guest agent.

The following examples use synthetic names and IDs. Substitute the exact paths and guests shown in your own inventory.

```powershell
pmx tree
pmx pool list
pmx pool status Web
pmx pool status Web/Demo --json
```

- **Tree** shows the owner, VMID, kind, power and name of each visible guest. Pools can contain other pools. Guests are always leaves. QEMU templates count as guests and have their own total, separate from stopped workloads. LXC containers are visible and read-only.
- **List** shows full, case-sensitive IDs, including empty groups. Use `pmx pools` for storage and ZFS, or `pmx storage list` for managed storage.
- **Status** shows one branch. Direct counts include only guests assigned to the exact path. Subtree counts include those guests and all descendants. A parent with two occupied children can show `0 direct / 2 subtree`. Adding all subtree counts together counts some guests twice. Storage and other direct resources are counted separately.
- **Read options** include `--table` / `-t` and `--json` / `-j`. Choose one format. Add `--explain` for interpretation or `--show-native` for the host commands. In JSON both stay inside the object. The pool views use schema version 1. The list returns an empty `guests` array and population counts. Tree and status include guest rows.

### Reading the tree

`pmx tree` or `pmx tree -t` shows child pools first and then direct guests in VMID
order. Here every visible guest belongs to one node, so its name appears once.

```text
lab-a  ·  Resource pools  ·  complete
├── Development
│   └── VM   401  lab-box             ○ stopped
├── Infrastructure
│   ├── VM  1101  resolver            ● running
│   └── CT  1102  metrics             ● running
├── Templates
│   └── VM  9101  base-image          ◆ template
└── Web
    ├── Example
    │   ├── VM  4101  example-api     ● running
    │   └── VM  4102  example-worker  ○ stopped
    └── Future  empty

6 guests  ·  3 running  ·  2 stopped  ·  1 template
```

On mixed or uncertain inventories, read the owner beside each guest. Use
`pmx tree --explain` for direct and subtree counts, underlying kind, raw state
and owner. `pmx tree --show-native` adds the two inventory commands once.
`pmx tree -j` keeps the original schema v1 object. To see planned ranges separately,
open the [private register](proxmox.md#private-vmid-register) with `pmx id`.

### When the inventory is incomplete

Check `coverage` and `warnings` before relying on counts. A partial view reports only observed resources. A missing count appears as `?` or JSON `null`. A known empty pool has zero guests. An unavailable parent in the tree is a placeholder. An absent path can mean that you lack access.

PMX treats successful, consistent reads through local root or a saved SSH target that explicitly identifies root as evidence of unrestricted visibility. With other identities, a missing pool field can reflect permissions. Such guests appear under **Membership unknown**. PMX reserves **Unassigned** for guests with no pool under verified coverage. Changes require a consistent, unrestricted view. If access is limited, check the selected alias and ask the administrator to review visibility.

## Preview one change

```powershell
pmx pool create Web/Reports --dry-run --show-native
pmx pool move 205 Web/Demo --dry-run
pmx pool move demo-stage Development --dry-run --explain
```

**Create** adds one empty pool. The immediate parent must already exist. Use one to three slash-separated segments. For a new path start each segment with an ASCII letter, then use letters, digits, dots, underscores or hyphens. Keep the spelling and case exactly as displayed. An existing exact path requires no action.

**Move** accepts one VMID or unique VM name and an existing destination. Use a VMID for ambiguous names. Review each template separately. The preview distinguishes an initial assignment from a transfer and shows the current owner, power, source and destination. A repeated assignment to the same pool needs no confirmation. A transfer requires support for a single update. PMX never detaches a guest first.

**Review access and backups.** Inherited permissions may change. A job selecting a pool may begin or stop including the guest. Check both pools and the job's actual selection. Moving membership leaves guest IDs, names, disks, owner, network, power, startup settings and job definitions untouched.

To request execution, omit `--dry-run` and answer the interactive confirmation. Both commands use a human preview even with a saved JSON preference. A dry run, cancellation or missing interactive terminal submits no change. PMX rechecks the cluster, pool paths and, for moves, guest identity, owner, configuration and membership. If anything relevant changes, review a new preview. Coordinate concurrent edits because the [native update](https://github.com/proxmox/pve-manager/blob/b9984c6d90a4bd80ab72dc2088c1b9103fb167b1/PVE/API2/Pool.pm#L270-L350) cannot enforce an expected source after that last check.

PMX submits at most one request and reads the result back. **Verified** means the requested state was confirmed. **Requested state observed** after a lost reply means the state is present but its cause is uncertain. **Unverified** means the evidence is insufficient or contradictory. Inspect `pmx tree` and `pmx pool status <pool>` on both sides before deciding what to do next. PMX never retries or undoes an uncertain request automatically.

## Check the next boot

```powershell
pmx vm autostart
pmx vm autostart 102 --explain
pmx vm autostart video-demo -j --show-native
```

Omit the selector for the interactive VM picker or supply a VMID or unique name. This read-only check works independently of pool membership.

A running VM can have **Start at boot** off. An omitted `onboot` in valid settings defaults to off. A failed configuration read leaves it unknown. The report includes pending settings, current power, HA management, start order, delay **before the next guest** and shutdown timeout. Zero is a valid setting. Templates have no startup check.

The service check runs only when the connected node is the verified owner. If another node owns the VM, connect to that host to check `pve-guests.service`. Runtime-only enablement does not confirm the next boot. HA can manage startup separately. These settings alone cannot prove a guest will boot successfully or an application will become ready.

## Offline help and examples

`pmx help`, bare `pmx pool` and inline `-h`, `--help` or `/?` show the [complete offline reference](plan/v5.6.0/verification-help.txt). To assign a new VM directly, preview `pmx vm clone 900 lab-web --pool Web/Demo --dry-run`. See [clone placement and verification](proxmox.md#clone-into-a-resource-pool).
