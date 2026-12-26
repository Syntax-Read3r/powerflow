# Discovery inventory · before v5.9.6

Evidence for the [coverage report](command-coverage.md), collected 26 December 2026. This snapshot documents existing metadata. It cannot be used as a routing table or a second source of help.

## Registry by platform

The union of two isolated boots is 152 names. W and L indicate applicable Windows and Linux registrations. Labels reflect registry declarations, including shortcuts that actually have different defaults. The overview column identifies the parent of grouped rows and marks three entries with no independent overview row. The last column records literal labels absent from the corresponding preview's primary and related spellings. A dash means no gap in that comparison. See the report for routes missing from the registry itself.

| Registered name | W / L | Other registered labels | Registration file | Overview | Preview gap |
| --- | --- | --- | --- | --- | --- |
| `..` | Both | `...`, `....`, `.....` | `components/navigation/directory.ps1` | Own row | — |
| `~` | Both | — | `components/navigation/directory.ps1` | Own row | — |
| `alias` | Both | — | `components/shell/bash-compat.ps1` | Own row | — |
| `archive` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `back` | Both | `cd-` | `components/navigation/directory.ps1` | Own row | — |
| `bg` | Both | — | `components/shell/bash-compat.ps1` | Own row | — |
| `changegroup` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `changemode` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `changeowner` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `close-ct` | Both | — | `components/terminal/tabs.ps1` | Own row | L `close-ct` |
| `close-t` | Both | — | `components/terminal/tabs.ps1` | Own row | L `close-t` |
| `clr` | Both | — | `components/files/listing.ps1` | Own row | — |
| `copy-file` | Both | `cf` | `components/files/clipboard.ps1` | Own row | — |
| `copy-pwd` | Both | — | `components/navigation/directory.ps1` | Own row | — |
| `create-next` | Both | `create-n` | `components/projects/create-next.ps1` | Own row | — |
| `defaultmode` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `del` | Both | W only · `rm` | `components/files/operations.ps1` + W `platform/windows/bindings.ps1` | Own row | W `rm` |
| `dirsize` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `disk-big` | Both | `d-b` | `components/system/apps.ps1` | `storage big` | — |
| `diskfree` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `dkr` | Both | — | `components/containers/containers.ps1` | Own row | — |
| `dkr down` | Both | — | `components/containers/containers.ps1` | Own row | — |
| `dkr logs` | Both | — | `components/containers/containers.ps1` | Own row | — |
| `dkr restart` | Both | — | `components/containers/containers.ps1` | Own row | — |
| `dkr shell` | Both | `dkr sh` | `components/containers/containers.ps1` | Own row | — |
| `dkr start` | Both | — | `components/containers/containers.ps1` | Own row | — |
| `dkr stop` | Both | — | `components/containers/containers.ps1` | Own row | — |
| `dkr stores` | Both | — | `components/containers/containers.ps1` | Own row | — |
| `dkr up` | Both | — | `components/containers/containers.ps1` | Own row | — |
| `export` | Both | — | `components/shell/bash-compat.ps1` | Own row | — |
| `fg` | Both | — | `components/shell/bash-compat.ps1` | Own row | — |
| `fileinfo` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `findfile` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `findtext` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `firstlines` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `Get-PowerFlowVersion` | Both | — | `components/core/version.ps1` | Own row | — |
| `gh-l` | Both | — | `components/github/command.ps1` | `github` | — |
| `gh-l-org` | Both | — | `components/github/command.ps1` | `github` | — |
| `gh-l-reset` | Both | — | `components/github/command.ps1` | `github` | — |
| `gh-l-status` | Both | — | `components/github/command.ps1` | `github` | — |
| `git-a` | Both | — | `components/git/commit.ps1` | Own row | — |
| `git-b` | Both | `git-branch` | `components/git/branches.ps1` | Own row | — |
| `git-bd` | Both | — | `components/git/branches.ps1` | Own row | — |
| `git-bd-force` | Both | — | `components/git/branches.ps1` | No row | — |
| `git-c.sb` | Both | — | `components/git/branches.ps1` | Own row | — |
| `git-cm` | Both | — | `components/git/branches.ps1` | Own row | — |
| `git-f` | Both | — | `components/git/reset.ps1` | No row | — |
| `git-l` | Both | `git-log` | `components/git/interactive.ps1` | Own row | — |
| `git-next` | Both | — | `components/git/reset.ps1` | No row | — |
| `git-p` | Both | `git-pick` | `components/git/interactive.ps1` | Own row | — |
| `git-r` | Both | `git-remote` | `components/git/interactive.ps1` | Own row | — |
| `git-rb` | Both | — | `components/git/rollback.ps1` | Own row | — |
| `git-rba` | Both | `grba` | `components/git/rollback.ps1` | Own row | — |
| `git-release` | Both | — | `components/git/release.ps1` | `release` | — |
| `git-rl` | Both | — | `components/git/release.ps1` | `release` | — |
| `git-s` | Both | `git-st` | `components/git/interactive.ps1` | Own row | — |
| `git-sh` | Both | — | `components/git/interactive.ps1` | `git-stash` | — |
| `git-stash` | Both | — | `components/git/interactive.ps1` | Own row | — |
| `github` | Both | — | `components/github/command.ps1` | Own row | — |
| `here` | Both | — | `components/navigation/directory.ps1` | Own row | — |
| `history` | Both | — | `components/shell/history.ps1` | Own row | — |
| `installed-apps` | Both | `i-a` | `components/system/apps.ps1` | `storage apps` | — |
| `jobs` | Both | — | `components/shell/bash-compat.ps1` | Own row | — |
| `la` | Both | — | `components/files/listing.ps1` | `ls` | — |
| `lastlines` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `lesson` | Both | `l` | `components/shell/lessons.ps1` | Own row | — |
| `linux-lessons` | Both | — | `components/shell/teach.ps1` | Own row | — |
| `listdisks` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `listfiles` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `listports` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `listprocs` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `ll` | Both | — | `components/files/listing.ps1` | `ls` | — |
| `lookupentry` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `ls` | Both | — | `components/files/listing.ps1` | Own row | — |
| `makelink` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `mkdir` | W | — | `windows-only/coreutils.ps1` | Own row | — |
| `mv-c` | Both | — | `components/files/operations.ps1` | Own row | — |
| `mv-t` | Both | — | `components/files/operations.ps1` | Own row | — |
| `mvf` | Both | W only · `mv` | `components/files/operations.ps1` + W `platform/windows/bindings.ps1` | Own row | W `mv` |
| `mygroups` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `nav` | Both | `z` | `components/navigation/nav.ps1` | Own row | — |
| `nav anchors` | Both | — | `components/navigation/nav.ps1` | Own row | — |
| `nav b` | Both | — | `components/navigation/nav.ps1` | Own row | — |
| `nav roots` | Both | — | `components/navigation/nav.ps1` | Own row | — |
| `nav setup` | Both | — | `components/navigation/nav.ps1` | Own row | — |
| `next-t` | Both | `prev-t` | `components/terminal/tabs.ps1` | Own row | L `next-t`, `prev-t` |
| `open-nt` | Both | — | `components/terminal/tabs.ps1` | Own row | L `open-nt` |
| `open-pwd` | Both | `op` | `components/files/clipboard.ps1` | Own row | — |
| `open-t` | Both | — | `components/terminal/tabs.ps1` | Own row | L `open-t` |
| `open-ubuntu` | W | — | `windows-only/wsl.ps1` | Own row | — |
| `open-wsl-simple` | W | — | `windows-only/wsl.ps1` | Own row | — |
| `paste-file` | Both | `pf` | `components/files/clipboard.ps1` | Own row | — |
| `pc-cap` | Both | — | `components/system/health.ps1` | Own row | — |
| `pc-name` | Both | `pc-hostname` | `components/system/health.ps1` | Own row | — |
| `pc-whoami` | Both | — | `components/system/health.ps1` | Own row | — |
| `pc-whoami --system` | Both | — | `components/system/health.ps1` | Own row | — |
| `perms` | Both | — | `components/shell/teach.ps1` | Own row | — |
| `pfw` | Both | `powerflow` | `components/core/powerflow.ps1` | Own row | — |
| `pman` | Both | — | `components/containers/containers.ps1` | Own row | — |
| `pman down` | Both | — | `components/containers/containers.ps1` | Own row | — |
| `pman logs` | Both | — | `components/containers/containers.ps1` | Own row | — |
| `pman restart` | Both | — | `components/containers/containers.ps1` | Own row | — |
| `pman shell` | Both | `pman sh` | `components/containers/containers.ps1` | Own row | — |
| `pman start` | Both | — | `components/containers/containers.ps1` | Own row | — |
| `pman stop` | Both | — | `components/containers/containers.ps1` | Own row | — |
| `pman stores` | Both | — | `components/containers/containers.ps1` | Own row | — |
| `pman up` | Both | — | `components/containers/containers.ps1` | Own row | — |
| `pmx` | Both | `guest` | `components/proxmox/command.ps1` | Own row | — |
| `powerflow-uninstall` | Both | — | `components/core/recovery.ps1` | Own row | — |
| `powerflow-update` | Both | — | `components/core/version.ps1` | Own row | — |
| `powerflow-version` | Both | — | `components/core/version.ps1` | Own row | — |
| `pwsh-autologin` | L | — | `components/system/login.ps1` | Own row | — |
| `pwsh-config` | Both | — | `components/system/sysconfig.ps1` | Own row | — |
| `pwsh-exit` | L | — | `components/system/login.ps1` | Own row | — |
| `pwsh-font` | Both | — | `components/system/fonts.ps1` | Own row | — |
| `pwsh-h` | Both | `pwsh-help` | `components/help/menu.ps1` | Own row | — |
| `pwsh-keys` | Both | — | `components/shell/keys.ps1` | Own row | — |
| `pwsh-profile` | Both | — | `components/system/config-files.ps1` | Own row | — |
| `pwsh-recovery` | Both | — | `components/core/recovery.ps1` | Own row | — |
| `pwsh-reminders` | Both | — | `components/core/version.ps1` | Own row | — |
| `pwsh-settings` | W | — | `components/system/config-files.ps1` | Own row | — |
| `pwsh-starship` | Both | — | `components/system/config-files.ps1` | Own row | — |
| `release` | Both | — | `components/git/release.ps1` | Own row | — |
| `removefile` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `rmdir` | W | — | `windows-only/coreutils.ps1` | Own row | — |
| `rn` | Both | — | `components/files/rename.ps1` | Own row | — |
| `send-keys` | Both | — | `components/terminal/tabs.ps1` | Own row | L `send-keys` |
| `service` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `set-path` | Both | — | `components/system/path.ps1` | Own row | — |
| `shutdown` | Both | `s` | `components/system/shutdown.ps1` | Own row | — |
| `source` | Both | — | `components/shell/bash-compat.ps1` | Own row | — |
| `srv` | Both | — | `components/network/servers.ps1` | Own row | — |
| `srv add` | Both | — | `components/network/servers.ps1` | Own row | — |
| `srv info` | Both | — | `components/network/servers.ps1` | Own row | — |
| `srv list` | Both | — | `components/network/servers.ps1` | Own row | — |
| `srv rename` | Both | — | `components/network/servers.ps1` | Own row | — |
| `srv rm` | Both | — | `components/network/servers.ps1` | Own row | — |
| `start-folder` | Both | `startup` | `components/system/startup.ps1` | Own row | — |
| `stopproc` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `storage` | Both | — | `components/system/storage.ps1` | Own row | — |
| `storage apps` | Both | — | `components/system/storage.ps1` | Own row | — |
| `storage big` | Both | — | `components/system/storage.ps1` | Own row | — |
| `storage docker` | Both | — | `components/system/storage.ps1` | Own row | — |
| `storage report` | Both | — | `components/system/storage.ps1` | Own row | — |
| `storage root` | Both | — | `components/system/storage.ps1` | Own row | — |
| `systemlogs` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `team-room` | Both | — | `components/system/team-room.ps1` | Own row | — |
| `touch` | W | — | `windows-only/coreutils.ps1` | Own row | — |
| `unalias` | Both | — | `components/shell/bash-compat.ps1` | Own row | — |
| `unset` | Both | — | `components/shell/bash-compat.ps1` | Own row | — |
| `whoamifull` | Both | — | `components/shell/brothers.ps1` | Own row | — |
| `yubi` | Both | `yubikey` | `components/yubikey/command.ps1` | Own row | — |

## Specialist catalogues

`components/yubikey/catalog.ps1` supplies eight current entries on both systems. Preserve `yubi`, `yubi setup`, `yubi list`, `yubi status`, `yubi pin`, `yubi ssh`, `yubi reset --dry-run` and `yubi reset`, with their prerequisites and safeguards. Keep the owned `yubikey` spelling. The reset preview and reset operation need distinct treatment.

`Get-PmxCommandInventory` in `components/proxmox/help.ps1` returns the following records on both platforms. All 113 IDs are present in `tests/core/fixtures/public-routes.json` and vice versa. The global finder currently has one PMX family row. Preserve every syntax and alias in the specialist manual. Declared aliases here omit the leading `pmx` and may require arguments. The preview uses a shorter primary spelling for `node status` and `vm list`. This list excludes all proposed additions.

| Existing ID | Existing syntax | Declared aliases |
| --- | --- | --- |
| `config show` | `pmx config show [--json\|--table]` | `config` |
| `config set` | `pmx config set <setting> <value>` | — |
| `config reset` | `pmx config reset <setting\|all>` | — |
| `config validate` | `pmx config validate` | — |
| `discover` | `pmx discover [--json\|--table]`<br>`pmx config discover [--json\|--table]` | `config discover` |
| `node status` | `pmx node status [--json\|--table]` | `node`, `status` |
| `storage list` | `pmx storage list [--json\|--table]` | — |
| `vm list` | `pmx vm list [--json\|--table]` | `vm`, `list` |
| `vm show` | `pmx vm show <vmid\|name> [--json\|--table]` | — |
| `vm config` | `pmx vm config [vmid\|name] [--current] [--json\|--table] [--explain] [--show-native]` | — |
| `vm disks` | `pmx vm disks [vmid\|name] [--json\|--table]` | `vm disk` |
| `vm status` | `pmx vm status <vmid\|name> [--json\|--table]` | — |
| `vm autostart` | `pmx vm autostart [vmid\|name] [--json\|-j\|--table\|-t] [--explain] [--show-native]` | — |
| `vm next-id` | `pmx vm next-id [--json\|--table]` | — |
| `vm network` | `pmx vm network <vmid\|name> [--table\|-t\|--json\|-j] [--ipv4\|-4\|--ipv6\|-6] [--all\|--include-loopback]` | `vm net`, `net`, `network` |
| `vm network adapters` | `pmx vm network adapters <vmid\|name> [--table\|-t\|--json\|-j]` | `vm nic`, `vm net adapters`, `net adapters`, `network adapters` |
| `vm network addresses` | `pmx vm network addresses <vmid\|name> [--table\|-t\|--json\|-j] [--ipv4\|-4\|--ipv6\|-6] [--all\|--include-loopback]` | `vm ip`, `vm net addresses`, `net addresses`, `network addresses` |
| `vm network stats` | `pmx vm network stats <vmid\|name> [--table\|-t\|--json\|-j]` | `vm net stats`, `net stats`, `network stats` |
| `vm network list` | `pmx vm network list [--table\|-t\|--json\|-j] [--ipv4\|-4\|--ipv6\|-6] [--all\|--include-loopback]` | `vm net list`, `net list`, `network list` |
| `vm clone` | `pmx vm clone <template-name\|vmid> <dns-name> [--pool <pool>]`<br>`pmx vm clone <template-name\|vmid> <new-vmid> <dns-name> [--pool <pool>]`<br>`pmx vm clone --source <template-name\|vmid> --name <dns-name> [--new-vmid <auto\|id>] [--pool <pool>]`<br>`All forms accept [--full] [--cores N] [--memory <size>] [--grow-by <size>] [--start] [--first-boot-setup] [--show] [--dry-run] [--explain] [--show-native] [--json\|--table]`<br>`Aliases --source-vmid for --source and --vmid for --new-vmid. Omit the target ID to use the next free one.` | — |
| `vm first-boot status` | `pmx vm first-boot status <vmid> [--json]` | — |
| `vm first-boot cancel` | `pmx vm first-boot cancel <vmid> [--dry-run] [--json]` | — |
| `vm cpu set` | `pmx vm cpu set <vmid\|name> --cores <number> [--dry-run]`<br>`pmx vm cpu set <vmid\|name> <number> [--dry-run]`<br>`Compatibility: pmx vm set-cpu accepts the same arguments.` | `vm cpu`, `vm set-cpu` |
| `vm memory set` | `pmx vm memory set <vmid\|name> --size <MiB\|GiB\|TiB> [--dry-run]`<br>`pmx vm memory set <vmid\|name> <size> [--dry-run]`<br>`Compatibility: pmx vm set-memory accepts the same arguments.` | `vm memory`, `vm set-memory` |
| `disk list` | `pmx disk list --vm <vmid\|name> [--json\|--table]`<br>`pmx disk list <vmid\|name> [--json\|--table]` | — |
| `disk grow` | `pmx disk grow <vmid\|name> <size> [--dry-run]`<br>`pmx disk grow <vmid\|name> <slot> <size> [--dry-run]`<br>`pmx disk grow --vm <vmid\|name> --disk <slot> --to <size> [--dry-run]` | — |
| `vm start` | `pmx vm start <vmid\|name> [--dry-run]` | `start` |
| `vm shutdown` | `pmx vm shutdown <vmid\|name> [--dry-run]` | `shutdown` |
| `snapshot list` | `pmx snapshot list --vm <vmid\|name> [--json\|--table]`<br>`pmx snapshot list <vmid\|name> [--json\|--table]` | — |
| `snapshot create` | `pmx snapshot create --vm <vmid\|name> --name <snapshot> [--dry-run]`<br>`pmx snapshot create <vmid\|name> <snapshot> [--dry-run]` | — |
| `vm network status` | `pmx net status [--json\|--table] [--no-probe]`<br>`pmx net <vm> status`<br>`pmx network --all status` | `vm net status`, `net status`, `network status` |
| `vm rename` | `pmx vm rename <vm> <name> [--dry-run] [--explain] [--show-native]` | — |
| `tree` | `pmx tree [--json\|-j\|--table\|-t] [--explain] [--show-native]` | — |
| `pool list` | `pmx pool list [--json\|-j\|--table\|-t] [--explain] [--show-native]` | — |
| `pool status` | `pmx pool status <pool> [--json\|-j\|--table\|-t] [--explain] [--show-native]` | — |
| `pool create` | `pmx pool create <pool> [--dry-run] [--explain] [--show-native]` | — |
| `pool move` | `pmx pool move <vm> <pool> [--dry-run] [--explain] [--show-native]` | — |
| `id` | `pmx id [--live] [--json\|-j\|--table\|-t] [--register <name>]` | — |
| `id <number>` | `pmx id <number> [--live] [--json\|-j\|--table\|-t] [--register <name>]` | — |
| `id <first>-<last>` | `pmx id <first>-<last> [--live] [--json\|-j\|--table\|-t] [--register <name>]` | — |
| `id <project>` | `pmx id <project> [--live] [--json\|-j\|--table\|-t] [--register <name>]` | — |
| `id add` | `pmx id add [--register <name>]` | — |
| `id add <first>-<last> <project>` | `pmx id add <first>-<last> <project> [--register <name>]` | — |
| `id add <number> <name>` | `pmx id add <number> <name> [--register <name>]` | — |
| `id edit <number>` | `pmx id edit <number> [--register <name>]` | — |
| `id edit <first>-<last>` | `pmx id edit <first>-<last> [--register <name>]` | — |
| `id remove <number>` | `pmx id remove <number> [--register <name>]` | — |
| `id remove <first>-<last>` | `pmx id remove <first>-<last> [--register <name>]` | — |
| `id next <project>` | `pmx id next <project> [--json\|-j\|--table\|-t] [--register <name>]` | — |
| `id export <file>` | `pmx id export <file> [--register <name>]` | — |
| `id import <file>` | `pmx id import <file> [--register <name>]` | — |
| `console` | `pmx console` | — |
| `console <vmid>` | `pmx console <vmid>` | — |
| `console <name>` | `pmx console <name>` | — |
| `console --check` | `pmx console --check` | — |
| `zfs status` | `pmx zfs status <pool>` | — |
| `zfs candidates` | `pmx zfs candidates <pool>` | — |
| `zfs plan` | `pmx zfs plan <pool>` | — |
| `zfs apply` | `pmx zfs apply <plan-id>` | — |
| `zfs verify` | `pmx zfs verify <plan-id>` | — |
| `dashboard` | `pmx` | — |
| `guests` | `pmx guests` | — |
| `guest` | `pmx guest [vmid\|name]` | — |
| `pools` | `pmx pools` | — |
| `storage` | `pmx storage` | — |
| `updates` | `pmx updates` | — |
| `disks` | `pmx disks` | — |
| `disk` | `pmx disk [device\|serial] [-Full]` | `disk <device\|serial> smart` |
| `disk test` | `pmx disk <device\|serial> test short\|long`<br>`Compatibility: extended is accepted as an alias of long.` | — |
| `disk report` | `pmx disk <device\|serial> report [-Write]`<br>`Compatibility: evidence is accepted as an alias of report.` | `disk <device\|serial> evidence` |
| `disk capacity-test` | `pmx disk <device\|serial> capacity-test`<br>`pmx disk <device\|serial> capacity-test -Destroy` | — |
| `guest <vm> access` | `pmx guest <vm> access [--json\|-j\|--table\|-t]` | — |
| `guest <vm> link` | `pmx guest <vm> link <srv-alias> [--dry-run]` | — |
| `guest <vm> unlink` | `pmx guest <vm> unlink [--dry-run]` | — |
| `guest <vm> whoami` | `pmx guest <vm> whoami [--json\|-j\|--table\|-t] [--via ssh\|agent]` | — |
| `guest <vm> os` | `pmx guest <vm> os [--json\|-j\|--table\|-t] [--via ssh\|agent]` | — |
| `guest <vm> uptime` | `pmx guest <vm> uptime [--json\|-j\|--table\|-t] [--via ssh\|agent]` | — |
| `guest <vm> health` | `pmx guest <vm> health [--json\|-j\|--table\|-t]` | — |
| `guest <vm> storage` | `pmx guest <vm> storage [--json\|-j\|--table\|-t]` | — |
| `guest <vm> network` | `pmx guest <vm> network [--json\|-j\|--table\|-t] [--via ssh\|agent]` | — |
| `guest <vm> ports` | `pmx guest <vm> ports [--json\|-j\|--table\|-t]` | — |
| `guest <vm> failed` | `pmx guest <vm> failed [--json\|-j\|--table\|-t]` | — |
| `guest <vm> hostname` | `pmx guest <vm> hostname [--json\|-j\|--table\|-t] [--via ssh\|agent]` | — |
| `guest <vm> hostname check` | `pmx guest <vm> hostname check [--json\|-j\|--table\|-t] [--via ssh\|agent]`<br>`pmx guest --all hostname check [--json\|--table]` | — |
| `guest <vm> ssh fingerprint` | `pmx guest <vm> ssh fingerprint --via agent [--json\|-j\|--table\|-t]` | — |
| `guest <vm> hostname set` | `pmx guest <vm> hostname set <name> [--dry-run]` | — |
| `guest <vm> hostname sync` | `pmx guest <vm> hostname sync [--dry-run]`<br>`pmx guest <vm> hostname sync --via agent --dry-run`<br>`pmx guest <vm> hostname sync --via agent` | — |
| `guest <vm> service list` | `pmx guest <vm> service list [--json\|-j\|--table\|-t]` | — |
| `guest <vm> service status` | `pmx guest <vm> service status <unit> [--json\|-j\|--table\|-t]` | — |
| `guest <vm> service logs` | `pmx guest <vm> service logs <unit> [--lines N] [--json\|-j\|--table\|-t]` | — |
| `guest <vm> service start` | `pmx guest <vm> service start <unit> [--dry-run]` | — |
| `guest <vm> service stop` | `pmx guest <vm> service stop <unit> [--dry-run]` | — |
| `guest <vm> service restart` | `pmx guest <vm> service restart <unit> [--dry-run]` | — |
| `guest <vm> service reload` | `pmx guest <vm> service reload <unit> [--dry-run]` | — |
| `guest <vm> service enable` | `pmx guest <vm> service enable <unit> [--dry-run]` | — |
| `guest <vm> service disable` | `pmx guest <vm> service disable <unit> [--dry-run]` | — |
| `guest <vm> user list` | `pmx guest <vm> user list [--json\|-j\|--table\|-t]` | — |
| `guest <vm> user show` | `pmx guest <vm> user show <user> [--json\|-j\|--table\|-t]` | — |
| `guest <vm> user add` | `pmx guest <vm> user add <user> [--dry-run]` | — |
| `guest <vm> user password` | `pmx guest <vm> user password [user] [--dry-run]` | — |
| `guest <vm> user reset-password` | `pmx guest <vm> user reset-password <user> [--dry-run]` | — |
| `guest <vm> user lock` | `pmx guest <vm> user lock <user> [--dry-run]` | — |
| `guest <vm> user unlock` | `pmx guest <vm> user unlock <user> [--dry-run]` | — |
| `guest <vm> docker list` | `pmx guest <vm> docker list [--json\|-j\|--table\|-t]` | — |
| `guest <vm> docker status` | `pmx guest <vm> docker status <container> [--json\|-j\|--table\|-t]` | — |
| `guest <vm> docker ports` | `pmx guest <vm> docker ports <container> [--json\|-j\|--table\|-t]` | — |
| `guest <vm> docker diagnose` | `pmx guest <vm> docker diagnose <container> [--json\|-j\|--table\|-t]` | — |
| `guest <vm> docker logs` | `pmx guest <vm> docker logs <container> [--lines N] [--json\|-j\|--table\|-t]` | — |
| `guest <vm> docker start` | `pmx guest <vm> docker start <container> [--dry-run]` | — |
| `guest <vm> docker stop` | `pmx guest <vm> docker stop <container> [--dry-run]` | — |
| `guest <vm> docker restart` | `pmx guest <vm> docker restart <container> [--dry-run]` | — |
| `guest <vm> updates` | `pmx guest <vm> updates [--json\|-j\|--table\|-t]` | — |
| `guest <vm> upgrade` | `pmx guest <vm> upgrade [--dry-run]` | — |
