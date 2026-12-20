# Manage Debian inside a Proxmox VM

Run PowerFlow on your Windows or Linux computer, or on the Proxmox node. The guest uses Debian 13 with systemd and standard SSH tools. The PMX connection manages the hypervisor. A separate, verified `srv` association authenticates to the selected guest.

## Set up a running clone before guest SSH

Use a trusted connection to the owning Proxmox node. The unlocked, running
QEMU VM must have the QEMU Guest Agent enabled and responding. Your Proxmox
account needs guest execution permission. These explicit agent commands can
run with root privileges without a guest IP or saved guest SSH association.

```powershell
pmx guest 4102 hostname check --via agent
pmx guest 4102 ssh fingerprint --via agent
pmx guest lab-web hostname sync --via agent --dry-run
```

Compare the full Ed25519 SHA256 fingerprint with the SSH client through an
independently trusted path. The key comment can still name the template.
The read supports `--json` and uses only the public host key. It leaves
`known_hosts`, guest links and keys unchanged. A matching fingerprint across
a rename does not establish that the clone has unique keys.

Review the old and new names and the exact `127.0.1.1` edit. Sync requires
a matching guest UUID, a valid Proxmox name, consistent Debian hostnames
and one unambiguous hosts entry. It refuses externally managed files,
including cloud-init evidence, and unsafe file types or permissions.

```powershell
pmx guest 4102 hostname sync --via agent
pmx guest 4102 hostname check --via agent
pmx guest 4102 ssh fingerprint --via agent
```

After confirmation PowerFlow rechecks the VM, files and available host key.
It backs up both files in a private directory under `/var/backups`, replaces
the reviewed hosts file atomically and calls `hostnamectl set-hostname`.
It checks both names, both files, local resolution and available key evidence
again. A consistent repeat needs no backup. A changed key requires independent
investigation before SSH. An unavailable key leaves that check unverified.
For partial or uncertain outcomes, inspect the guest console and the reported
recovery path before retrying. PowerFlow never automatically repeats this write.

Bare `hostname sync` still requires verified SSH. The agent supports only
explicit sync to the VM name. It cannot set an arbitrary name or change a fleet.

## Establish and inspect the association

Select the VM's owning node in PMX and create a separate `srv` alias for the guest. The VM configuration needs a valid SMBIOS UUID. The examples below use VM `102` and alias `fixture-guest`. Substitute your VM and alias.

Before linking, check the SSH key from the guest console. For an Ed25519 key, run `ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub` in the guest. On your computer, run `ssh-keygen -F fixture-guest -l` to check the entry saved under the alias in `~/.ssh/known_hosts`. Stop if the entry is missing or its fingerprint differs. An entry under the IP address alone will not match.

PowerFlow checks the saved login and guest identity. If the guest login cannot read the UUID, linking requires an independently verified fingerprint. A changed key, endpoint or VM UUID requires a new verification. Guest SSH uses the default keys or SSH agent and ignores custom SSH configuration files.

```powershell
pmx help
pmx vm show 102
pmx guest 102 access
pmx guest 102 link fixture-guest --dry-run
pmx guest 102 link fixture-guest
pmx guest 102 whoami
pmx guest 102 hostname check
pmx guest 102 hostname sync --dry-run
```

The hostname preview identifies the VM, guest login, existing hostname, proposed name and any required recovery files. External hostname ownership, ambiguous local host mappings and a conflicting name require review. When the preview is correct, the following command prompts before applying and verifying the change.

```powershell
pmx guest 102 hostname sync
pmx guest 102 hostname check
```

The Proxmox display name is independently managed with `pmx vm rename 102 new-lab --dry-run`. Cloud-init name propagation requires review. `pmx guest 102 unlink` removes the local association after confirmation. The original saved `srv` destination remains available.

## Everyday guest administration

```powershell
pmx guest 102 health
pmx guest 102 storage
pmx guest 102 ports
pmx guest 102 service status docker
pmx guest 102 docker list
pmx guest 102 docker diagnose example-app
pmx guest 102 docker restart example-app --dry-run
pmx guest 102 updates
pmx guest 102 upgrade --dry-run
pmx guest --all hostname check
pmx guest 102 user password operator --help
```

`guest 102 hostname check` is available when that shortcut is free. `--json` produces structured read results, `--show-native` describes the native operation, and `--explain` describes its purpose. Logs default to 50 lines and accept `--lines 1` through `--lines 500`. They may contain sensitive application output.

SSH authentication and interactive `passwd` and sudo prompts remain in native tools. Type passwords only into those prompts. Guest reads use the linked login, and privileged operations require the appropriate guest permissions. A password-only login can require more than one authentication prompt for a guarded operation. Agent execution is explicit with `--via agent` on `whoami`, `os`, `uptime`, `network`, `hostname` and `hostname check`. Agent reads may execute with administrator authority and require the Proxmox guest-agent permissions.

A container's health and port publication are independent observations. The diagnosis compares configured and active binding evidence and reports unknown causes without changing services, firewall settings or containers. A package upgrade previews cached metadata, rejects unsafe or stale plans, prompts before execution and checks installed versions. An uncertain operation requires inspecting the guest before trying it again.

Guest setup has [offline regression coverage](plan/v5.6.0/verification.md). Live validation against a disposable Debian guest remains separate.
