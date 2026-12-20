# v5.7.0 verification · 20 December 2026

**Offline acceptance passed. Live acceptance remains open.** The checkout supplied a CLI handoff. The comparison covered PMX commands, review text, help, persisted jobs and JSON. No browser or desktop interface changed.

The [rendered preview and combined result](verification-preview.txt) show the exact native arguments, reviewed VMID, storage, CPU, memory, growth, pool, guest actions and confirmation warning. The [44 recorded clone invocations](verification-clone-start.txt) include the order and count of simulated writes. The trace records the state at client return. The disconnect test then runs the separate worker and reopens the stored result.

| Check | Observed |
| --- | --- |
| S01–S03 | Stopped default, pending setup with zero starts, and running without an agent or worker |
| S04–S05 | One approval, one full pool clone, one registration, one start and one worker. Automatic, explicit, named and reversed switches use the approved ID. |
| S06 | Real preview, declined or unavailable prompt, conflicting IDs, duplicate switches, values and collisions send zero writes. One JSON document also on refusal. |
| S07 | CPU, memory, +8G and 40 GiB readback precede registration. An ignored memory edit or lost growth capacity blocks all later writes. |
| S08–S09 | Missing helper, conflicting hook, wrong pool, failed registration, altered config, lock, reused ID, wrong job or competing start prevent PowerFlow from starting the VM. |
| S10–S11 | Immediate and delayed completion, disconnect, stale inventory, lost reply, stopped and unknown power, agent timeout, missing, duplicate and changed keys tested with separate stage outcomes. |
| S12 | Repeat hook and worker calls leave a single dispatch. Status survives reopening. Pending cancellation first previews, then disarms and detaches. Help covers 95 actions and preserves content at 36 columns. Windows and Linux native arrays match. |

## Runs

| Entry point | Result |
| --- | --- |
| `pwsh -NoProfile -NonInteractive -File tests/proxmox/run.ps1` | Passed on Windows PowerShell Core 7.6.10 and isolated Linux PowerShell 7.4.2. Includes isolated installation, manifest, reload and help checks. |
| `tests/proxmox/guest-agent-files.ps1` | Passed in a network-disabled Linux container on disposable files. Checked drift and key refusal before backups, both originals, permissions, suffix, tabs, aliases, comments, IPv6 and fresh resolution. |
| `tests/proxmox/first-boot-host.ps1` | Passed with the real installer and helper in a disposable offline container. Simulated pvesh, pvesm, qm and systemd-run. Rejected an unsafe hook, confirmed private record mode 0600, reopened a pending job, refused slot reuse and ignored a repeated post-start. |
| `tests/gates.ps1` | Eight local gates passed. Five checks depend on the GitHub release context. |
| PowerShell parser and scoped `git diff --check` | Passed. |

The installed-helper test exposed duplicate executable paths through /sbin and /usr/sbin. The launcher now selects one path. The rendered preview test also caught missing setup and power fields that JSON-only tests missed. Both were fixed before the final runs.

## Remaining demonstration

No real Proxmox host, workload, guest files, SSH trust or credentials were touched. Real hook timing, systemd dispatch, cluster permissions, agent readiness and key uniqueness outside this owner's retained jobs are unverified. The container uses a synthetic process to exercise the boot identity check.

First-boot setup ships as experimental. Use an authorised disposable lab template and a free ID for live acceptance. Review the combined dry run, then verify direct membership, owner power, the hostname, both backup files and the full public fingerprint. Disconnect and reopen status. Boot that same disposable VM again and confirm the original result is historical and no new worker, rename or backup appears. Keep the helper available for outstanding jobs.
