# v5.9.4 verification · 26 December 2026

**Publication approved 26 December 2026. Verify the release on GitHub before treating it as published.**

[Investigation](execution-notes.md) · [Execution plan](implementation-plan.md) · [Checklist](checklist.md) · [Compatibility cases](../../../tests/core/fixtures/command-compatibility.json)

## Inventory for v5.9.5

| Platform | Before registrations | After registrations | Before overview | After overview |
| --- | ---: | ---: | ---: | ---: |
| Windows | 150 | 150 | 148 | 136 |
| Linux | 140 | 146 | 138 | 132 |

Counts describe the standard isolated environment. The overview counts registry rows before chapter-specific rendering. The six additional Linux entries cover the existing terminal commands. `prev-t` is discoverable alongside `next-t`. The help browser and management help completion include aliases. The overview folds 11 compatibility entries into their owners and keeps three destructive shortcuts in search and detail. Two independent loads agreed on each platform. Registration depends on available names, including `op`, `pfw` and `powerflow`. Existing spellings remain supported. The pre-existing folder sizing work remains local and is excluded from this patch. The storage release tests use the v5.9.3 volume behaviour.

The 69 data rows cover 110 spellings, including 22 teaching commands, both specialist lessons and eight compatibility commands. The profile checks availability, registration, searchable terms and completions. The domain suites exercise routing and failures. These are different checks. No dangerous example is automatically replayed from a fixture. Keep `pf` for paste. The proposed `files`, `pc`, `tab`, `here` subcommands and `pfw edit` additions require a separate feature decision. The two-path copy proposal has no handler in this patch.

## Shared boundaries

Compared top-level PowerShell declarations with the pre-edit snapshot after normalising line endings. All declarations in these three pairs retain the same signatures and bodies. Both sides import the common code in the calling scope.

| Pair | Shared | Kept local among the priority pairs |
| --- | ---: | --- |
| Proxmox management | 20 | Transport test, management query and change execution |
| Containers | 11 | Engine identity, lifecycle, interactive launch and compose execution |
| Private SSH | 1 | Session launch, native input and askpass environment cleanup |

32 of 40 moved. The other eight sit on execution boundaries. All eleven lower-priority pairs remain local. The Linux first-boot bundle has an independent allowlist. Its first test failed on the missing management helper, then passed with the corrected list including registration, replay prevention and single dispatch. The installer, updater and archive checks require matching common and OS files.

Git stages the current subtree literally. The picker supplies a message. A temporary, remote-free Linux repository committed four literal names including brackets, spaces and a leading dash. Failure injection covers cancellation, staging, commit, one push attempt, local force and independent remote consent. All deletion and remote scenarios used fakes. Server status uses one bounded TCP and ICMP routine with fresh worker imports. A positive TCP result gives no authentication guarantee. Proxmox network reads explicitly request current settings. The raw agent parser rejects contradictory or malformed evidence. Only the typed network input accepts Booleans. Desired CPU and memory settings remain separate from guest runtime.

## Regression evidence

Windows PowerShell Core 7.6.10 and Linux PowerShell 7.4.2 in an isolated Ubuntu container. Git 2.34.1 and fzf were provided temporarily for Linux checks. The first permissions run lacked fzf. It passed after the tool was supplied in the fixture.

- Passed on both systems — core (414 assertions plus profile checks), files, navigation, shell, flags, storage, Git, GitHub, network, containers, Proxmox, safety, YubiKey and the applicable local workflow gates. Fixes were followed by reruns of affected suites. YubiKey coverage used simulated devices.
- Passed on Windows — Windows prerequisites and the Linux first-boot host test inside a disposable container.
- Passed on Linux — core utility resolution, POSIX permission features and hostname tests in disposable containers. The permission test used a noninteractive fzf filter.
- Parsed 319 PowerShell files without errors. The local gate runner skips five release-specific steps. Hosted workflows and release publication were not run.
- Built the distribution locally using the archive workflow. Verified its size, hash, structure, offline catalogue and adapter paths. Installed the previous tag into a temporary profile, upgraded to v5.9.4 with dependencies disabled, loaded it and replayed `pfw new 5.9.4` offline. The two manifests covered 188 and 194 paths. The upgrade test used the installer's Linux mode to avoid Windows dependency bootstrap. No user profile was replaced.

## Loading measurements

[Harness](../../../tests/core/startup-measurements.ps1) · Run `./tests/core/startup-measurements.ps1 -Baseline <trusted-previous-tree> | Export-Csv ./timing.csv` outside the project. Each row below has **10 independent processes**. Values show **median / slowest in milliseconds**. MAD is the median absolute deviation of profile time. The full alternating matrix has 240 measured processes. The Linux repeat adds 60. Pre-extraction baseline runs and warm-ups are excluded.

Fresh means a new private home. Warm reuses a trial-specific home after a priming process. Neither flushes OS caches. Prompt measures redirected profile readiness. First and repeat read the PMX command inventory, lesson topics, template map and a team-room formatter. Startup checks, downloads, prompts and optional shell integrations were disabled or absent. Overhead includes process creation, harness preparation, result serialisation and teardown. Measurements ran on a shared test host during development and regression runs. Do not use absolute times to predict an interactive login.

Baseline is the working snapshot before edits. Eager is the integrated refactor during testing. Minor later help metadata, alias and guard corrections were checked by profile tests. Trial scripts move only the relevant implementation into temporary files and load it at first use. They estimate potential savings without the cost of production wrappers. Some trials cannot supply full pre-use help or completion. No trial was shipped.

| OS | Home | Trial | Prompt | MAD | First | Repeat | Overhead |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Windows | fresh | baseline | 5095.1 / 5679.9 | 321.8 | 339.4 / 516.1 | 55.4 / 62.4 | 1225.7 / 1388.0 |
| Windows | fresh | eager | 5186.5 / 5611.4 | 288.3 | 339.8 / 401.4 | 55.9 / 63.2 | 1223.7 / 1446.6 |
| Windows | fresh | proxmox | 5079.4 / 5227.7 | 132.7 | 577.8 / 679.5 | 57.7 / 72.2 | 1261.6 / 1478.4 |
| Windows | fresh | lessons | 5050.7 / 5640.8 | 314.4 | 280.5 / 328.3 | 53.3 / 117.8 | 1217.3 / 1369.9 |
| Windows | fresh | templates | 5250.2 / 6388.5 | 422.4 | 321.0 / 425.2 | 83.0 / 141.8 | 1301.0 / 1770.5 |
| Windows | fresh | team | 4942.2 / 6548.2 | 418.3 | 347.3 / 455.1 | 54.1 / 60.0 | 1283.6 / 1485.5 |
| Windows | warm | baseline | 5001.7 / 5991.9 | 275.8 | 334.9 / 451.9 | 53.9 / 62.0 | 1071.5 / 1137.7 |
| Windows | warm | eager | 5100.8 / 5731.0 | 282.9 | 292.1 / 437.3 | 55.4 / 72.8 | 1084.4 / 1184.7 |
| Windows | warm | proxmox | 5204.2 / 6331.4 | 190.7 | 559.8 / 671.9 | 56.2 / 71.4 | 1087.6 / 1181.3 |
| Windows | warm | lessons | 5153.2 / 5422.9 | 245.0 | 292.6 / 410.1 | 52.7 / 143.0 | 1072.7 / 1228.3 |
| Windows | warm | templates | 5157.2 / 6149.7 | 596.9 | 329.1 / 403.8 | 106.0 / 186.6 | 1020.3 / 1362.6 |
| Windows | warm | team | 5400.8 / 6484.6 | 328.4 | 352.1 / 462.1 | 56.3 / 73.7 | 1093.6 / 1327.3 |
| Linux | fresh | baseline | 2371.6 / 2765.0 | 178.3 | 216.2 / 359.7 | 50.6 / 99.6 | 656.9 / 942.3 |
| Linux | fresh | eager | 2824.9 / 3754.2 | 379.5 | 246.4 / 553.7 | 72.0 / 147.1 | 695.6 / 821.6 |
| Linux | fresh | proxmox | 2237.1 / 3846.5 | 185.7 | 518.8 / 716.9 | 59.6 / 72.4 | 627.9 / 929.5 |
| Linux | fresh | lessons | 2667.9 / 4131.7 | 297.0 | 255.6 / 357.3 | 95.7 / 116.5 | 727.5 / 997.7 |
| Linux | fresh | templates | 2644.6 / 3824.2 | 279.6 | 267.8 / 303.0 | 91.0 / 124.5 | 666.3 / 839.9 |
| Linux | fresh | team | 2796.1 / 3600.2 | 403.3 | 237.1 / 334.1 | 89.7 / 113.8 | 645.0 / 854.3 |
| Linux | warm | baseline | 2211.7 / 3168.8 | 522.9 | 244.0 / 463.9 | 51.7 / 72.2 | 613.6 / 862.4 |
| Linux | warm | eager | 2218.2 / 3050.2 | 332.4 | 297.1 / 335.0 | 55.2 / 74.3 | 633.2 / 816.1 |
| Linux | warm | proxmox | 2087.1 / 3477.7 | 367.3 | 529.6 / 1164.6 | 57.4 / 118.1 | 619.8 / 754.9 |
| Linux | warm | lessons | 2263.2 / 2879.3 | 218.4 | 251.5 / 501.3 | 105.0 / 149.1 | 612.5 / 706.4 |
| Linux | warm | templates | 2039.2 / 2694.8 | 200.4 | 287.1 / 378.3 | 110.8 / 143.4 | 630.4 / 705.3 |
| Linux | warm | team | 2361.3 / 3815.8 | 229.2 | 286.0 / 477.5 | 92.8 / 161.3 | 637.7 / 783.4 |

### Linux repeat for the noisy Proxmox result

| OS | Home | Trial | Prompt | MAD | First | Repeat | Overhead |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| Linux | fresh | baseline | 3081.1 / 3700.7 | 345.4 | 335.7 / 411.6 | 63.8 / 79.8 | 824.6 / 974.7 |
| Linux | fresh | eager | 3131.1 / 4191.5 | 280.0 | 289.0 / 354.8 | 109.0 / 152.6 | 722.7 / 800.1 |
| Linux | fresh | proxmox | 2870.7 / 3214.5 | 274.5 | 620.1 / 785.5 | 85.4 / 112.8 | 773.6 / 877.3 |
| Linux | warm | baseline | 2399.3 / 3512.6 | 245.0 | 309.3 / 434.0 | 66.3 / 163.2 | 710.4 / 775.6 |
| Linux | warm | eager | 2526.1 / 3380.3 | 129.6 | 288.5 / 390.4 | 109.8 / 151.8 | 646.2 / 806.2 |
| Linux | warm | proxmox | 2520.8 / 3574.5 | 209.8 | 642.1 / 920.4 | 82.3 / 111.7 | 651.8 / 732.8 |

**Decision — keep eager loading.** No Windows trial consistently saved 10%. The initial fresh Linux Proxmox improvement did not hold on warmed state. On repeat it saved 8.3% fresh and less than 1% warm, with higher first-use costs. No other trial consistently exceeded both variation and 10%. Separate one-off diagnostic profiles measured key imports at 269 ms Windows and 396 ms Linux, and permissions at 18 ms and 988 ms respectively. These isolated readings include type loading and are too noisy to justify changing the immediate key or umask contracts. Optional dependency and notice checks remain in their existing order. Their enabled live cost was not measured.

## Remaining acceptance

Use `pwsh-h`, `pwsh-h -a`, `pfw help pf`, `pwsh-h git-rl` and `pmx help` in a real terminal. Confirm the interactive picker, line wrapping, colours and completion. In a disposable directory try `back`, `cd-` and `...`. On Windows verify your selected WSL profile and clipboard with a local folder containing a space. In a Linux tmux session verify `open-nt` and `next-t`. Review pending notices in an actual interactive upgrade.

Windows Terminal input, WSL launch, SSH credentials, real network timing, live Proxmox guests, production container engines, physical YubiKeys, live shutdown, privileged settings and real remote pushes were deliberately outside local testing. Permission, network and VM decisions used fixtures. Local testing changed no live infrastructure. Retain the current load order and review Linux permission type creation in a controlled interactive benchmark before making a performance claim.
