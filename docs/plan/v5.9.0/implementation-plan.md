# v5.9.0 · Infrastructure register and resource pool tree

[Implemented and verified](verification.md) for [v5.9.0](https://github.com/Syntax-Read3r/powerflow/releases/tag/v5.9.0).

Make VMID planning available offline, let users compare it with a trusted environment on request and render a connected inventory tree. Follow the [investigation](implementation-notes.md). Keep private data, unrelated edits, VM allocation, cloning, server policy and YubiKey behaviour outside the change.

1. In `components/proxmox/id-catalog.ps1`, `command.ps1` and `help.ps1` define the register grammar, options, examples, aliases, completion and offline effects. Wire the modules in `Microsoft.PowerShell_profile.ps1`. Retain one top-level PMX registration.
2. Add `id-model.ps1` and `id-change.ps1` for strict validation, private register selection, guided add/edit/remove, hold and migration protection, export and reviewed restore. Put file operations, permissions, locks and terminal capability checks in `platform/common/proxmox-register.ps1` and both `platform/{linux,windows}/adapters/proxmox-register.ps1` files.
3. Implement filtered offline views, gaps and distinct counts in `id-read.ps1`. Add verified inventory joins and bounded suggestions in `id-live.ps1`. Keep collisions distinguishable from policy or transport errors while retaining the existing management and clone interfaces.
4. Route only human tree output from `resource-pool-read.ps1` to `resource-pool-tree.ps1`. Reuse warnings. Update `resource-pool-catalog.ps1`. Verify connectors, empty groups, status alignment, wide text, narrow wrapping, owner visibility, raw details and JSON equality.
5. Extend `tests/proxmox/run.ps1`, help, model, fixture and packaging checks. Exercise R01–R14 and T01–T05 with synthetic data on both platforms, capture the help, coverage and sample outputs here and rerun the affected release gates. Update `docs/proxmox.md`, `docs/proxmox-resource-pools.md`, `README.md`, `CHANGELOG.md`, `IMPORT_ORDER.md`, `COMPONENTS.md` and the master checklist.

## Rollback

Revert catalogue, routing, imports, storage helpers, rendering, related documentation and tests together. Preserve the user data directory, backups and exports. No changes to Proxmox need reversing.
