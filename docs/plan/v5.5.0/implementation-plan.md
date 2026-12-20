# v5.5.0 implementation plan

**Goal** — Let a local operator inspect an existing ZFS pool, explicitly pair unused disks, compare a native preview and verify a saved plan.

**Scope** — Two-disk data mirrors only. Keep other layouts inspectable. Preserve v5.4.0 routes, the capacity test and user data. No production writes or remote forwarding. Lab validation remains a separate prerequisite.

**Release scope** — The owner authorised v5.5.0 on 20 December 2026 after implementation. Publish the preview and verification workflow with live additions disabled. [Verification report](verification.md)

1. In `components/proxmox/command.ps1`, `help.ps1` and `Microsoft.PowerShell_profile.ps1`, add the five strict routes and offline help. Load `zfs-model.ps1` and `zfs.ps1` before dispatch.
2. Extract read-only disk checks in `platform/linux/adapters/proxmox.ps1`. Add corresponding `proxmox-zfs.ps1` adapters for Linux evidence, preview and protected records, and explicit Windows refusal. Keep native commands at the adapter boundary.
3. Implement exact topology, alignment, geometry, selection and preview comparison in `components/proxmox/zfs-model.ps1`. Build status, candidate reasons, picker, preview and saved-plan verification in `components/proxmox/zfs.ps1`. Exercise read paths before implementing apply.
4. Exercise the apply state machine with synthetic disks. Require exact confirmation, deterministic locks, rediscovery, revalidation, repeated preview, a durable attempt marker and one verification. Keep the production mutation disabled in both adapters.
5. Add `tests/proxmox/zfs-model.ps1`, `zfs-safety.ps1` and fixture/adapter checks to `tests/proxmox/run.ps1`. Update `README.md`, `docs/proxmox.md`, `docs/features.md`, `IMPORT_ORDER.md`, `COMPONENTS.md`, the master plan, changelog, verification report and daily log.

**Testing** — Run focused tests, the PMX suite and applicable gates on Windows and isolated Linux. Check exact five-pair synthesis, reordered rows, wrong partners, original partition replacement, missing parents, health, drift, expiry, cancellation, replay and uncertain outcomes. Check installer packaging, help, redirected input and plan persistence. No physical media operations.

**Rollback** — Disable the new dispatch, remove its loader and adapter entries together and retain saved records for inspection. A software rollback cannot reverse a native add.
