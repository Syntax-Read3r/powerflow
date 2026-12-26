# v5.9.4 implementation investigation · 26 December 2026

I compared the checkout with published v5.9.3 (3f81a4f). The checkout already contains folder sizing, outcome and flags work. A private snapshot preserves those inputs for the comparison. Leave other planning directories and unrelated edits alone.

## Reproduction before edits

- Two redirected profile loads per platform produced 150 Windows registrations and 140 Linux registrations. Both replaced a preloaded function named `op`. The clipboard component defines an unconditional function, unlike the management router's collision-aware names. Only Windows advertised `open-t` although both loaded the handler. The menu renders every registry row except two legacy cleanup shortcuts. Keep independent detail and search entries, collapse only the printed overview, and preserve injected arguments.
- On both hosts I changed into `components` then `core`. `back` failed and PowerShell's `Set-Location -Path '-'` succeeded. Use the session journal with existing supplied history as a fallback, avoiding a second journal. The four dot functions duplicate the same fallback listing.
- The WSL launchers assume one installation, and one reports success on process creation. Verify a unique Terminal profile, a supported drive path and the launch result before copying. Three editor wrappers assume success. Only the terminal settings adapter can legitimately return no path on Linux.
- Raw `garbage` returned Unknown but the network configuration view reported true on a PSCustomObject. A conflicting `1,enabled=0` looked disabled. A native Boolean is a typed exception in the network view only. Keep failed reads and absent settings separate and query only positive evidence.
- The Git audit implies a path picker. In this checkout fzf reads a **message** and both workflows stage the current subtree. Parsing rendered status rows as paths would corrupt quoted or renamed files. Preserve subtree semantics, check cancellation even with typed text, block failed status and avoid the second diagnostic push in `git-a`. Keep force distinct and require independent remote deletion consent.
- The server list duplicates socket code across runspaces. Anchor imports to installed adapters, dispose both transports and pass targets as data. The parity gate already follows literal common imports. Host-only first boot and updater completeness need independent checks.

The patch decision excludes new command families and new actions. Preserve existing commands through the transition. The workflow review in implementation-notes.md still applies. No UI references or live changes are required.

For performance, retain eager imports unless the median improvement exceeds both 10% and typical baseline variation (median absolute deviation), prompt plus first use holds and repeated or slow samples show no reproducible regression. Use temporary profile copies, no real optional checks, and report timing boundaries explicitly.

## Findings during verification

The independent Linux host bundle omitted the new management file on the first isolated test. Its curated copy list now includes the dependency. The normal Linux power adapter could resolve the user command again when already root. A simulated native command now verifies the exact scheduling and cancellation arguments. An additional reproduction of `alias pfCase='Write-Output hello'` then `unalias pfCase` still resolved the function after the green message. The function provider expects the visible literal name on removal. Check the saved binding, restore a previous function when present and verify removal before reporting success. Keep the Bash compatibility layer enabled.
