# PowerFlow v5.9.1 console verification

24–25 December 2026 · [PowerFlow v5.9.1](https://github.com/Syntax-Read3r/powerflow/releases/tag/v5.9.1) · Offline verification

## What passed

The tests used synthetic guests. The Linux runs used a disposable PowerShell
container with networking disabled. No test contacted a Proxmox host or guest,
enrolled credentials, edited a connection, restarted a VM or published a release.

| Check | PowerShell 7.6.10 on Windows | PowerShell 7.4.2 on Linux |
| --- | --- | --- |
| `tests/proxmox/run.ps1` | Passed | Passed |
| Isolated install, manifest, profile reload and console handlers | Passed | Passed |
| `tests/network/run.ps1` | Passed | Passed |
| `tests/flags/run.ps1` | 130 assertions passed | 130 assertions passed |
| `tests/gates.ps1` | 8 passed, 5 skipped | 8 passed, 5 skipped |
| Native process and terminal test | Windows refusal verified | Passed under a pseudo-terminal |

Five workflow steps depend on GitHub context. Tag parsing, release-file checks,
the tagged version and changelog checks, and the workflow bootloader step were
skipped locally. The version reader returned `5.9.1` and the isolated installer
loaded the profile. All three v5.10.0
planning files retained their pre-implementation hashes.

## Inspect the output

- [Five configured ports and four awaiting activation](console-five.txt) reproduces
  the requested distribution on fictional guests.
- [Mixed ports and incomplete reads](console-wide.txt) shows one VM with a
  replacement, addition and removal. Its three current ports remain configured.
  The pending addition is the only new socket. Another row has a physical
  mapping, a display setting and no socket. Three unknown rows exercise an empty
  configuration, a vanished guest and a duplicate key.
- [36-column view](console-narrow.txt) keeps markers with their state. Tests
  also exercise the tree palette, VM and template icons, ASCII fallback,
  uncoloured redirected output and numeric order. The tree comparison used
  the existing synthetic resource pool fixture. Real font and terminal theme
  rendering still need operator review.
- [Unified help](verification-help.txt) and [113-action coverage](verification-coverage.txt)
  include all four forms. Tests verify identical inline help before any reads,
  offline completion, width, cancellation and retention of existing commands.

The picker tests isolate fzf, check the exact returned row and exercise cancellation,
an empty result, tampering and multiple selections. A separate Windows fzf 0.74.5
filter-mode run selected the original tab-delimited row. A real interactive fzf
session on the owner's terminal remains unverified.

## Process and timing evidence

`tests/proxmox/console-native-linux.ps1` substitutes two temporary executables
in memory. No system executable is replaced. Each simulated configuration read
sleeps for 60 ms. After a warm-up the full check produced the following single-run
measurements, including process launch, parsing and rendering.

| Guests | Local GETs | Peak 1 | Peak 3 |
| ---: | ---: | ---: | ---: |
| 9 | 11 | 889 ms | 380 ms |
| 30 | 32 | 2,412 ms | 832 ms |

The nine-guest timing case had one template and one configured socket. Both paths
used two discovery reads and one current/pending read per guest. The test
measured peak simultaneous processes, sorted output and zero terminal launches
during checks. It also exercised failed and malformed reads, a 10-second timeout
and successful continuation. The reported 16-second host baseline still needs
a live comparison. These timings measure the implementation with synthetic delays.

The fake terminal asserted all three streams were attached to the pseudo-terminal
and received exactly `terminal`, `102`, `--iface`, `serial0` as separate arguments.
It changed the terminal settings before returning 0, returning 17 and terminating
itself with SIGTERM (143). The original modes and exit status were recovered
each time. The guest stream bypassed the PowerShell output capture. Native
[Proxmox qm terminal](https://github.com/proxmox/qemu-server/blob/master/src/PVE/CLI/qm.pm#L780-L804)
delegates its session to another process. A clean return cannot establish a
successful connection, login or logout.

To reproduce inside a disposable Linux root test container with PowerShell
and `script` installed, run these commands from the checkout.

```sh
pwsh -NoProfile -NonInteractive -File tests/proxmox/run.ps1
pwsh -NoProfile -NonInteractive -File tests/network/run.ps1
pwsh -NoProfile -NonInteractive -File tests/flags/run.ps1
pwsh -NoProfile -NonInteractive -File tests/gates.ps1
script -qec 'pwsh -NoProfile -File tests/proxmox/console-native-linux.ps1' /dev/null </dev/null
```

## Live acceptance still required

Use an authorised test environment that already has the v5.9.1 profile loaded.
Work from an existing root PowerShell terminal on the owning Proxmox node.
Do not change SSH, the guest agent or VM configuration for these tests.

1. Verify the local build, the four console entries, the tree and fresh inventory.
   Compare the **port** totals with the current host configuration. Repeat the
   timing check under similar load before comparing it to the previous baseline.

   ```powershell
   $script:POWERFLOW_VERSION
   pmx help
   pmx tree
   pmx console --check
   (Measure-Command { pmx console --check }).TotalSeconds
   ```

2. Use `pmx console` and press Esc. Run again and select an authorised running VM.
   Check the host, VMID and name first. For a pending-only VM, verify the warning
   and immediate return without attachment. For a VM with multiple current ports,
   cancel once with Q and verify that only current ports can be selected.
   Use actual IDs and full names in place of the examples below.

   ```powershell
   pmx console 102
   pmx console lab-web
   ```

3. On a known disposable guest, confirm the login prompt and authenticate in
   the guest. Prefer a guest that already lacks SSH and agent connectivity.
   If the console is blank or someone is signed in, detach with **Ctrl+O**
   without typing into the session. Never take over another user's console.

   ```sh
   hostname
   whoami
   exit
   ```

4. After your own guest login prompt returns, press **Ctrl+O**. Run `hostname`
   on the host and confirm the prompt works. If a session was interrupted,
   reconnect to the same port to check for your own signed-in shell. Record
   only sanitised results. Verify real recovery and busy behavior when safe.
   After a separately scheduled restart, repeat `pmx console --check` to check
   that additions, replacements and removals have taken effect.
