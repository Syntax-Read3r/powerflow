# v5.4.0 implementation plan

Add cluster resource-pool views, two individually confirmed changes and a read-only VM startup check to the existing PMX command. The owner's instruction to work through v5.4.0 covers local implementation and isolated testing. Publication and live infrastructure are outside this work.

1. Capture the existing PMX suite. Reconcile the startup patch in `vm-read.ps1`, both management adapters, the router, help, tests and guides. Verify owner checks, selection, invalid input and defaults.
2. Add `resource-pool-catalog.ps1` to PMX. Integrate offline inline and topic help in `command.ps1` and `help.ps1`. Add typed collection, capability and membership operations to both adapters. Preserve the legacy VM list.
3. Build one ordinal inventory in `resource-pool-model.ps1`. Render table and JSON in `resource-pool-read.ps1`. Exercise the supplied inventory, empty and partial data, exact paths, existing installations and fresh external changes before enabling writes.
4. Implement `resource-pool-change.ps1` with explicit creation, assignment and transfer plans. Test refusal, cancellation, drift, verification and uncertain outcomes at the simulated process boundary.
5. Check loader order, isolated install, reload, old routes and CLI output. Update operator docs, command references and pending changelog. Run PMX, applicable gates, syntax and whitespace checks. Record actual output and a case-by-case evidence map.

Rollback is local and stage-specific. Remove only the affected new routes, modules, adapter branches, registrations, tests and docs. Preserve pre-existing edits. No server state is created during these checks. Any later change to live membership needs a separate review of the current state, access and backup scope.
