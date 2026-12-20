# v5.7.0 implementation plan

Based on the [investigation](implementation-notes.md). Work against the checkout and isolated fixtures. Keep unrelated edits and private inputs out of release materials.

- [x] Extend the clone parser, review and revalidation. Preserve every existing form. Validate capacity, owner, target availability, setup compatibility and ordered steps. Keep one confirmation.
- [x] Add fixed management operations on both platforms. Provide an opt-in root installation, atomic one-shot record, post-start dispatch, bounded worker, status and guarded pending cancellation. Share the existing Debian file, identity and key checks.
- [x] Guard configuration, registration and start with fresh identity and direct membership checks. Follow the original job and boot. Report independent stage outcomes, recovery commands and one machine-readable result.
- [x] Exercise S01–S12 with ordered calls and counts, adverse changes, delayed and interrupted responses, replay and persistent state. Run offline suites on Windows and Linux. Check help, previews, cancellation and results through the public CLI.
- [x] Update the unified reference, usage and installation guides, changelog, master tracker, log and verification record.
- [ ] Demonstrate the combined flow and a second boot on a disposable Proxmox lab guest.

Release exception for v5.7.0 — the requested release proceeds with first-boot setup marked experimental. No disposable Proxmox host was available. The [offline checks](verification.md) exercise the installed helper and repeated event using simulated management services. The live demonstration remains open.

Rollback leaves created VMs, recovered files and outstanding jobs intact. Keep the installed helper available until all pending jobs are resolved.
