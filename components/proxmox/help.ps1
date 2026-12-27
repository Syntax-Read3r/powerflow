# One offline action inventory. Keys are executable routes, never section titles.
function Get-PmxCommandInventory {
    $entries=[ordered]@{}
    foreach ($form in @(
        @('config show','pmx config show [--json|--table]','Show saved PMX policy and aliases.','pmx config show'),
        @('config set','pmx config set <setting> <value>','Save one PMX setting.','pmx config set transport ssh'),
        @('config reset','pmx config reset <setting|all>','Restore one or all PMX defaults.','pmx config reset output'),
        @('config validate','pmx config validate','Check the selected transport and node.','pmx config validate')
    )) {
        $entries[$form[0]]=[pscustomobject]@{Purpose=$form[2];Syntax=$form[1];Example=$form[3];Native='PowerFlow settings and transport checks'
            Safety=$(if ($form[0] -match 'set|reset') { 'Changes local settings. Use saved aliases only.' } else { 'Read only.' })}
    }
    $entries['discover'] = [pscustomobject]@{
        Purpose = 'Discover real nodes, VM storage, bridges, VMIDs, templates, and the next free ID.'
        Syntax = @('pmx discover [--json|--table]', 'pmx config discover [--json|--table]')
        Example = @('pmx discover', 'pmx discover --json')
        Native = @('pvesh get /version', 'pvesh get /nodes', 'pvesh get /nodes/<node>/storage', 'pvesh get /nodes/<node>/network --type any_bridge', 'pvesh get /cluster/resources --type vm', 'pvesh get /cluster/nextid')
        Safety = 'Green. Structured read-only queries.'
    }
    $entries['node status'] = [pscustomobject]@{
        Purpose = 'Show the selected Proxmox node status.'
        Syntax = @('pmx node status [--json|--table]')
        Example = @('pmx node status')
        Native = @('pvesh get /nodes/<node>/status')
        Safety = 'Green. Read only.'
    }
    $entries['storage list'] = [pscustomobject]@{
        Purpose = 'List active VM-image storage and available capacity.'
        Syntax = @('pmx storage list [--json|--table]')
        Example = @('pmx storage list')
        Native = @('pvesh get /nodes/<node>/storage --content images --enabled 1')
        Safety = 'Green. Read only.'
    }
    $entries['vm list'] = [pscustomobject]@{
        Purpose = 'List QEMU virtual machines and templates.'
        Syntax = @('pmx vm list [--json|--table]')
        Example = @('pmx vm list')
        Native = @('pvesh get /cluster/resources --type vm')
        Safety = 'Green. Read only; LXC rows are excluded from this view.'
    }
    $entries['vm show'] = [pscustomobject]@{
        Purpose = 'Show configuration and current status for one VM.'
        Syntax = @('pmx vm show <vmid|name> [--json|--table]')
        Example = @('pmx vm show 101', 'pmx vm show docker-host')
        Native = @('pvesh get /nodes/<node>/qemu/<vmid>/config --current 1', 'pvesh get /nodes/<node>/qemu/<vmid>/status/current')
        Safety = 'Green. Read only.'
    }
    $entries['vm config'] = [pscustomobject]@{
        Purpose='Inspect CPU, memory, startup, all boot devices, project, agent settings, NICs and media.'
        Syntax='pmx vm config [vmid|name] [--current] [--json|--table] [--explain] [--show-native]'
        Example=@('pmx vm config 102','pmx vm config lab-web --current --json')
        Native='qm config <vmid> [--current 1] and separate status and cluster inventory reads'
        Safety='Read only. Includes pending edits by default. --current excludes them. No guest probe. Omit the VM to pick one.'
    }
    $entries['vm disks'] = [pscustomobject]@{
        Purpose = 'List one VM virtual disks. Convenience route for pmx disk list --vm.'
        Syntax = @('pmx vm disks [vmid|name] [--json|--table]')
        Example = @('pmx vm disks 102', 'pmx vm disks')
        Native = @('qm config <vmid>')
        Safety = 'Green. Read only. A bare call opens the VM picker.'
    }
    $entries['vm status'] = [pscustomobject]@{
        Purpose = 'Show current power and runtime status for one VM.'
        Syntax = @('pmx vm status <vmid|name> [--json|--table]')
        Example = @('pmx vm status debian13-lab', 'pmx vm status 101')
        Native = @('pvesh get /nodes/<node>/qemu/<vmid>/status/current')
        Safety = 'Green. Read only.'
    }
    $entries['vm autostart'] = [pscustomobject]@{
        Purpose = 'Check whether Proxmox is set to start a VM when its host boots.'
        Syntax = @('pmx vm autostart [vmid|name] [--json|-j|--table|-t] [--explain] [--show-native]')
        Example = @('pmx vm autostart 102', 'pmx vm autostart video-demo --explain', 'pmx vm autostart 102 -j')
        Native = @('pvesh get /nodes/<node>/qemu/<vmid>/config (equivalent to qm config <vmid>)',
            'pvesh get /nodes/<node>/qemu/<vmid>/status/current', 'pvesh get /cluster/status',
            'systemctl is-enabled pve-guests.service (on the VM owner only)')
        Safety = 'Green. Read only. No guest login, settings change, start or reboot.'

        Story = @('Missing onboot defaults to off. Missing startup uses the normal order and timings.',
            'The delay follows this VM and affects the next guest. High availability can manage startup separately.')
    }
    $entries['vm next-id'] = [pscustomobject]@{
        Purpose = 'Ask Proxmox for the next available VMID.'
        Syntax = @('pmx vm next-id [--json|--table]')
        Example = @('pmx vm next-id')
        Native = @('pvesh get /cluster/nextid')
        Safety = 'Green. The returned ID is not reserved until clone succeeds.'
    }
    $entries['vm network'] = [pscustomobject]@{
        Purpose = 'Show configured adapters, VM-reported addresses, agent status, and a primary address candidate.'
        Syntax = @(
            'pmx vm network <vmid|name> [--table|-t|--json|-j] [--ipv4|-4|--ipv6|-6] [--all|--include-loopback]'
        )
        Example = @('pmx vm network docker-host', 'pmx vm net 102 -4')
        Native = @('PowerFlow translates this into separate configured and VM-reported reads. Add --show-native to reveal those translations.')
        Safety = 'Green. Read only; unavailable VM-agent data never triggers a fallback scan or configuration change.'
    }
    $entries['vm network adapters'] = [pscustomobject]@{
        Purpose = 'Show virtual network hardware configured for one VM.'
        Syntax = @('pmx vm network adapters <vmid|name> [--table|-t|--json|-j]')
        Example = @('pmx vm network adapters 102', 'pmx vm nic docker-host -j')
        Native = @('Add --show-native to reveal the translated Proxmox configuration read.')
        Safety = 'Green. Read only and available for stopped VMs and templates.'
    }
    $entries['vm network addresses'] = [pscustomobject]@{
        Purpose = 'Show addresses currently reported from inside one running VM.'
        Syntax = @(
            'pmx vm network addresses <vmid|name> [--table|-t|--json|-j] [--ipv4|-4|--ipv6|-6] [--all|--include-loopback]'
        )
        Example = @('pmx vm network addresses 102', 'pmx vm ip docker-host -4')
        Native = @('Add --show-native to reveal the translated VM-agent read.')
        Safety = 'Green. Read only; reports agent availability and never infers addresses from ARP, DNS, DHCP, or scans.'
    }
    $entries['vm network stats'] = [pscustomobject]@{
        Purpose = 'Show receive/transmit counters reported for a running VM network interface.'
        Syntax = @('pmx vm network stats <vmid|name> [--table|-t|--json|-j]')
        Example = @('pmx vm network stats 102', 'pmx vm net stats docker-host -j')
        Native = @('Add --show-native to reveal the translated VM-agent read.')
        Safety = 'Green. Read only; missing counters remain unavailable rather than becoming zero.'
    }
    $entries['vm network list'] = [pscustomobject]@{
        Purpose = 'Summarize configured adapters, primary IPv4 addresses, and agent state across QEMU VMs.'
        Syntax = @('pmx vm network list [--table|-t|--json|-j] [--ipv4|-4|--ipv6|-6] [--all|--include-loopback]')
        Example = @('pmx vm network list', 'pmx vm net list -j')
        Native = @('Add --show-native in JSON mode to reveal each allow-listed translated read.')
        Safety = 'Green. Read only; one unavailable VM agent does not abort the inventory.'
    }
    $entries['vm clone'] = [pscustomobject]@{
        Purpose='Create a full independent copy. Leave it stopped by default. Choose an existing resource pool by exact ID.'
        Syntax=@('pmx vm clone <template-name|vmid> <dns-name> [--pool <pool>]',
            'pmx vm clone <template-name|vmid> <new-vmid> <dns-name> [--pool <pool>]',
            'pmx vm clone --source <template-name|vmid> --name <dns-name> [--new-vmid <auto|id>] [--pool <pool>]',
            'All forms accept [--full] [--cores N] [--memory <size>] [--grow-by <size>] [--start] [--first-boot-setup] [--show] [--dry-run] [--explain] [--show-native] [--json|--table]',
            'Aliases --source-vmid for --source and --vmid for --new-vmid. Omit the target ID to use the next free one.')
        Example=@('pmx vm clone 900 4102 lab-web --pool Web/Demo --dry-run --show-native','pmx vm clone lab-base lab-web --cores 2 --memory 4G --dry-run',
            'pmx vm clone 900 lab-web --pool Web/Demo --start --first-boot-setup --dry-run --show-native')
        Native=@('qm clone <source-vmid> <new-vmid> --name <name> --full 1 [--pool <pool>]','Only after verification with --start, qm start <new-vmid>')
        Safety='Confirm once. Rechecks VMID, template, disk placement and capacity. Direct membership can affect inherited access and backups. A failed follow-up retains the clone. --start alone powers on now without changing autostart. --first-boot-setup alone leaves a stopped VM pending first boot. Setup requires the installed owner helper and guest agent. Both switches start and wait for the Debian hostname and Ed25519 fingerprint.'
    }
    $entries['vm first-boot status'] = [pscustomobject]@{
        Purpose='Read the recorded setup outcome on the VM owner, including any backup location.'
        Syntax='pmx vm first-boot status <vmid> [--json]'
        Example='pmx vm first-boot status 4102'
        Native='Owner helper status'
        Safety='Read only. A later boot never repeats setup.'
    }
    $entries['vm first-boot cancel'] = [pscustomobject]@{
        Change=$true
        Purpose='Disarm a pending job on a stopped VM and detach its hook.'
        Syntax='pmx vm first-boot cancel <vmid> [--dry-run] [--json]'
        Example='pmx vm first-boot cancel 4102 --dry-run'
        Native='Owner helper cancel, then qm set <vmid> --delete hookscript --digest <digest>'
        Safety='Requires confirmation. The VM and any backups remain intact.'
    }
    $entries['vm cpu set'] = [pscustomobject]@{
        Purpose = 'Set cores per socket for one VM.'
        Syntax = @(
            'pmx vm cpu set <vmid|name> --cores <number> [--dry-run]',
            'pmx vm cpu set <vmid|name> <number> [--dry-run]',
            'Compatibility: pmx vm set-cpu accepts the same arguments.'
        )
        Example = @('pmx vm cpu set 102 --cores 4 --dry-run')
        Native = @('qm set <vmid> --cores <number> --digest <sha1>')
        Safety = 'Amber. Shows sockets × cores, confirms, revalidates the digest, and verifies desired config.'
    }
    $entries['vm memory set'] = [pscustomobject]@{
        Purpose = 'Set VM memory with a friendly binary unit.'
        Syntax = @(
            'pmx vm memory set <vmid|name> --size <MiB|GiB|TiB> [--dry-run]',
            'pmx vm memory set <vmid|name> <size> [--dry-run]',
            'Compatibility: pmx vm set-memory accepts the same arguments.'
        )
        Example = @('pmx vm memory set 102 --size 8GiB --dry-run')
        Native = @('qm set <vmid> --memory <MiB> --digest <sha1>')
        Safety = 'Amber. Displays the friendly and native units, confirms, revalidates, and verifies.'
    }
    $entries['disk list'] = [pscustomobject]@{
        Purpose = 'List virtual disks attached to a VM.'
        Syntax = @('pmx disk list --vm <vmid|name> [--json|--table]', 'pmx disk list <vmid|name> [--json|--table]')
        Example = @('pmx disk list --vm 102')
        Native = @('pvesh get /nodes/<node>/qemu/<vmid>/config --current 1')
        Safety = 'Green. Read only. This is separate from pmx disk <physical-selector>.'
    }
    $entries['disk grow'] = [pscustomobject]@{
        Purpose = 'Grow a VM disk to a requested final size.'
        Syntax = @(
            'pmx disk grow <vmid|name> <size> [--dry-run]',
            'pmx disk grow <vmid|name> <slot> <size> [--dry-run]',
            'pmx disk grow --vm <vmid|name> --disk <slot> --to <size> [--dry-run]'
        )
        Example = @('pmx disk grow 102 100GiB --dry-run', 'pmx disk grow docker-host scsi1 3TiB --dry-run')
        Native = @('qm disk resize <vmid> <slot> +<calculated-delta> --digest <sha1>')
        Safety = 'Amber. Automatic selection is allowed only when exactly one eligible disk exists; multiple disks require an explicit slot. Never shrinks. Growing the guest partition/filesystem remains a separate in-guest step.'
    }
    $entries['vm start'] = [pscustomobject]@{
        Purpose = 'Start a stopped VM.'
        Syntax = @('pmx vm start <vmid|name> [--dry-run]')
        Example = @('pmx vm start debian13-lab', 'pmx vm start 101 --dry-run')
        Native = @('qm start <vmid>')
        Safety = 'Amber. Running is a no-op. After Proxmox accepts the start, checks current power state on the VM node and retries briefly before reporting an unconfirmed result.'
    }
    $entries['vm shutdown'] = [pscustomobject]@{
        Purpose = 'Request a graceful ACPI shutdown.'
        Syntax = @('pmx vm shutdown <vmid|name> [--dry-run]')
        Example = @('pmx vm shutdown debian13-lab', 'pmx vm shutdown 101 --dry-run')
        Native = @('qm shutdown <vmid>')
        Safety = 'Amber. Stopped is a no-op. Requests a graceful shutdown and checks current power state on the VM node. An unconfirmed shutdown may still be in progress.'
    }
    $entries['snapshot list'] = [pscustomobject]@{
        Purpose = 'List real snapshots for one VM.'
        Syntax = @('pmx snapshot list --vm <vmid|name> [--json|--table]', 'pmx snapshot list <vmid|name> [--json|--table]')
        Example = @('pmx snapshot list --vm 102')
        Native = @('pvesh get /nodes/<node>/qemu/<vmid>/snapshot')
        Safety = 'Green. The synthetic current row is omitted.'
    }
    $entries['snapshot create'] = [pscustomobject]@{
        Purpose = 'Create a named snapshot for one VM.'
        Syntax = @('pmx snapshot create --vm <vmid|name> --name <snapshot> [--dry-run]', 'pmx snapshot create <vmid|name> <snapshot> [--dry-run]')
        Example = @('pmx snapshot create --vm 102 --name pre-docker --dry-run')
        Native = @('qm snapshot <vmid> <snapshot>')
        Safety = 'Amber. Refuses reserved/duplicate names, confirms, revalidates, and verifies.'
    }
    $entries['vm network status'] = [pscustomobject]@{
        Purpose = 'Show which VMs are running, what addresses their agents report, and which have SSH answering.'
        Syntax = @('pmx net status [--json|--table] [--no-probe]', 'pmx net <vm> status', 'pmx network --all status')
        Example = @('pmx net status', 'pmx net 103 status', 'pmx net status --no-probe')
        Native = @('pvesh get /cluster/resources --type vm', 'qm guest cmd <vmid> network-get-interfaces', 'TCP connect to the reported address')
        Safety = 'Green. Read only. SSH is a TCP connect to one known address; no scanning of any kind.'
    }
    $entries['vm rename']=[pscustomobject]@{Purpose='Change only the Proxmox display name.'; Syntax='pmx vm rename <vm> <name> [--dry-run] [--explain] [--show-native]'
        Example='pmx vm rename 102 lab-web --dry-run'; Native='qm set <vmid> --name <name> --digest <digest>'; Safety='Confirm and recheck the VM and digest. Review cloud-init propagation.'}
    foreach ($item in Get-PmxPoolCatalog) {
        $flags=if ($item.Change) { '[--dry-run]' } else { '[--json|-j|--table|-t]' }
        $entries[$item.Topic]=[pscustomobject]@{Purpose=$item.Purpose;Story=$item.Story;Example=$item.Example;Native=$item.Native
            Syntax="$($item.Syntax) $flags [--explain] [--show-native]";Safety=$item.Safety}
    }
    $entries['tree'].Syntax=@($entries['tree'].Syntax,'pmx tree [--storage] [--memory] [--cpu]','pmx -t[smc] | pmx -c | pmx -t storage | pmx -t -s -m -c')
    $entries['pool move'].Syntax=@($entries['pool move'].Syntax,'pmx pool mv <vm> <pool> [--dry-run] [--explain] [--show-native]')
    $entries['pool move'].Native+=@('Optional creation after review: pvesh create /pools --poolid <pool>')
    foreach ($item in Get-PmxIdCatalog) { $entries[$item.Id]=$item }
    foreach ($form in @(
        @('console','Pick in fzf. Enter selects, Esc cancels.','console'),
        @('console <vmid>','Use the ID. Choose a port if prompted.','console 102'),
        @('console <name>','Use an exact, unique name or use the ID.','console lab-web')
    )) {
        $entries[$form[0]]=[pscustomobject]@{Syntax="pmx $($form[0])";Purpose=$form[1];Example="pmx $($form[2])"
            Native='qm terminal <vmid> --iface <serialN>';Safety='In your own shell, type exit until the login prompt returns, then press Ctrl+O.'}
    }
    $entries['console --check']=[pscustomobject]@{Syntax='pmx console --check';Example='pmx console --check'
        Purpose='Inspect local VMs and templates.'
        Story='Configured means a current socket. Pending additions, changes and removals need a full stop and start. Missing means no socket. Unknown means the read failed.'
        Native='pvesh --noproxy get /nodes/<node>/qemu/<vmid>/pending'
        Safety='Pending-only sockets cannot open. A socket cannot verify a login prompt. This check never starts, restarts or changes a VM.'}
    foreach ($route in Get-PmxZfsHelpRows) {
        $entries["zfs $($route.Verb)"]=[pscustomobject]@{Purpose=$route.Description;Syntax=$route.Syntax;Example=$route.Example;Native=$route.Native;Safety=$route.Safety}
    }
    foreach ($form in @(
        @('dashboard','pmx','Open the local dashboard or selected managed node.','pvesh get /nodes'),
        @('guests','pmx guests','List local virtual machines and containers.','pvesh get /cluster/resources --type vm'),
        @('guest','pmx guest [vmid|name]','Read local guest inventory.','pvesh get /cluster/resources --type vm'),
        @('pools','pmx pools','Inspect storage and ZFS pools. Use pmx pool list for resource groups.','zpool list'),
        @('storage','pmx storage','Show local pools on Proxmox or managed storage elsewhere.','zpool list or pvesh get /nodes/<node>/storage'),
        @('updates','pmx updates','Check pending host updates.','pvesh get /nodes/<node>/apt/update'),
        @('disks','pmx disks','List local physical drives.','lsblk and Proxmox disk inventory'),
        @('disk','pmx disk [device|serial] [-Full]','Inspect one local disk or pick interactively.','smartctl and lsblk')
    )) {
        $entries[$form[0]]=[pscustomobject]@{Purpose=$form[2];Syntax=$form[1];Example=($form[1] -split ' \[')[0];Native=$form[3];Safety='Read only.'}
    }
    $entries['disk'].Syntax=@($entries['disk'].Syntax,'pmx disk [device|serial] [--full]')
    $entries['disk test'] = [pscustomobject]@{
        Purpose = 'Launch a short or long SMART self-test on one physical disk.'
        Syntax = @('pmx disk <device|serial> test short|long', 'Compatibility: extended is accepted as an alias of long.')
        Example = @('pmx disk sda test short')
        Native = @('smartctl -t short|long <stable-device>')
        Safety = 'Amber read/diagnostic operation; does not overwrite disk data.'
        Story = 'Ask the drive firmware to test itself, then inspect its SMART result later.'
    }
    $entries['disk report'] = [pscustomobject]@{
        Purpose = 'Display disk authenticity/health evidence or write a portable bundle.'
        Syntax = @('pmx disk <device|serial> report [-Write]', 'pmx disk <device|serial> report [--write]', 'Compatibility: evidence is accepted as an alias of report.')
        Example = @('pmx disk sda report', 'pmx disk sda report -Write')
        Native = @('smartctl plus filtered kernel/storage evidence collected by the Linux adapter.')
        Safety = 'Green. -Write creates an evidence folder; it does not write to the selected disk.'
        Story = 'Collect the facts needed to diagnose a drive or support an RMA claim.'
    }
    $entries['disk capacity-test'] = [pscustomobject]@{
        Purpose = 'Explain or, with explicit destruction gates, run an F3 raw-capacity test.'
        Syntax = @('pmx disk <device|serial> capacity-test', 'pmx disk <device|serial> capacity-test -Destroy', 'pmx disk <device|serial> capacity-test --destroy')
        Example = @('pmx disk sdz capacity-test')
        Native = @('f3probe --destructive --time-ops <stable-device>')
        Safety = 'Red. -Destroy still requires an empty/idle stable device and an exact typed confirmation.'
        Story = 'Prove whether new media has its advertised capacity only when all existing data is disposable.'
    }
    foreach ($item in Get-PmxGuestCatalog) {
        $flags=if ($item.Effect -eq 'Read') { ' [--json|-j|--table|-t]' } else { ' [--dry-run]' }
        $syntax=@($item.Syntax+$flags)
        $example=$item.Example
        $safety=switch ($item.Effect) {
            Read { 'Read only.' }
            Link { 'Changes only the verified local association. SSH trust is separate.' }
            Change { 'Preview, confirm and recheck the guest and object before a change.' }
        }
        if ($item.Id -eq 'ssh fingerprint') {
            $safety+=' Compare manually with the SSH client. No trust or key changes.'
        } elseif ($item.Id -eq 'hostname sync') {
            $syntax+=@("$($item.Syntax) --via agent --dry-run","$($item.Syntax) --via agent")
            $example=@('pmx guest 102 hostname sync --via agent --dry-run','pmx guest 102 hostname sync --via agent')
            $safety+=' SSH by default. Explicit agent sync runs privileged, backs up both files and verifies names, resolution and the host fingerprint.'
        } elseif ('agent' -in $item.Methods) { $syntax[0]+=' [--via ssh|agent]' }
        if ($item.Id -eq 'hostname check') { $syntax+='pmx guest --all hostname check [--json|--table]' }
        if ($item.Logs) { $safety+=' Default 50 lines, maximum 500. Logs may contain sensitive data.' }
        if ($item.Id -match 'password') { $safety+=' Enter passwords only at the native interactive prompt.' }
        $entries["guest <vm> $($item.Id)"]=[pscustomobject]@{Purpose=$item.Purpose;Syntax=$syntax;Example=$example;Native=$item.Native;Safety=$safety;Change=($item.Effect -ne 'Read')}
    }
    $entries['storage'].Syntax=@($entries['storage'].Syntax)+@('pmx -s')
    $entries['storage'].Example=@($entries['storage'].Example)+@('pmx -s')
    $aliases=@{
        tree=@('-t','-c'); storage=@('-s'); 'pool move'=@('pool mv')
        discover=@('config discover')
        'config show'=@('config'); 'node status'=@('node','status'); 'vm list'=@('vm','list')
        'vm start'=@('start'); 'vm shutdown'=@('shutdown'); 'vm disks'=@('vm disk')
        'vm cpu set'=@('vm cpu','vm set-cpu'); 'vm memory set'=@('vm memory','vm set-memory')
        'vm network'=@('vm net','net','network'); 'vm network adapters'=@('vm nic','vm net adapters','net adapters','network adapters')
        'vm network addresses'=@('vm ip','vm net addresses','net addresses','network addresses')
        'vm network list'=@('vm net list','net list','network list'); 'vm network stats'=@('vm net stats','net stats','network stats')
        'vm network status'=@('vm net status','net status','network status')
        'disk'=@('disk <device|serial> smart'); 'disk report'=@('disk <device|serial> evidence')
    }
    $groupHints=@{}
    foreach ($id in $entries.Keys) {
        $group=switch -Regex ($id) {
            '^(config|discover|node|storage list)' { 'CONNECTION AND DISCOVERY'; break }
            '^vm network' { 'VM NETWORKING'; break }
            '^vm ' { 'VIRTUAL MACHINES'; break }
            '^(snapshot|disk (list|grow))' { 'VIRTUAL DISKS AND SNAPSHOTS'; break }
            '^(tree|pool )' { 'RESOURCE POOLS'; break }
            '^id(?: |$)' { 'Infrastructure register'; break }
            '^console(?: |$)' { 'VM CONSOLES'; break }
            '^zfs ' { 'LOCAL ZFS MIRRORS'; break }
            '^guest <vm>' { 'GUEST OPERATING SYSTEM'; break }
            '^disk' { 'PHYSICAL DISKS'; break }
            default { 'HOST AND PHYSICAL DISKS' }
        }
        $entry=$entries[$id]
        $change=$entry.Change -or $id -in @('config set','config reset','vm clone','vm cpu set','vm memory set','vm rename',
            'vm start','vm shutdown','disk grow','snapshot create','pool create','pool move','disk test','disk report',
            'disk capacity-test','zfs plan')
        if (!$groupHints.ContainsKey($group)) { $groupHints[$group]=Get-PmxHelpGroupHint $group }
        $effect=if ($id -in 'console','console <vmid>','console <name>') { 'SESSION' }
            elseif ($id -eq 'zfs apply') { 'DISABLED' }
            elseif ($id -eq 'disk capacity-test') { 'DESTRUCTIVE' }
            elseif ($change) { 'CHANGE' } else { 'READ' }
        [pscustomobject]@{Id=$id;Group=$group;GroupHint=$groupHints[$group];Effect=$effect;Change=$change;Purpose=$entry.Purpose;Syntax=@($entry.Syntax);Example=@($entry.Example)
            Native=@($entry.Native);Safety=$entry.Safety;Story=$entry.Story;Aliases=@($aliases[$id] | Where-Object { $_ })}
    }
}

function Get-PmxZfsHelpRows {
    $sample = '0123456789abcdef' * 4
    @(
        [pscustomobject]@{ Verb='status'; Syntax='pmx zfs status <pool>'; Description='Inspect mirrors, disks, errors, capacity and the last recorded scan.'
            Example='pmx zfs status labpool'; Native='zpool status -j -P -p, zpool list -Hp'; Safety='Read only.' }
        [pscustomobject]@{ Verb='candidates'; Syntax='pmx zfs candidates <pool>'; Description='List physical disks and explain exclusions. Unknown evidence blocks selection.'
            Example='pmx zfs candidates labpool'; Native='lsblk, pvesh, smartctl, wipefs (inspection only)'; Safety='Read only. Eligibility cannot prove disposability.' }
        [pscustomobject]@{ Verb='plan'; Syntax='pmx zfs plan <pool>'; Description='Pair whole disks explicitly and save a matching preview for 15 minutes.'
            Example='pmx zfs plan labpool'; Native='zpool add -nP -o ashift=<verified> <pool> mirror <id1> <id2> ...'; Safety='Only saves a local plan. No pool change.' }
        [pscustomobject]@{ Verb='apply'; Syntax='pmx zfs apply <plan-id>'; Description='Review a saved plan and check whether its exact pairs are already present.'
            Example="pmx zfs apply $sample"; Native='zpool status -P, zpool list'; Safety='Live apply is disabled. No force or unattended approval. Never retry an uncertain add.' }
        [pscustomobject]@{ Verb='verify'; Syntax='pmx zfs verify <plan-id>'; Description='Compare saved and current membership, partition identities, health and actual capacity.'
            Example="pmx zfs verify $sample"; Native='zpool status -P, zpool list, lsblk'; Safety='Read only, including after expiry. No automatic repair.' }
    )
}

function Get-PmxKnownRoutes {
    $routes=[Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($item in Get-PmxCommandInventory) {
        foreach ($route in @($item.Id)+$item.Aliases) {
            if ($route -eq 'dashboard' -or $route.StartsWith('-')) { continue }
            $spelling=if ($route -match '^disk (test|report|capacity-test)$') { "disk <device|serial> $($Matches[1])" } else { $route }
            [void]$routes.Add($spelling)
            [void]$routes.Add($route.Split(' ')[0])
        }
    }
    @($routes | Sort-Object)
}
function Get-PmxEditDistance {
    param([Parameter(Mandatory)][AllowEmptyString()][string]$A,
          [Parameter(Mandatory)][AllowEmptyString()][string]$B)

    if ($A -ceq $B) { return 0 }
    if (-not $A.Length) { return $B.Length }
    if (-not $B.Length) { return $A.Length }

    $previous = New-Object 'int[]' ($B.Length + 1)
    $current  = New-Object 'int[]' ($B.Length + 1)
    for ($j = 0; $j -le $B.Length; $j++) { $previous[$j] = $j }

    for ($i = 1; $i -le $A.Length; $i++) {
        $current[0] = $i
        for ($j = 1; $j -le $B.Length; $j++) {
            $cost = if ($A[$i - 1] -ceq $B[$j - 1]) { 0 } else { 1 }
            $current[$j] = [Math]::Min([Math]::Min($current[$j - 1] + 1, $previous[$j] + 1), $previous[$j - 1] + $cost)
        }
        [Array]::Copy($current, $previous, $B.Length + 1)
    }
    return $previous[$B.Length]
}

<#
.SYNOPSIS
    The few routes a mistyped word most plausibly meant. Bounded, and often empty.
.DESCRIPTION
    Deliberately stingy. Three rules, in order:

      1. A prefix of a real route ('lis' -> 'list') is the commonest typo and ranks first.
      2. Otherwise the edit distance must be small RELATIVE to the word — one edit for a
         short word, two for a longer one. A flat threshold of 2 makes 'vm' and 'ip' look
         like near-misses for half the catalogue.
      3. At most three, so the answer stays readable.

    Returning nothing is a normal outcome. `pmx zzzz` gets "Run: pmx help", because a
    guess offered with no confidence is noise wearing the costume of help.
#>
function Get-PmxRouteSuggestions {
    param([Parameter(Mandatory)][AllowEmptyString()][string]$Attempted,
          [string[]]$Routes)

    $word = "$Attempted".Trim().ToLowerInvariant()
    if (-not $word) { return @() }
    if (-not $Routes) { $Routes = Get-PmxKnownRoutes }

    # Suggest single-word groups for a single mistyped word; only reach into multi-word
    # routes when the user typed multiple words themselves.
    $wordCount = @($word -split '\s+').Count
    $candidates = @($Routes | Where-Object { @("$_" -split '\s+').Count -eq $wordCount })

    $budget = if ($word.Length -le 4) { 1 } else { 2 }

    $scored = foreach ($route in $candidates) {
        $r = "$route"
        if ($r -ceq $word) { continue }
        $distance = Get-PmxEditDistance -A $word -B $r
        # A prefix is ranked ahead of everything, but only when it is a real head start:
        # a single letter is a prefix of far too much to mean anything.
        $isPrefix = ($word.Length -ge 2 -and $r.StartsWith($word, [StringComparison]::Ordinal))
        if (-not $isPrefix -and $distance -gt $budget) { continue }
        [pscustomobject]@{ Route = $r; Rank = $(if ($isPrefix) { 0 } else { 1 }); Distance = $distance }
    }

    return @($scored | Sort-Object Rank, Distance, Route | Select-Object -First 3 -ExpandProperty Route)
}

<#
.SYNOPSIS
    The unknown-command message, with a suggestion when there is a confident one.
#>
function Write-PmxUnknownCommand {
    param([Parameter(Mandatory)][AllowEmptyString()][string]$Attempted,
          [string]$Prefix = 'pmx')

    # The input is echoed EXACTLY as typed. Normalising it here would hide the very
    # character that caused the miss.
    Write-Host "❌ Unknown $Prefix command '$Attempted'." -ForegroundColor Red

    $suggestions = @(Get-PmxRouteSuggestions -Attempted $Attempted)
    if ($suggestions.Count) {
        Write-Host '   Did you mean:' -ForegroundColor Yellow
        foreach ($s in $suggestions) { Write-Host "     $Prefix $s" -ForegroundColor Cyan }
        # Printed, never run. Nothing below this line executes a suggestion.
        return
    }
    Write-Host "   Run: $Prefix help" -ForegroundColor DarkGray
}

function Get-PmxHelpGroupHint {
    param([string]$Group)
    switch ($Group) {
        'VM CONSOLES' { 'Run as root on the owning Proxmox node. Opening requires an interactive terminal. The guest handles authentication. A socket does not verify a login prompt. If blank or already signed in, press Ctrl+O without typing. Detaching can leave a session signed in. PowerFlow cannot detect an occupied session. Try the private web Console tab if the VM has a display.' }
        'GUEST OPERATING SYSTEM' { 'Use guest <vm> as a shortcut when available. Guest actions support --explain and --show-native. SSH needs a verified guest link. Explicit agent operations can run as root. Never supply passwords as arguments.' }
        'LOCAL ZFS MIRRORS' { 'Run locally on Proxmox. Plan, apply and verify need root. Pick two disks per pair. U undoes, Q cancels, Enter reviews complete pairs and Y saves. Losing one entire mirror can lose the pool. Check independent backups. New disks do not become bootable. Live additions are disabled.' }
        'HOST AND PHYSICAL DISKS' { 'Local Proxmox only except the dashboard and storage shortcuts.' }
        'PHYSICAL DISKS' { 'Local Proxmox only. Check the physical disk identity carefully. Use --full, --write or --destroy on supported actions. Legacy -Full, -Write and -Destroy also work. --destroy can erase data.' }
        'VM NETWORKING' { 'Bare pmx net lists VMs. Network and net are interchangeable. Use --show-native and --explain for detail. Reported addresses do not prove reachability.' }
        'VIRTUAL MACHINES' { 'Omit the selector on show, config, disks, status or autostart to pick a VM. An interactive terminal and fzf are required.' }
        'Infrastructure register' { 'The register is local. Use --live for a fresh comparison. The next ID is checked against Proxmox and is never reserved.' }
        'RESOURCE POOLS' { 'pmx pool groups guests. pmx pools inspects host storage. A parent can contain several subgroups.' }
    }
}

function Show-PmxHelp {
    param([int]$Width=(Get-PmxTextWidth))
    $Width=[Math]::Max(32,$Width)
    $view=Get-PFView -Width $Width
    Write-PFLine '⚡ PMX HELP · PowerFlow' Heading $view
    foreach ($line in @(
        '<value> required · [value] optional · | alternatives. VM selectors accept a VMID or unique name.',
        'READ inspects. SESSION opens a terminal. CHANGE can write. --dry-run previews without applying. --show-native describes the native operation.',
        '--json or --table overrides the saved output. --explain adds guidance where supported. -h, --help and /? always show this page.',
        'Use srv to connect to the owning node first for local commands. Saved targets never imply guest SSH access.'
    )) { foreach ($part in Format-PmxWrappedLine $line $Width) { Write-Host $part } }
    $groups=Get-PmxCommandInventory | Group-Object Group
    foreach ($group in $groups) {
        Write-Host ''
        Write-PFLine $group.Name Heading $view
        $hint=$group.Group[0].GroupHint
        if ($hint) { foreach ($part in Format-PmxWrappedLine $hint $Width) { Write-PFRun $part Warning $view } }
        foreach ($item in $group.Group) {
            $effect=switch ($item.Effect) {
                'DISABLED' { 'READ  Live changes disabled.' }
                'DESTRUCTIVE' { 'CHANGE  Destructive with --destroy.' }
                default { $item.Effect }
            }
            $lines=@(
                foreach ($form in $item.Syntax) { Format-PmxWrappedLine $form $Width }
                if ($item.Aliases.Count) { Format-PmxWrappedLine ('Also  '+(($item.Aliases | ForEach-Object { "pmx $_" }) -join ' · ')) $Width '    ' '      ' }
                Format-PmxWrappedLine "$effect  $($item.Purpose)" $Width '    ' '      '
                if ($item.Story) { Format-PmxWrappedLine ($item.Story -join ' ') $Width '    ' '      ' }
                Format-PmxWrappedLine ('Try  '+($item.Example -join ' · ')) $Width '    ' '      '
                Format-PmxWrappedLine ('Native  '+($item.Native -join ' · ')) $Width '    ' '      '
                if ($item.Safety -notin 'Read only.','Green. Read only.') { Format-PmxWrappedLine $item.Safety $Width '    ' '      ' }
            )
            Write-Host ''
            if (!$view.Color) { Write-Host ($lines -join [Environment]::NewLine); continue }
            $role='Command'
            foreach ($line in $lines) {
                if ($line -match '^    (Also|Try)  ') { $role='Example' }
                elseif ($line -match '^    (READ|SESSION|CHANGE)  ') {
                    $role=switch ($item.Effect) { READ {'Body'} SESSION {'Body'} CHANGE {'Warning'} default {'Danger'} }
                } elseif ($line -match '^    Native  ') { $role='Secondary' }
                elseif ($role -eq 'Secondary' -and $line -match '^    \S') { $role='Warning' }
                Write-PFRun $line $role $view
            }
        }
        if ($group.Name -eq 'Infrastructure register') {
            Write-Host ''
            foreach ($option in @(
                '--live compares overview, number, interval or project with fresh inventory. Example  pmx id 4101 --live',
                '--json or -j returns one document for these reads and next. --table or -t forces text. Example  pmx id --json',
                '--register <name> selects a local register on any form. A name alone never authorises a connection. Example  pmx id 4101 --register ''Example lab''',
                '--help, -h or /? prints this page before any action. Example  pmx id remove --help',
                'Quote names and paths containing spaces. Use a full path for projects named like actions. Local entry and edits never contact Proxmox.'
            )) { foreach ($line in Format-PmxWrappedLine $option $Width '    ' '      ') { Write-Host $line } }
        }
    }
}
# Global help groups share IDs with the native reference. No session is needed.
function Get-PmxHelpTopics {
    param($Rows)
    $topics=[ordered]@{
        host='View the dashboard, node and updates';console='Check or open a VM serial console'
        vm='Inspect, clone or manage virtual machines';guest='Work inside a guest operating system'
        network='Inspect VM adapters, addresses and traffic';pool='Group guests by project and inspect usage'
        id='Plan VM IDs and ranges';config='Manage connections and discovery'
        storage='Check storage capacity and host pools';disk='Inspect drives and virtual disks'
        snapshot='List or create VM snapshots';zfs='Check local mirrors and expansion plans'
    }
    $headings=@{
        host='Host commands';console='VM console';vm='Virtual machines';guest='Guest operating system'
        network='Networking';pool='Resource pools';id='Infrastructure register';config='Configuration'
        storage='Storage';disk='Disks';snapshot='Snapshots';zfs='ZFS mirrors'
    }
    $byTopic=@{}
    foreach ($row in $Rows) {
        if ($row.Id -notlike 'pmx:*') { continue }
        $id=$row.Id.Substring(4)
        $key=switch -Regex ($id) {
            '^(dashboard|node status|updates)$' { 'host';break }
            '^vm network' { 'network';break }
            '^(tree|pool )' { 'pool';break }
            '^(storage|pools)' { 'storage';break }
            '^discover' { 'config';break }
            '^guest' { 'guest';break }
            '^disk' { 'disk';break }
            default { $id.Split(' ')[0] }
        }
        $byTopic[$key]+=@($row)
    }
    foreach ($key in $topics.Keys) {
        if ($byTopic[$key]) { [pscustomobject]@{Key=$key;Title=$topics[$key];Heading=$headings[$key];Direct=($key -eq 'host');Rows=$byTopic[$key]} }
    }
}

function Get-PmxFocusHeading {
    param([string]$Id)
    switch -Regex ($Id) {
        '^pmx:guest <vm> (access|link|unlink)$' { 'Guest access'; break }
        '^pmx:guest <vm> (ssh|hostname)' { 'Identity'; break }
        '^pmx:guest <vm> service ' { 'Services'; break }
        '^pmx:guest <vm> user ' { 'Users'; break }
        '^pmx:guest <vm> docker ' { 'Containers'; break }
        '^pmx:guest <vm> (updates|upgrade)$' { 'Updates'; break }
        '^pmx:guest <vm> ' { 'Inspect the guest'; break }
        '^pmx:guests?$' { 'Local inventory'; break }
        '^pmx:disk (list|grow)$' { 'Virtual disks'; break }
        '^pmx:disk' { 'Physical drives'; break }
        '^pmx:vm clone$' { 'Clone a template'; break }
        '^pmx:vm first-boot' { 'First boot'; break }
        '^pmx:vm (cpu|memory|start|shutdown|rename)' { 'Change a VM'; break }
        '^pmx:(tree|pool list|pool status)$' { 'Inspect resource pools'; break }
        '^pmx:pool ' { 'Manage membership'; break }
    }
}

function Show-PmxHelpFocus {
    param($Topics,[string]$Topic,[string]$Root,$View)
    if (!$Topic) {
        Show-PFHelpModule pmx Proxmox $Topics $View $Root 'pmx help' console 'Connect and leave safely'
        return
    }
    $selected=$Topics | Where-Object Key -eq $Topic
    if (!$selected) { return }
    Write-PFHeading "PowerFlow / Proxmox / $($selected.Heading)" $View $script:PowerFlowOS
    if ($Topic -eq 'console') {
        Write-PFLine 'Open a VM serial console on its Proxmox node.' Body $View
        Write-Host ''
        Write-PFLine 'Before connecting' Heading $View
        Write-PFInstruction 'Run as root on the owning Linux node. The guest handles login.' $View
        Write-PFInstruction 'The VM must be running, unlocked and have an active serial socket.' $View
        Write-Host ''
        Write-PFLine 'Check first' Heading $View
        $check=$selected.Rows | Where-Object Effect -eq READ
        Write-PFPair $check.Name "$($check.Effect)  $($check.Synopsis)" 28 $View
        Write-PFInstruction $check.Note $View Warning
        Write-Host ''
        Write-PFLine 'Open a session in an interactive terminal' Heading $View
        foreach ($row in $selected.Rows) {
            if ($row.Effect -eq 'SESSION') { Write-PFPair $row.Example "$($row.Effect)  $($row.Synopsis)" 28 $View }
        }
        Write-Host ''
        Write-PFLine 'Leave safely' Heading $View
        Write-PFInstruction 'In your shell, type exit until the login prompt returns, then press Ctrl+O.' $View
        Write-PFInstruction 'Ctrl+O can leave you signed in. PowerFlow cannot detect an occupied session.' $View Warning
        Write-PFInstruction 'Blank screen or someone already signed in? Press Ctrl+O without typing.' $View Warning
    } else {
        Write-PFLine $selected.Title Body $View
        $seen=@{}
        $last=''
        foreach ($row in $selected.Rows) {
            $heading=Get-PmxFocusHeading $row.Id
            if ($heading -and $heading -ne $last) {
                Write-Host ''
                Write-PFLine $heading Heading $View
                $last=$heading
            }
            if ($row.GroupHint -and !$seen[$row.Group]) {
                Write-PFInstruction $row.GroupHint $View Warning
                $seen[$row.Group]=$true
            }
            Write-Host ''
            foreach ($form in $row.Syntax) { Write-PFLine $form Command $View '  ' '    ' }
            if ($row.Aliases.Count) { Write-PFLine ('Also  '+($row.Aliases -join ', ')) Example $View '    ' '      ' }
            $role=switch ($row.Effect) { READ {'Body'} CHANGE {'Warning'} default {'Danger'} }
            Write-PFLine "$($row.Effect)  $($row.Synopsis)" $role $View '    ' '    '
            if ($row.Note -and $row.Note -notin 'Read only.','Green. Read only.') {
                Write-PFLine $row.Note $role $View '    ' '    '
            }
        }
        if ($Topic -eq 'snapshot') { Write-PFInstruction 'Keep an independent backup. A snapshot alone cannot protect against loss of the storage.' $View Warning }
    }
    Write-PFHelpFooter @("$Root -h pmx",'pmx help',"$Root help") $View
}
