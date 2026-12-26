# Proxmox with PowerFlow

Start with `pfw -h pmx` for a topic index or `pfw -h pmx console` for a guided
walkthrough. The [resource tree and pool guide](proxmox-resource-pools.md)
explains `pmx -tsmc`, JSON coverage and `pmx pool mv`.

Run `pmx help` on Windows or Linux for the complete offline reference. Inline
`--help`, `-h` and `/?` show that same reference, even on an incomplete command.
Help subgroups have been retired. Extra words after `pmx help` produce a short
usage hint. The operating commands and their existing pickers still work.

## Node and storage readings

`pmx status`, `pmx node` and `pmx node status` show memory and root disk usage with independent availability and totals. On a Proxmox host, bare `pmx` also shows guest, storage, cluster and ZFS summaries. Failed reads leave counts unknown.

Use `pmx storage list` for enabled VM image stores, including when running locally. Bare `pmx storage` on the host and `pmx pools` retain the local storage and physical ZFS views. Resource pools organise membership. `pmx guests` separates measured use from limits. See [reading terminal output](terminal-views.md) for examples, rounding, reservations and narrow layouts.

## VM consoles

Use PowerShell in an existing root session on the Proxmox node that owns the VM.
On a workstation, sign in to that host first. These commands ignore saved PMX
targets and need no guest IP, SSH credentials or guest agent.

| Command | What happens |
| --- | --- |
| `pmx console --check` | Inspect every local QEMU VM and template in VMID order, including stopped guests. Works with redirected input and without fzf. |
| `pmx console` | Search running, unlocked local VMs by number or name with fzf. Enter selects one. Esc cancels. |
| `pmx console 102` | Open the current socket of an eligible VM by exact ID. Use this form without fzf. |
| `pmx console lab-web` | Match one full local VM name, ignoring case. For duplicate names, choose a listed ID. |

### Reading the check

```text
lab-a  ·  VM consoles
├── VM  102  lab-web    running    ● Configured  serial0
│       ◷ Pending  serial0 removal, serial1 addition
├── VM  103  lab-mail   running    ◷ Pending  serial0 replaces a device
├── VM  104  lab-cache  stopped    ○ Missing
└── VM  900  lab-base   template   ? Unknown
```

- **● Configured** means Proxmox currently lists a `socket` on one or more of
  `serial0` through `serial3`. A template or stopped VM can have a configured
  socket. **Guest logins were not tested.**
- **◷ Pending** shows what will change on the next full VM start. A pending-only
  socket cannot be opened. A current socket scheduled for removal or replacement
  remains listed until the change takes effect. Review all pending changes with
  the owner, arrange an orderly shutdown and start during planned downtime if
  appropriate, then rerun `pmx console --check`. PowerFlow never restarts a VM.
- **○ Missing** means no supported serial socket was found. A physical device or
  a serial display setting alone does not provide one. Try the Console tab in the
  private Proxmox web interface if the VM has a display.
- **? Unknown** means PowerFlow could not verify the configuration. Check the
  owner, permissions and Proxmox VM configuration, then retry. Other rows remain
  useful. Totals omit unverified ports.

The first summary counts each guest once. A guest with a current socket and
pending changes counts as configured. The second counts **ports**, including
new sockets awaiting activation on guests that already have a current port.
Removing a socket adds no new port to that count.

### Opening and leaving a session

Use an interactive terminal without pipes or redirection. If several current
sockets are listed, choose a number or an exact port name. Enter or Q cancels
the port prompt. A change in host, guest identity, running process, configuration
or selected socket can stop the handoff. Refresh the inventory and select again.
Locked, paused or suspended VMs, templates and containers cannot be opened.

The native terminal connects to the VM's existing serial session. **The guest
operating system handles login.** A guest may have no serial login service.
If the screen is blank or someone is already signed in, press **Ctrl+O** without
typing into the guest. For a busy console, wait for its user to detach. Ask the
guest administrator to check the serial login service through an approved
alternative console if needed.

In your own guest shell, type `exit` until the guest login prompt returns.
Then press **Ctrl+O** to return to the original host. Detaching alone can leave
your account signed in. After an interruption, reconnect to the same VM and port
to check your session. The return message and native exit code cannot verify
login or logout.

### How the check stays local

PowerFlow uses `pvesh --noproxy get` for node discovery, the local QEMU index and
one [current and pending configuration read](https://github.com/proxmox/qemu-server/blob/master/src/PVE/API2/Qemu.pm#L1937-L1998)
per guest. Up to three reads run concurrently. A stalled read times out and
leaves that row unknown. Nothing is cached across runs. No raw configuration
or guest traffic is included in diagnostic messages.

Opening reads only the selected VM's configuration. PowerFlow rechecks its
identity and current port with `--current 1` before handing the terminal to
`qm terminal <vmid> --iface <serialN>`. It never sends keystrokes, enables
serial hardware, changes SSH settings, starts guests or edits their configuration.

## Private VMID register

Use `pmx id` to see the ranges, guests and holds you recorded for an environment.
The register starts empty. Run `pmx id add` and choose **ID range**, **Server or
template** or **ID on hold**. Name your first register. You can decline the target
association and work entirely offline. Enter accepts a default, `-` clears an
optional value and `Q` cancels the unfinished record. Review each proposal and
answer `yes` to save. **Add another?** carries the project forward.

If you already know the range or guest, start with a shortcut. These fictional
examples show independent operations.

```powershell
pmx id add 4100-4199 Web/Example --register 'Example lab'
pmx id add 4101 example-api --register 'Example lab'
pmx id add 4102 example-worker --register 'Example lab'
pmx id 4101
pmx id 4100-4199 --json
pmx id Web
pmx id Web/Example
```

With one register, PMX selects it automatically. With several, use
`--register 'Example lab'` on any form. Only an explicitly confirmed add can
create a register. Two environments can use the same numbers independently.
Multiple nodes in a cluster share the same register.

After marking the API assigned and the worker planned, `pmx id Web/Example` shows
the following offline view.

```text
Example lab  ·  Local records  ·  revision 3
Web/Example  ·  4100–4199  ·  active  group Web  intended pool Web/Example
100 IDs  ·  1 assigned  ·  1 planned  ·  0 held
Unrecorded (98)  4100, 4103–4199. These IDs may already be in use.
VMID  Saved name and use  ·  Live check
4101  example-api  assigned vm  ·  Web/Example  ·  API  ·  Not checked
4102  example-worker  planned vm  ·  Web/Example  ·  Background jobs  ·  Not checked
```

Bounds are inclusive, from 100 to 999999999. Adjacent ranges are allowed.
Use `Web` as a parent group without defining a second overlapping block.
Unique short names work. Use a full path such as `Web/add` for a name that
matches an action. Tab completes actions, register names and saved projects.
A planned block is independent of the [live pool tree](proxmox-resource-pools.md).

### Compare with a trusted environment

Select your trusted local or saved management connection with `pmx config`.
On a trusted Proxmox console, run `pvesh get /cluster/status --output-format json`.
Look for `cluster-id` on the cluster entry, or the node entry on a standalone
host. During `pmx id add` or `pmx id edit 4101`, opt in to association, check
the displayed target and enter that identifier. PowerFlow saves digests of
the selection and identifier. Entry itself makes no server requests.

If the host omits [cluster-id](https://github.com/proxmox/pve-manager/blob/master/PVE/API2/Cluster.pm#L895-L901),
continue offline. A name, alias or generic `id` field cannot prove a match.
Changing or resetting PMX configuration leaves records intact. To use a different
endpoint for the same cluster, explicitly verify it during an edit. Use a separate
register for another cluster.

```powershell
pmx id --live
pmx id 4101 --live
pmx id Web/Example --live -j
pmx id next Web/Example
```

Live views compare the saved plan with a fresh cluster inventory. Check target,
time and coverage. A guest missing from complete inventory is **Not seen**.
Incomplete coverage gives **Unknown**. **Found in Proxmox only** means the ID
is occupied. The comparison leaves both sources alone. For example, an assigned
container expected on `lab-a` can show up as a stopped QEMU VM on `lab-b`.
The row displays both names, kinds, nodes and pools and flags the differences.

`next` skips every local record, hold, migration reference and observed VMID.
It offers active blocks only. With several blocks, select one interactively or
use `--json` to get the choices without a prompt. PowerFlow checks a candidate
with `pvesh get /cluster/nextid --vmid <number>`. It retries confirmed collisions
within a 16-check limit. Incomplete inventory, uncertain answers, a changed
identity or a check taking over 30 seconds prevent a suggestion. A suggested
ID is **never reserved**. Check retained backups before reuse. The usual VM
next-ID and final clone checks still apply.

Use `--json` / `-j` or `--table` / `-t` on all four lookups and `next`. The
four lookups run offline unless you add `--live`. The register never writes
to Proxmox. Use `pmx help` for all 14 forms.

### Review, protect and restore

```powershell
pmx id edit 4101
pmx id edit 4100-4199
pmx id remove 4102
pmx id remove 4100-4199
pmx id export './Example lab.json'
pmx id import './Example lab.json'
```

- A hold has priority in totals, even on an assigned guest. Review dates never
  release holds. A move starts with a planned destination and protects the old
  number. Explicitly release a hold or migration link during an edit. Changing
  or deleting an exact range leaves the guest records and their IDs intact.
- Each register uses an opaque filename in `pmx/id-registers` under
  `Get-PowerFlowDataPath`. A lock and revision check protect against competing
  editors. A successful replacement keeps the previous revision in `.json.bak`.
  Leave a damaged file in place for recovery and inspect a copy of the backup.
- Export to a **new** private JSON file outside the profile and repositories.
  Import requires the existing register identity and binding. Review both sets
  of records before confirming replacement. Keep these files private. They are
  access-controlled plaintext. Never enter credentials, SSH keys or tokens.

## Inspect a VM

```powershell
pmx vm show lab-web
pmx vm config 4102
pmx vm config lab-web --current --json
pmx vm disks 4102
```

Use `show` for a short summary. Use `config` for processor layout, memory,
startup, boot order, network interfaces and storage, including empty optical
drives. Supply a VMID or unique name, or omit it to pick interactively with
`fzf`. Escape cancels. `pmx config` manages PowerFlow settings.

The default follows `qm config` and includes pending edits. `--current` follows
`qm config 4102 --current 1`. Both read Proxmox configuration. Neither checks
the guest OS. An enabled agent may be offline. The firewall flag describes the
adapter alone. An absent cloud-init IP setting leaves the guest address unknown.
Host startup depends on more than the boot flag. Use `pmx vm autostart 4102`
to inspect the policy and service. A missing runtime read leaves the configuration
visible with a warning. Only confirmed absence of a resource pool shows Unassigned.

`--json` and `--table` override the saved output setting. The configuration JSON
keeps `Vm`, `Config`, `Status` and `Disks`. The additional `View` includes
`Current`, `Pool`, `Cpu`, `MemoryBytes`, `Startup`, `BootOrder`, `Interfaces`,
`Media` and warnings. Disk `SizeBytes` and memory bytes are integers. Device
collections stay arrays. The config, show and status projections now expose only
recognised fields and device options. Consumers must tolerate omitted fields,
including raw arguments, SSH keys, passwords and internal digests. Treat even
filtered inventory as private.

## Clone into a resource pool

```powershell
pmx pool list
pmx vm clone lab-base lab-web --pool Web/Demo --dry-run
pmx vm clone 900 4102 lab-web --pool Web/Demo --dry-run --show-native
pmx vm clone --source 900 --name lab-web --new-vmid auto --pool Web/Demo --cores 2 --memory 4G --dry-run
```

Choose one form. Review the proposed VMID, full copy, storage on each disk,
capacity and pool. Omit `--dry-run` to request confirmation. The template must
be stopped. Omitting the new ID selects the next free one. The aliases
`--source-vmid` and `--vmid` remain available.

The exact, case-sensitive [resource pool](proxmox-resource-pools.md) must
already exist and be visible. Empty pools work. Membership can affect inherited
permissions and backup selection. The clone keeps the source storage placement.
PowerFlow rechecks the target, template, cluster and capacity, then requests the
pool in the single clone command. Omitting `--pool` requires no pool listing.

Only a stopped VM with the expected identity and direct membership qualifies
for follow-up settings when a pool was requested. A parent group alone is
insufficient. After a lost reply or verification problem, inspect the VMID and
pool before taking further action. PowerFlow will keep any clone and stop.
Check `plan.target.pool` in JSON, then `result.pool` and `result.membership`
on verified success. Preview returns a null result. Incomplete operations carry
observations and step outcomes under `diagnostic`.

## Start a clone and verify first boot

**First-boot setup is experimental in v5.7.0.** Offline verification used
simulated Proxmox operations. Validate the combined workflow and a second
boot on a disposable lab VM before enabling setup for a workload. The
separate helper is only required for `--first-boot-setup`.

Choose how far one confirmation should take the clone. These options work
with every form above, with or without a pool. Both switches take no values.

| Options | Expected power | What the command verifies |
| --- | --- | --- |
| Neither | Stopped | Full clone and requested configuration |
| `--start` | Running | Owner power, with no agent or first-boot dependency |
| `--first-boot-setup` | Stopped | Registered job and hook, **Pending first boot** |
| Both | Running | Owner power, Debian hostname and Ed25519 fingerprint |

```powershell
pmx vm clone 900 lab-web --pool Web/Demo --start --first-boot-setup --dry-run --show-native
pmx vm clone lab-base 4102 lab-web --cores 4 --memory 8G --grow-by 8G --first-boot-setup --dry-run
pmx vm clone --source-vmid 900 --vmid auto --name lab-web --start --dry-run --json
```

Review the resolved ID, node, exact pool and disk sizes before removing
`--dry-run`. A VM started now may immediately join the network. The options
leave `onboot` and `startup` untouched. PowerFlow checks the stopped clone's
fresh SMBIOS UUID, placement, membership and configuration before each
follow-up. CPU, memory and growth run in that order. An 8 GiB increase on a
32 GiB disk sends `+8G` and checks for 40 GiB. Any requested registration
must verify before a single `qm start`. Use `--show` for a final VM view.

### Prepare the owning node for one-time setup

Setup is opt-in and requires an administrator. The normal PowerFlow installer
and clone command leave the node installation alone. This first implementation
supports one owner with PowerShell 7 at `/usr/bin/pwsh`, systemd, local root
management and active directory storage named `local` with snippets enabled
under `/var/lib/vz/snippets`. Use a trusted checkout on that node. As root,
review [the installer](../platform/linux/first-boot/install.sh) and run it once
from the checkout root.

```bash
bash platform/linux/first-boot/install.sh
```

The installer refuses an existing installation, job directory or conflicting
snippet. It copies a private runtime under `/usr/local/lib/powerflow-first-boot`
and installs `local:snippets/powerflow-first-boot`. Keep that hook available
while any VM references it. Retain the protected records and consumption
markers under `/var/lib/powerflow/first-boot`. They prevent replay and block
reusing a recorded VMID for another setup. Keep the VM on its owner. The
records and snippet are node-local and do not follow migration.

Use an unlocked Debian template with the QEMU guest agent installed and
enabled, a valid short hostname, independently generated SSH host keys,
no existing hook and no cloud-init management. The clone's management
connection must be able to run the root-only helper. The post-start hook
consumes the first event before dispatching a transient service. The
worker checks the UUID and boot, waits up to 180 seconds for agent readiness,
and reads the public Ed25519 fingerprint even for an already matching name.
Only an unambiguous `127.0.1.1` mapping is eligible. A rename backs up
`/etc/hostname` and `/etc/hosts` under `/var/backups/powerflow-hostname-*`,
preserves a matching domain suffix, aliases and comments, then verifies
local resolution and compares the key again. Duplicate detection covers
retained jobs on this owner. A missing, changed or known duplicate key
requires independent review. No key rotation or SSH trust changes occur.

### Recover an interrupted operation

Use the ID printed by the command. Closing the terminal after start leaves
the worker on the node. A later status read retrieves the recorded result.
Another boot cannot repeat the guest edit. **Complete** covers requested
power and setup only. Check SSH access and application health separately.

```powershell
pmx vm status 4102
pmx vm first-boot status 4102
pmx vm first-boot cancel 4102 --dry-run
```

If power is stopped and setup is armed, the next deliberate start can
trigger it. To disarm, review the cancellation preview and repeat the
cancel command without `--dry-run`. Only a matching pending job on a stopped
VM can be cancelled. A failed or uncertain change keeps the VM and backups.
Inspect both before intervening. Avoid repeating the clone, start or rename.
For manual checks see the [Debian setup guide](proxmox-guest.md).

For automation read `workflow_state` and `workflow_verified`. A verified
clone can still have a partial, uncertain or in-progress workflow.
`start_attempted`, `power_state`, `start_verified`, `setup_registered`,
`job_armed`, `hostname_state` and `fingerprint_state` report separate stages.
`--json` emits a single document. A dry run has a null `result`. Redirected
input or output cannot approve a change.

## Local ZFS mirrors

Use `pmx help` anywhere. For inspection, connect using your saved `srv` alias
and run PowerShell **on the Proxmox node**. Plan, verify and apply require local
root. Windows cannot relay these commands. Live additions are disabled pending
validation on a disposable lab node.

Start with the actual pool name shown by `pmx pools`. The example uses synthetic data.

```powershell
pmx zfs status labpool
pmx zfs candidates labpool
pmx zfs plan labpool
```

1. **Read the pool tree.** Check the node, GUID, health, read/write/checksum
   counters, partitions, last recorded scan and pool free space. A question mark
   means unknown. Pool free space differs from available space in a dataset.
   A scrub from before an expansion cannot verify new disks.
2. **Review exclusions.** Check each serial, permanent WWN link, size and logical
   and physical sectors. Verify physical bays and controller separation yourself.
   Eligibility cannot establish that a disk is disposable. Any missing safety
   evidence blocks selection. No separate capacity test runs.
3. **Choose pairs.** Start with a healthy pool consisting only of two-disk data
   mirrors. Choose two different eligible numbers per mirror. Nothing is
   preselected. Press U to undo one choice, Q to cancel or Enter after a complete
   pair to review. Pair members need equal size and matching sector sizes. Their
   capacity may differ from the original mirrors. Check both full IDs in every pair.
4. **Compare the preview.** PowerFlow checks the alignment (`ashift`) of every
   mirror and compares the complete `zpool add -nP` preview to the approved pairs
   and existing layout. The preview cannot guarantee success. Enter Y to keep
   a plan or accept the default to discard it. Neither choice changes the pool.
5. **Reopen locally.** Use `pmx zfs verify <plan-id>` with the saved 64-character
   ID. The 15-minute approval window expires independently of verification.
   `pmx zfs apply <plan-id>` displays the saved intent and checks current membership.
   It cannot submit a live change in this version.

**Reading verification results**

- `Starting topology intact` means the original mirrors remain and the proposed pairs are absent.
- `AlreadyApplied` means the healthy pool has all expected pairs and original partitions,
  with increased capacity. No action is required.
- For a mismatch, partial result or uncertain attempt, preserve the record and inspect
  the pool. Never retry an uncertain addition. Verification cannot repair or undo a change.

**Limits and recovery** — Planning requires compatible structured OpenZFS status,
unambiguous per-mirror configuration from `zdb -C`, kernel-confirmed partition
parents, Proxmox inventory and complete use and health checks. Unsupported layouts
and older status formats are inspection-only. Keep the protected local directory
`/var/lib/powerflow-zfs` private. It contains hardware identities and plan records.
Retain these records if rolling back PowerFlow.

**Risk** — An actual add can write partition tables and metadata on the selected
whole disks. Losing both disks of any mirror can lose the entire pool. Before a boot
pool change, successfully restore an independent backup and confirm the disks are
disposable. Adding data mirrors does not make the new disks bootable. This workflow
leaves guest disks, boot configuration, existing partitions, datasets and scrub
schedules alone. A software rollback cannot reverse a storage change.

Use `pmx pool` for resource groups and `pmx disk grow` for guest disk growth.

---

ChatGPT Plus



















Worked for 20s
That listing confirms you have a Dell PowerEdge T440, but it does not identify whether its front drive bays are the 2.5-inch or 3.5-inch version.

Dell sold the T440 with:

4 or 8 × 3.5-inch SAS/SATA bays, or

16 × 2.5-inch SAS/SATA bays. 

Your actual server configuration is more specific than the sales listing: it has six 600 GB SAS disks, an H730P switched to HBA mode, and Proxmox installed on a six-disk ZFS RAID10-style pool made from three mirrors. 


Will a genuine Samsung 870 EVO work?
Electrically: yes. It is a 2.5-inch SATA SSD, and the T440 supports SATA SSDs.

Physically:

With 2.5-inch bays, it needs the appropriate Dell 2.5-inch T440 caddy.

With 3.5-inch bays, it needs a compatible 2.5-to-3.5-inch adapter plus the Dell 3.5-inch carrier. Dell explicitly documents this arrangement for the T440. 

Do not just loosely screw the SSD into an incorrect caddy. The connector position must align precisely with the server backplane.

Your listing contains unreliable fields
Several fields appear to be automatic marketplace guesses:

“Network Type: ATA over Ethernet” is almost certainly wrong. Your T440 uses normal Ethernet networking; ATA over Ethernet is a specialised storage protocol.

“Interface: SAS and SATA” describes the server’s supported storage interfaces, not necessarily its exact installed backplane.

“Processor Speed: 1.8 GHz” matches the base clock of your Xeon Silver 4108, but does not provide the complete CPU specification.

It does not mention the H730P, bay size, backplane type or caddy arrangement.

So the listing is useful for identifying the server, but not detailed enough for buying drive hardware.

Important storage warning
Do not add the SSD to your existing six-disk rpool.

Your current pool is:

rpool
├── mirror: SAS disk + SAS disk
├── mirror: SAS disk + SAS disk
└── mirror: SAS disk + SAS disk
Adding one SATA SSD as a single-disk vdev would create something like:

rpool
├── mirrored SAS vdev
├── mirrored SAS vdev
├── mirrored SAS vdev
└── unprotected single SSD vdev
If that single SSD failed, the entire pool could be lost. ZFS redundancy works at the vdev level.

A safer design is:

Existing six SAS disks
→ leave as rpool

One genuine SSD
→ separate non-critical test/scratch storage

Two matching genuine SSDs
→ separate mirrored SSD pool
A consumer 870 EVO is reasonable for homelab testing, application storage or lighter VM workloads, but it lacks the server-grade power-loss protection normally preferred for important databases and heavy synchronous writes.

Practical check
Look at the front of your T440:

Bays roughly the width of a desktop hard drive: 3.5-inch chassis

Smaller laptop-drive-sized bays: 2.5-inch chassis

Eight large bays strongly suggests the 8 × 3.5-inch configuration.

Sixteen small bays indicates the 16 × 2.5-inch configuration.

The suspect “Lenovo 870 EVO” listing should still be avoided. The T440 may accept the drive format, but that does not make that particular product genuine or safe to trust.


i bought 3 4tb ssd how should i set them up


i already have these 6 * 600gb 

Worked for 43s
Keep the six 600 GB SAS drives as your existing rpool. They already form three mirrored ZFS vdevs, and Proxmox is installed on that pool. Do not add the new SSDs to it. 


Think of it as two hospital wards:

Existing SAS ward: 6 × 600 GB
→ current Proxmox rpool
→ operating system and existing VMs

New SSD ward: 3 × 4 TB
→ separate pool
→ new VMs, containers and bulk data
My recommendation
If your T440 has three available bays
Create a separate three-drive RAIDZ1 SSD pool:

ssd-pool
├── 4 TB SSD
├── 4 TB SSD
└── 4 TB SSD
Expected result:

Approximately 8 TB usable, around 7.3 TiB as Linux reports it

Any one SSD may fail without losing the pool

Considerably more capacity than a mirror

Suitable for general homelab VMs, containers, media and application data

RAIDZ1 uses one drive’s worth of parity and tolerates one failed device. OpenZFS calculates approximate capacity as (number of drives − parity drives) × drive size. 

The weakness is that RAIDZ1 has poorer small-random-write performance than mirrored vdevs. However, three SATA SSDs should still outperform your spinning SAS disks for most ordinary homelab workloads. OpenZFS notes that a RAIDZ vdev’s worst-case write IOPS are limited by the slowest member. 

If your T440 only has two empty bays
This is likely if yours is the 8 × 3.5-inch version, because six bays are already occupied. The T440 was available with either eight 3.5-inch bays or sixteen 2.5-inch bays. 

Use:

ssd-pool
├── mirror
│   ├── 4 TB SSD
│   └── 4 TB SSD
│
└── third SSD kept as a cold spare
You would get:

Approximately 4 TB usable

Better VM write performance than RAIDZ1

One-drive failure tolerance

A matching replacement ready when a drive fails

A mirror stores identical data on both drives and has the capacity of one drive. 

The third SSD should not sit loose inside the server. Keep it labelled and safely stored. It is a spare, not a backup.

Which arrangement is best?
Priority	Setup
Maximum usable capacity	Three-drive RAIDZ1
Better VM/database performance	Two-drive mirror
Simplest recovery	Two-drive mirror
Only two available bays	Mirror plus cold spare
Critical data protection	Either setup plus external backup
For your general homelab, I would choose:

RAIDZ1 if all three fit and you want storage capacity.

Two-drive mirror plus cold spare if these will host write-heavy VMs or only two bays remain.

Do not do these
Do not:

Extend rpool using the SSDs.

Create a stripe/RAID0 across the three SSDs.

mix one SSD into one of the SAS mirrors.

assume the marketplace drives are genuine without testing them.

treat the new SSD pool as a backup of data stored on that same server.

A single unprotected top-level ZFS vdev can cause pool-wide data loss when it fails. OpenZFS strongly discourages non-redundant pool configurations. 

First task — inspect, do not format
After installing the SSDs, open the Proxmox host shell, not the Debian VM, and run:

lsblk -o NAME,SIZE,MODEL,SERIAL,TYPE
Explanation:

lsblk means list block devices.

A block device is a storage device such as an HDD or SSD.

-o means output only these columns.

NAME shows the Linux device name.

SIZE shows capacity.

MODEL helps identify whether the SSDs report themselves correctly.

SERIAL lets us distinguish otherwise identical drives.

TYPE distinguishes disks, partitions and other device types.

Then run:

zpool status -P
zpool manages and examines ZFS storage pools.

status shows the current pool layout and health.

-P shows complete device paths, reducing the risk of confusing disks.

Do not run zpool create yet. Choosing the wrong device would erase it.

Reply with the output of those two commands and whether your front panel has 8 large bays or 16 small bays.

Checkpoint
Why should the SSDs remain separate from rpool?

How many SSD failures can RAIDZ1 tolerate?

Why is a cold spare not a backup?

How many empty front bays do you currently have?


The SSD has dropped offline a second time, now during a read test.

These lines are decisive:

NOT fully read due to "Input/output error"
errno=19: No such device
errno 19 means Linux no longer had the SSD available. Files 85–90 passed, but the device vanished halfway through 91.h2w.

This is no longer reasonably explained by your SSH connection or F3 overhead. The same SSD has now:

disappeared during sustained writing;

returned after reset;

disappeared again during sustained reading.

Reject this SSD. Do not resume testing it or put it into ZFS. It may have real flash capacity, but its controller, firmware or hardware is unstable.

Safely detach the stale mount
Run:

findmnt /mnt/ssd-test
Then:

umount -l /mnt/ssd-test
-l means lazy unmount. It detaches the dead mount even though the underlying SSD has disappeared.

Confirm:

findmnt /mnt/ssd-test
No output means it is detached.

Save the second failure log:

journalctl -k --since "2026-08-03 21:15:00" --no-pager \
  > /root/ssd-sample-serial-second-failure.txt
The sensible isolation test is now to remove this SSD and test SSD number two in the same bay. If the second SSD survives sustained writes and reads, the first SSD is defective. If the second also disappears, investigate the caddy, bay, backplane or controller path.


no need, im not going any further with this. its a fake

Fair call. Treat it as counterfeit or materially misrepresented and return it.

Technically, the test proved 84 GB was readable without corruption, so we cannot prove the NAND capacity is specifically fake. But the product still failed decisively:

Generic identity and zero WWN

Roughly 18 MB/s sustained writes

Roughly 36 MB/s reads

Dropped offline during writing

Dropped offline again during reading

Caused filesystem and journal corruption

That is nowhere near acceptable SSD behaviour. Do not use any of the three drives for ZFS, VMs, hosting or backups. Since they came from the same listing, request a refund for the full order and include the f3write, kernel I/O error and errno=19: No such device evidence.


how can i display the findings?

Package the evidence into one short report plus the raw logs. Do not claim that you conclusively proved the physical capacity is fake; the evidence conclusively proves the drives are defective or materially misrepresented.

1. Create a readable evidence report
From Bash on `pve-node1`, run:

cat > /root/ssd-sample-serial-test-summary.txt <<'EOF'
SSD ACCEPTANCE TEST REPORT

Device identity
---------------
Model: SSD 4TB
Serial: <sample-serial>
Firmware: VA001CBN
Advertised capacity: 4,000,787,030,016 bytes
WWN: 0 000000 000000000

Initial capacity probe
----------------------
F3 probe reported:
- Usable size: 3.64 TB
- Announced size: 3.64 TB
- Result: "The device is the real thing"

Sustained write test
--------------------
- Write speed dropped to approximately 18 MB/s after about 50 GB.
- Writing failed while creating 98.h2w.
- F3 reported: "Write failure: Input/output error"
- The following file could not be created because the filesystem became read-only.

Kernel failure evidence
-----------------------
The Linux kernel reported:
- DID_BAD_TARGET
- repeated I/O errors on /dev/sdg
- device offline error
- failed cache synchronisation
- aborted ext4 journal
- filesystem remounted read-only

Read-back verification
----------------------
- Files 1 through 84 passed:
  Data OK: 84.00 GB
  Data LOST: 0
  Corrupted: 0
  Changed: 0
  Overwritten: 0
- Average read speed: approximately 36.47 MB/s

Second failure
--------------
- During verification of files 85 through 97, the SSD disappeared again.
- File 91.h2w could not be fully read due to an Input/output error.
- F3 then reported:
  errno=19
  "No such device"

Conclusion
----------
The SSD repeatedly dropped offline during both sustained writing and sustained
reading. It caused filesystem corruption and was significantly slower than a
normal SATA SSD.

The device is unsuitable for server storage, virtual machines, databases,
web hosting, ZFS, or backups.

Requested resolution: full refund for the complete order.
EOF
Display it with:

cat /root/ssd-sample-serial-test-summary.txt
2. Extract the strongest kernel messages
Create a smaller log that is easier for the seller to understand:

grep -Ei \
'DID_BAD_TARGET|device offline|I/O error|Synchronize Cache.*failed|aborted journal|Remounting filesystem read-only' \
/root/ssd-sample-serial-kernel-failure.txt \
> /root/ssd-sample-serial-key-errors.txt
Display it:

cat /root/ssd-sample-serial-key-errors.txt
3. Bundle the evidence
tar -czf /root/ssd-sample-serial-evidence.tar.gz \
/root/ssd-sample-serial-test-summary.txt \
/root/ssd-sample-serial-key-errors.txt \
/root/ssd-sample-serial-kernel-failure.txt \
/root/ssd-sample-serial-smart-after.txt \
/root/ssd-sample-serial-e2fsck-readonly.txt \
/root/ssd-sample-serial-f3read-1-84.txt
Confirm it exists:

ls -lh /root/ssd-sample-serial-evidence.tar.gz
4. Copy the evidence to your computer
From PowerShell on your Windows computer:

scp root@<proxmox-address>:/root/ssd-sample-serial-evidence.tar.gz "$HOME\Downloads\"
You may be asked for the Proxmox root password.

You can also copy just the readable report:

scp root@<proxmox-address>:/root/ssd-sample-serial-test-summary.txt "$HOME\Downloads\"
Seller-facing explanation
I tested one of the supplied 4 TB SSDs in a Dell PowerEdge server using SMART, F3, ext4 filesystem checks and Linux kernel logs.

The SSD failed during sustained writing at approximately 98 GB with an Input/output error. The drive then disappeared entirely from the storage bus, causing the ext4 journal to abort and the filesystem to remount read-only.

After the device returned, I verified the first 84 GB successfully. However, during a second read test, the SSD disappeared again while reading file 91.h2w. F3 reported errno 19, “No such device.”

Observed performance was also extremely poor:

Sustained write speed: approximately 18 MB/s

Read verification speed: approximately 36 MB/s

The device uses the generic model name “SSD 4TB,” has a very short generic serial number and reports an all-zero WWN.

Regardless of whether the underlying cause is counterfeit capacity, defective firmware or failed hardware, the SSD is materially misrepresented and unsuitable for normal storage use. I am requesting a full refund for the complete order. I have retained the SMART report, F3 output, filesystem-check output and Linux kernel failure logs as evidence.

The strongest screenshots are the f3write failure, the kernel lines containing device offline and Remounting filesystem read-only, and the later errno=19: No such device read failure.
