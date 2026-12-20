# Log 7 — 20 December 2026 — 17:14 UTC

## Work performed

Investigated the v5.7.0 handoff against the v5.6.0 checkout. Recorded findings and a plan before implementation. Added opt-in start and first-boot setup to full VM cloning, guarded pending cancellation, persistent status and one-shot Debian guest work. Reproduced conflicting target IDs, missing real disk eligibility and an invalid native resize argument. Verified the fixes through the public CLI, both adapter contracts and a disposable node simulation. See the [verification record](../../../../plan/v5.7.0/verification.md).

## Files modified

- `Microsoft.PowerShell_profile.ps1` lines 185–186 and `components/proxmox/command.ps1` lines 152–153 load the new handlers and expose the two first-boot routes.
- Under `components/proxmox/`, `vm-change.ps1` lines 43–140, 181–288, 357–678 and 827–843 cover approval, growth, dispatch and owner reads. `clone-plan.ps1` lines 12–273 and `clone-deployment.ps1` lines 1–236 cover preflight, identity, guarded phases, status and JSON. `first-boot.ps1` lines 1–92, `shared.ps1` lines 317–369 and `help.ps1` lines 127–153 cover job access, confirmation output and help.
- In the same directory, `guest-agent.ps1` lines 30–165, `guest-change.ps1` lines 2–36 and `guest-connection.ps1` lines 22–48 share hostname, key, suffix and UUID checks.
- `platform/common/proxmox-first-boot.ps1` lines 1–42 and `proxmox-agent.ps1` lines 55–64 supply fixed arguments and reviewed file replacement. `platform/linux/adapters/proxmox-management.ps1` lines 14, 207, 351 and 501–726 and its Windows counterpart lines 14, 176, 320 and 470–690 handle local or remote transport.
- `platform/linux/first-boot/` contains the new installer, node entry point and job store in `install.sh`, `host.ps1` and `jobs.ps1`. The final rule in `.gitattributes` keeps the installer executable by Bash on Linux.
- `tests/proxmox/clone-start.ps1` lines 1–279 and `first-boot-host.ps1` lines 1–81 cover acceptance and isolated installation. Updated `run.ps1`, `setup-fixture.ps1`, `clone-revalidation.ps1`, `clone-configure.ps1`, `adapter-contract.ps1`, `output-contracts.ps1`, `lifecycle-storage.ps1`, `help-surface.ps1`, `fixtures/expected-actions.txt`, `guest-agent-files.ps1` and `guest-packaging.ps1` for regression coverage.
- `README.md` lines 653–656, `docs/proxmox.md` lines 67–154, `CHANGELOG.md` lines 5–20 and `docs/plan/README.md` lines 5–10 describe the options and current status. Normalised the assigned plan folder to `docs/plan/v5.7.0/`, preserving incoming files. Added notes, plan, verification summary and two synthetic traces.

## Decisions

The earlier release supplied the manual agent workflow. The requested first-start event and protected record needed a new opt-in node installation. Preserve the operator's single review, keep setup on the owner, refuse reuse and retain the VM on uncertainty. A live two-boot demonstration remains open. No production VM operation or SSH policy change was performed.

No bug reported by user.

No commit — local implementation and verification only.
