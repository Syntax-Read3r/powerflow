# v5.7.0 investigation · 20 December 2026

## Baseline and reproduction

The checkout starts at v5.6.0 (0597ad6). The comparison uses the checkout in fresh PowerShell processes with disposable inventory and blocked transports. The handoff describes a CLI. Authentication, keys and server policy remain unchanged.

- Both `pmx vm clone 900 lab-web --start --dry-run` and the equivalent setup-only preview failed with “unknown option”. `pmx vm first-boot status 4102` failed with “Unknown VM action”.
- In the pool fixture, `pmx vm clone 900 4102 lab-web --vmid 5100 --dry-run` silently planned 4102. Positional assignment in vm-change overwrites a named target. Reject mixed identifiers and Boolean values before resolving a connection.
- The actual v5.6.0 handoff and code cover pool-aware cloning, manual hostname synchronisation and public key inspection. There is no first-start hook, protected record, worker, status or cancellation path to reuse. Calling the interactive guest command from the client would lose the operation on disconnect and risk repeating it on reboot.
- The existing clone plan compares disk identity independently of free-space fluctuations. Its cluster check runs only with a pool. The configure loop can accept a changed VM with the same ID and reads each edited value in isolation. A successful clone reply establishes neither the guest identity nor the power result. Inventory can lag the owner. The JSON path misses early refusals and mixes host progress with results.
- Tracing the real disk model revealed two growth defects. The original fixture alone supplied a Growable flag. The dispatch path also passed an absolute byte count to an adapter that expects a positive delta. Use the shared disk selector, check capacity including growth, and separate the native delta from the final size check.
- The existing Debian file planner rejects a short name paired with its fully qualified form. The fixed guest script already seals the input, backs up both files and checks a reviewed output hash. Preserve that protection and add a narrow, unambiguous suffix case for the worker. Public fingerprint evidence must be present, stable and unique among known jobs before reporting success.

## Design decisions

Keep one approval in vm-change. Bind cluster, source digest, target, disk capacity including requested growth, ordered settings and independent intents in clone-plan. Re-read identity, direct pool placement, digest and owner power at each boundary. A lost mutation reply permits observation only. Keep the clone and report what is known. Leave ordinary start and stopped clone behaviour available without host installation.

Use the [Proxmox post-start hook](https://github.com/proxmox/pve-docs/blob/master/examples/guest-example-hookscript.pl), [digest guarded qm configuration](https://github.com/proxmox/pve-docs/blob/master/generated/qm.1-synopsis.adoc) and a [transient systemd service](https://man7.org/linux/man-pages/man1/systemd-run.1.html). Require an explicit administrator installation on the owner, a fixed root-controlled snippet and a private local job store. Claim a job durably before dispatch. Bind it to the VM UUID, configuration, owner and QEMU process lifetime. Fail closed on stale records, ambiguous storage, drift, timeout or a repeated boot. Keep status read-only. Cancellation must disarm before detaching the reviewed hook.

Only the worker runs the existing guest-agent checks and guarded rename. The client follows one job, redacts transport details and never issues guest commands. Check the snippet with the [Proxmox storage CLI](https://github.com/proxmox/pve-docs/blob/master/generated/pvesm.1-synopsis.adoc). The offline suite exercises the worker with simulated Proxmox commands and disposable guest files. A real two-boot demonstration remains open.
