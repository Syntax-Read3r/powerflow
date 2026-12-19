# Guest management implementation notes

## Baseline and decisions

Development started from v5.2.1. The complete existing PMX regression runner passed before edits. The supplied kit contained two briefs, offline JSON and CSV evidence and a decoder test. This feature uses the PowerShell command line.

- `pmx guest` currently routes its zero- and one-argument forms to local inventory. Multiword forms are rejected. Extend that branch and retain the single-target behavior. Inline help currently retains VM names and option values, which prevents topic lookup. Map guest help through its catalog before the existing help path.
- Use the existing PMX VM resolver, node-scoped config and status queries. Preserve PMX management and guest SSH as independent connections. Native SSH `srv` currently uses `accept-new` for interactive sessions. Guest linking requires an already independently verified host key and a matching VM SMBIOS UUID. A saved name or address alone cannot establish identity. Guest writes must pin the verified key and verify guest UUID at execution.
- The existing management adapter merges native execution into a restricted operation catalog. Extend it with exactly the allowed agent reads and the separate VM rename. The agent JSON includes completion and truncation fields and already-decoded text. Never infer guest success from the outer process exit status.
- Use fixed, typed Debian command templates through the SSH adapter. Explicitly distinguish captured key-based reads, interactive account/password operations and privileged writes. Keep passwords inside native tools. Report missing evidence and unsupported states instead of guessing.
- Keep the existing amber confirmation and audit shape. Revalidate target identity and the relevant object before each write. Verify state separately. The original evidence shows a healthy container with no active publication; that discrepancy alone cannot establish a cause. Package and account operations must refuse unsafe or incomplete plans.

## Implementation checklist

- [x] Load a closed guest action catalog, argument validation, help and dispatch. Preserve legacy local routes and offline help.
- [x] Implement verified guest associations and SSH/agent transport with bounded outputs. Establish identity before reads and writes.
- [x] Implement hostname inspection, comparison and guarded change, then VM rename and fleet comparison.
- [x] Add guest health, service, local account, Docker and package workflows with feature-specific validation and verification.
- [x] Exercise the supplied 43-form inventory and evidence against the live router functions using offline fixtures. Add mutation, transport and safety regressions to the existing runner.
- [x] Verify help, legacy commands, packaging, architecture and Windows/Linux checks. Record results and actual rendered evidence. Update documentation and the v5.3.0 checklist.
- [ ] Live disposable-guest verification, including native interactive authentication and recovery, pending separate authorisation.
- [x] Release approved for v5.3.0. See the [release record](https://github.com/Syntax-Read3r/powerflow/releases/tag/v5.3.0) for the published assets.

All development evidence uses fake endpoints and simulated operations. Release verification uses isolated profiles and leaves live infrastructure untouched.
