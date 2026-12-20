# ZFS mirror expansion findings · 20 December 2026

Baseline `943fd54` is v5.4.0. There is no remote v5.5.0 tag. The v5.5.0 handoff is a CLI proposal with a synthetic acceptance case. There are no HTML references. Other plans, storage changes and release work are outside this update.

## Behaviour observed before changes

- The offline dispatcher returned “Unknown pmx command 'zfs'” and treated `zfs plan labpool` as a help topic. Keep help offline and remove operands before topic lookup. Preserve the separate storage, resource pool, guest disk and capacity routes. The baseline Windows PMX suite exited 0.
- The existing pool list reports aggregate capacity. It cannot establish which disks are partners. The disk inventory combines lsblk, sysfs and Proxmox, but a missing probe can resemble an empty collection. Require independent identity, geometry, partition and use checks before offering a disk.
- The capacity checker combines reusable read-only probes with the f3probe prerequisite. Move only the common work behind a private helper. Keep all existing capacity restrictions and locks. Missing namespace reads, indirect device references and stale by-id links need special care.
- The [OpenZFS status format](https://manpages.debian.org/trixie/zfsutils-linux/zpool-status.8.en.html) and [implementation](https://github.com/openzfs/zfs/blob/zfs-2.3.4/cmd/zpool/zpool_main.c) distinguish stored paths from display names. Keep pool, mirror and leaf GUIDs as text. Resolve partition parents through the kernel. Use a separate exact capacity query. A past scrub does not cover new media.
- [OpenZFS add](https://manpages.debian.org/trixie/zfsutils-linux/zpool-add.8.en.html) can preview the combined tree but the preview cannot guarantee a successful add. Compare the entire named old tree and each new pair. Check actual mirror alignment with GUID-bound configuration evidence. [zdb output](https://manpages.debian.org/trixie/zfsutils-linux/zdb.8.en.html) can change, so fail closed on unrecognised structures.
- The proposal requires disposable Proxmox hardware validation before enabling writes. No such lab is available here. Ship a native boundary that can issue only previews, and test the single-attempt apply lifecycle with an in-memory mutation double. No bypass switch. No access to an operator's pool or physical disks.
