# v5.6.0 implementation plan

**Status** — Implemented for [v5.6.0](https://github.com/Syntax-Read3r/powerflow/releases/tag/v5.6.0). [Offline results and captured output](verification.md) cover C1–C6, P1–P7, H1–H6 and G1–G8. The project uses this version folder for all four changes in place of the older unversioned plan path in the handoff.

**Goal** — Give an operator one complete reference, a useful stopped-VM view, a verified project destination during cloning and a safe Debian setup path before guest SSH.

**Scope** — Keep existing configuration defaults for internal reads, guest SSH safeguards, pool and ZFS operations. The release command owns the version setting. Verification uses simulated infrastructure. Earlier release kits remain unchanged.

1. Split the configuration route in `components/proxmox/command.ps1` and `vm-read.ps1`. Add `vm-config.ps1` for display-only projection, safe JSON, structured hardware, boot and network rows and warnings. Use the existing inventory, disk and startup models. Register dependencies in `Microsoft.PowerShell_profile.ps1`.
2. Carry the optional pool through `clone-plan.ps1`, `vm-change.ps1` and both `platform/*/adapters/proxmox-management.ps1` builders. Revalidate before dispatch. Separate verified results from partial outcomes and block follow-up operations on uncertainty.
3. Consolidate the reference and suggestions in `help.ps1`, `command.ps1`, `resource-pool-catalog.ps1` and `guest-catalog.ps1`. Retire subgroup callers in PMX. Update the help rule in `docs/instructions.md` and the independent coverage fixtures.
4. Add fixed agent operations at the common adapter boundary. Extend `guest-connection.ps1`, `guest-change.ps1`, `guest.ps1` and the catalogue. Validate agent identity, response, key evidence and reviewed file changes before and after a single guarded write.
5. Update the active guides, `COMPONENTS.md`, `IMPORT_ORDER.md`, `README.md`, `CHANGELOG.md`, the master checklist and session log. Capture the rendered examples and results in this folder.

**Testing** — Register the configuration, clone, reference and agent acceptance cases in `tests/proxmox/run.ps1`. Exercise narrow output, interrupted responses, cancellation, hidden evidence, drift, partial results, both adapters, installed profiles and the Windows and Linux suites. Check the repository gates and scan public fixtures for sensitive data.

**Rollback** — Revert the route, models, adapters, loader, tests and guides together. Preserve created machines, memberships and recovery files. Software rollback cannot restore guest files or undo a clone.
