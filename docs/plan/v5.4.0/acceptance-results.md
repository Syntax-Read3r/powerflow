# v5.4.0 acceptance evidence

20 December 2026 · Offline application tests. All server and guest outcomes in this report are simulated. The original [acceptance matrix](../../../tests/proxmox/fixtures/resource-pools/acceptance.csv) retains its supplied Pending values. Each row below identifies the test and the observation to check. See [verification](verification.md) for platform results and boundaries.

Tests run through [the PMX runner](../../../tests/proxmox/run.ps1). The public routes use the [synthetic process boundary](../../../tests/proxmox/resource-pool-fixture.ps1). The adapter tests separately assert the exact argument arrays for Linux local, Linux saved SSH and Windows saved SSH.

## Discovery and compatibility

[Routing](../../../tests/proxmox/resource-pool-routing.ps1) uses the [expected topics](../../../tests/proxmox/fixtures/resource-pools/expected-help.csv) and traps calls to management, auditing, guest access, the picker and changes. [Guest management](../../../tests/proxmox/guest-management.ps1) covers the existing guest workflows.

| Case | Checked behaviour |
| --- | --- |
| PF54-001 | All six forms appear in the overview. Storage/ZFS remains separate. |
| PF54-002 | Bare pool renders the same text as the family topic with no session. |
| PF54-003 | All seven topics match inline help for three flags, with and without operands, including leading flags. |
| PF54-004 | Tree help stays offline with the process boundary blocked. |
| PF54-005 | Plural pools calls the existing storage/ZFS view. |
| PF54-006 | Local storage and managed storage list reach their respective handlers. |
| PF54-007 | List and VM list return identical QEMU-only JSON without pool fields. |
| PF54-008 | Guest tests cover all 43 forms, Jellyfin evidence and a read-only `pmx guest 202 docker diagnose demo` using a temporary mock association. |
| PF54-009 | Rename with operands and inline help matches the original rename topic. |
| PF54-010 | Duplicate long and short JSON flags rejected offline. |
| PF54-011 | Conflicting JSON and table flags rejected offline. |
| PF54-012 | Missing destination produces usage with no lookup. |
| PF54-013 | Unsupported delete never dispatches. |
| PF54-014 | Force, unattended approval and multi-VM inputs rejected. |

## Inventory and adapters

[Model and output](../../../tests/proxmox/resource-pool-model.ps1) and [adapter tests](../../../tests/proxmox/resource-pool-adapter.ps1) use the supplied [scenarios](../../../tests/proxmox/fixtures/resource-pools/scenarios.json). See also [sample output](verification-help.txt#L415).

| Case | Checked behaviour |
| --- | --- |
| PF54-015 | Seven pools, eight unique guests, two templates, three running, three stopped and one unassigned. |
| PF54-016 | Web has one direct guest and three in the branch. |
| PF54-017 | Web/Demo has QEMU 204 and storage. LXC 207 belongs to its QA child. |
| PF54-018 | Hierarchy order retains all paths including Web/Empty. |
| PF54-019 | Empty index remains an array. The sole guest is unassigned with full visibility. |
| PF54-020 | Restricted account sees unknown membership for the equivalent row. |
| PF54-021 | Missing parent displays as unavailable without a parent query. |
| PF54-022 | Web, web and Website stay distinct. Branch matches use exact segment boundaries. |
| PF54-023 | A duplicate VMID produces one unknown row and blocks changes in the mutation tests. |
| PF54-024 | Missing name and template flag remain null. Power stays unknown. |
| PF54-025 | Owners on two nodes appear together, with one row per ID. |
| PF54-026 | Narrow display wraps long names with the owner. Redirected text retains IDs and states without escape sequences. |
| PF54-027 | Unknown path never triggers a detail probe. |
| PF54-028 | Detail-only guest identity is suppressed and coverage becomes partial. |
| PF54-029 | Unavailable inventory preserves visible pools with null counts. |
| PF54-030 | Malformed pool index cannot turn missing memberships into unassigned guests. Permission refusal has its own warning. |
| PF54-031 | Empty, single and two-row documents stay arrays in each adapter. |
| PF54-032 | Blank, null, truncated, non-array, decorated and malformed documents fail. |
| PF54-033 | Nested detail uses the collection endpoint with one intact pool ID argument. |
| PF54-034 | A thousand guests require only session discovery and two inventory queries. |
| PF54-035 | All three write token arrays match the fixture. Extra keys, bulk IDs and arbitrary commands fail. |

## Selection and changes

[Change tests](../../../tests/proxmox/resource-pool-changes.ps1) count simulated writes, capture previews, alter evidence during confirmation and check the final state. Cases 038–040 also exercise routing. See [previews and stale confirmation](verification-help.txt#L587).

| Case | Checked behaviour |
| --- | --- |
| PF54-036 | Unsupported transfer capability stops before any change. |
| PF54-037 | Trust or permission failure before planning yields a sanitised refusal. |
| PF54-038 | Three levels, mixed case, hyphens and underscores survive validation. |
| PF54-039 | Traversal, control characters, empty segments, encoded separators and excess depth fail. |
| PF54-040 | Numeric new leaf fails before discovery with naming guidance. |
| PF54-041 | Duplicate names require a VMID. |
| PF54-042 | LXC moves blocked. |
| PF54-043 | Unknown VMID blocked. |
| PF54-044 | Missing destination never results in creation. |
| PF54-045 | Child preview shows Web and Web/Reports with zero writes. |
| PF54-046 | Approved root creation verified by fresh reads. Also checked a standalone node. |
| PF54-047 | Child creation submits exactly one request for the full path. |
| PF54-048 | Existing pool returns unchanged with no prompt. |
| PF54-049 | Missing parent produces parent-first guidance. |
| PF54-050 | Parent disappearance or concurrent creation invalidates consent. |
| PF54-051 | Assignment preview includes identity, unassigned state, destination and access and backup warnings. |
| PF54-052 | First assignment of 205 uses no transfer option. Direct readback confirms the result. |
| PF54-053 | Unique name resolves to 204. One transfer includes the move option. Both pools and VM identity are checked. |
| PF54-054 | Same-pool request has no prompt or write. |
| PF54-055 | Template 200 is identified in preview and can be moved separately. |
| PF54-056 | Running VM 202 receives only one membership update. |
| PF54-057 | Insufficient source visibility prevents reassignment. |
| PF54-058 | Both operations reject redirected input, negative, absent and non-Boolean confirmation. Actual Enter cancellation checked separately in a terminal. |
| PF54-059 | Alias, cluster or permission changes invalidate both plans. |
| PF54-060 | Deletion, changed UUID, digest, owner, name or template invalidates the move. |
| PF54-061 | Source, destination or capability drift causes zero changes. |
| PF54-062 | Concurrent first assignment cannot escalate to a transfer. |
| PF54-063 | Empty and null successful responses require fresh evidence before success. |
| PF54-064 | Lost response with expected state visible yields uncertain attribution, one request. |
| PF54-065 | Lost response with broken readback reports unverified and suggests inspection. |
| PF54-066 | Unchanged state, contradictory source detail or unexpected new members block verification. |
| PF54-067 | Permission refusal is sanitised with no retry. |
| PF54-068 | Local audit enabled, disabled and unwritable paths cannot replay a mutation. |
| PF54-069 | Marker strings, comments, raw target, UUID and control text stay out of public output and audit across read, adapter, change and startup tests. |

## VM startup and integration

[Startup router](../../../tests/proxmox/vm-autostart.ps1), [service adapter](../../../tests/proxmox/autostart-adapter.ps1) and [isolated installation](../../../tests/proxmox/guest-packaging.ps1).

| Case | Checked behaviour |
| --- | --- |
| PF54-070 | Current power, automatic startup, service and HA appear independently. |
| PF54-071 | Name and ID agree. Missing onboot defaults to off in valid settings, ignoring autostart=1. |
| PF54-072 | Order and delay zero survive parsing, with distinct shutdown and next-guest timings. |
| PF54-073 | Service text and exit code distinguish disabled, masked, runtime-only, static and failed reads. |
| PF54-074 | Wrong or ambiguous connected node suppresses the service check and keeps configuration. |
| PF54-075 | Malformed settings remain unknown. Independent service result retained. |
| PF54-076 | HA-managed startup and templates receive separate explanations. Picker cancellation stops follow-up reads. |
| PF54-077 | Isolated installer manifest, both adapter files, saved server helper, handlers and all new help topics verified. |
| PF54-078 | Repeated profile loading preserves existing guest, tree and pool commands and a single PMX registration. |
| PF54-079 | See the [platform and gate results](verification.md). GitHub-only checks and live operation remain outside this run. |

## Existing installation

[Independent fixture and assertions](../../../tests/proxmox/resource-pool-existing.ps1) · [Rendered example](verification-help.txt#L539)

| Case | Checked behaviour |
| --- | --- |
| E1 | First read finds five roots, four children, five VMs and two templates with seven distinct IDs. |
| E2 | Business has zero direct guests and two under its children. |
| E3 | Empty-A and Empty-B remain visible in tree, list and individual status with zero guests. |
| E4 | Blue-Team and Green-Team resolve separately. Incorrect case fails. Templates 306 and 307 retain their classification. |
| E5 | Existing pool and membership stop without prompting. A genuine transfer preview warns about access and backups. |
| E6 | After external reassignment, the next tree shows the new path and the newly empty group with zero repairs. |
