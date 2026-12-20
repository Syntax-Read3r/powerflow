# PowerFlow v5.6.0 offline verification

20 December 2026 · [PowerFlow v5.6.0](https://github.com/Syntax-Read3r/powerflow/releases/tag/v5.6.0) · Baseline v5.5.0

[Inspection notes](implementation-notes.md) · [Implementation plan](implementation-plan.md) · [Operator guide](../../proxmox.md) · [Guest guide](../../proxmox-guest.md)

## Results

| Check | Outcome |
| --- | --- |
| Windows, PowerShell 7.6.10 | PMX suite passed, 107 reported check groups |
| Ubuntu 22.04.4, PowerShell 7.4.2, container with networking disabled | PMX suite passed, 108 groups including the Linux-only protected ZFS plan store |
| Local repository gates | 8 passed. 5 require GitHub release context and were skipped. |
| Syntax and whitespace | 84 PowerShell files parsed on both systems across PMX, its tests, shared Proxmox utilities, both management adapters and the profile. `git diff --check` passed. |
| Installation and command discovery | Isolated installer, profile reload, shortcut collision and retained local commands passed. |
| Isolated file operations | [Four checks passed](verification-files.txt) with synthetic files in container memory. The script exercised the actual shell checks, backup, exact edit and atomic replacement with redirected paths and simulated system services. |

The complete suite ran with `pwsh -NoProfile -File tests/proxmox/run.ps1`. After adjusting the evidence capture to respect same-line field output and adding the reopened hostname check, the configuration, clone and agent tests passed again on both systems. The optional file test runs with `pwsh -NoProfile -File tests/proxmox/guest-agent-files.ps1` using a locally cached Linux PowerShell image. It has no network or host mounts.

## Acceptance evidence

| Cases | What the offline checks established |
| --- | --- |
| C1–C2 | The [configuration display](verification-config.txt) matched by ID, name and simulated picker. Summary stayed brief. Pending edits were visible by default. Both adapters used current settings for internal reads and explicit `--current`. |
| C3–C4 | Socket arithmetic, explicit zero, positive and omitted balloon values, startup times, disabled or malformed agent settings, boot order, optical media, cloud-init, disk buses, unmatched IP entries and numeric adapter ordering were exercised. |
| C5–C6 | [Filtered JSON](verification-config.json) retained integer sizes of 4,294,967,296 and 34,359,738,368 bytes. Partial reads, restricted pool visibility, cancellation, bad selectors, conflicting flags, narrow output and nested secret markers were checked. |
| P1–P3 | [Clone tokens and write counts](verification-clone.txt) show the same argument boundaries on both platforms. All three forms and ID aliases passed. Invalid or invisible destinations stopped before mutation. Root, nested, empty and mixed-case pools worked. |
| P4–P5 | Occupied IDs, names, cancellation, disappearing pools, changed source or cluster and insufficient space blocked execution. Harmless space changes passed. A lost reply, stale VM, wrong parent, wrong node or missing membership caused no retry or configuration. |
| P6–P7 | Direct and fallback membership reads allowed CPU then memory changes. A failed memory step preserved the clone and recorded partial completion. No-pool cloning sent the original arguments without reading the pool list. |
| H1–H3 | [Captured help](verification-help.txt) and [coverage](verification-coverage.txt) matched 93 primary actions, with 42 guest catalogue actions and 44 guest-related forms. Removing the VM disks syntax from a test copy broke coverage as intended. |
| H4–H6 | Retired topics returned the short hint. Inline flags and the guest shortcut returned the whole reference offline. Widths of 36 columns for help and 40 for configuration preserved all content. Suggestion, parser and full profile tests passed. |
| G1–G4 | [Agent transcript and counts](verification-agent.txt) show the initial mismatch, public fingerprint, privileged preview, verified rename, reopened match and repeat. The simulated rename used one write, three state reads and three key reads. Repeating it added no write. |
| G5–G6 | Unsafe file evidence, conflicting mappings, permissions, stopped or locked guests, templates and identity drift blocked changes. Pending, signalled, failed, truncated, timed-out and lost responses retained recovery guidance and triggered read-only verification. |
| G7–G8 | Changed or unavailable keys produced separate warnings. Both adapters kept the fixed operation within one argument across simulated local and SSH transports. Arbitrary paths, scripts, fleet writes and agent-based hostname set were rejected. |

To regenerate the operator examples, pass `-EvidencePath docs/plan/v5.6.0` to the individual `help-surface.ps1`, `vm-config-route.ps1`, `clone-pool.ps1` and `guest-agent.ps1` scripts under `tests/proxmox`. All VM, membership, key and connection examples are synthetic. The displayed backup path is simulated.

## Limits

No live Proxmox host, SSH session, guest key, VM, pool, disk or DNS service was used. The setup simulation substitutes hostname services, key output and name resolution. It cannot establish live agent permissions, a particular host's command-line compatibility or actual guest recovery. No HTML references were supplied. These are terminal checks with captured output and simulated selections. Interactive focus, real terminal colours and the live picker were not manually verified. The [tag workflow](https://github.com/Syntax-Read3r/powerflow/actions?query=branch%3Av5.6.0) records publication and GitHub-only checks.
