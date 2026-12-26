# v5.9.5 investigation · 26 December 2026

The owner requested work on the next planned version after publication of v5.9.4. Baseline `c5efbd7` passed its 14 jobs. Its verified register has 150 Windows and 146 Linux registrations with 136 and 132 overview rows respectively in the standard test environment. Keep deferred commands deferred. A private working snapshot includes earlier local folder sizing and plan edits, separate from that tag. The reference is [Markdown terminal previews](terminal-previews.md). There are no supplied HTML views.

## Reproduced before changes

I ran the existing host renderers against synthetic PowerShell results. The managed reader used a successful connection fixture and one request per render. Human output went to the information stream. The same fixture returned exact raw JSON through the success stream, with one object for a **single** storage result and an array for two. An empty collection piped into the JSON writer returned a null record. Retain these historical shapes and avoid normalising the payload. No other request or mutation ran.

```text
Version       example/9.2.3/build
Kernel        7.0.12-1-pve
Uptime        0m
CPU           0.0% · 0 logical CPUs
Memory        0 B of 8 GiB
Root disk     12 GiB of 64 GiB

STORAGE  TYPE  USED    AVAILABLE  TOTAL    STATE
image-c  dir   0 B     0 B        0 B      active
image-d  dir   40 GiB  60 GiB     100 GiB  active
```

CPU, logical count, uptime and used memory were absent. Root reported 48 GiB available. Only availability (zero) and inactivity were reported for image-c. Neither availability nor state was returned for image-d. The defaults, orphan fields from other response types and arithmetic fallback in `host.ps1` manufacture evidence. Quantities must stay separate through formatting. If rounded values look equal, show the raw ratio. Retain the exact legacy `SizeDisplay` used in disk JSON.

The local adapter under a simulated failed cluster, guest and storage read produced `0 running of 1`, `0 active of 1`, an empty storage name, and guest `0 CT` with 0 B used. A null wrapped as an array becomes an item. The ZFS view also claimed no pools. Preserve success and shape before enumeration. The current node lookup and cluster detail read both call cluster status. Reuse a single response for the dashboard. Preserve the hostname fallback, existing ZFS fallback when necessary and unchanged callers outside display. Separate an empty list from null or a failed command.

## Additional conflicts

- The prior tree counts cells but most other limits count UTF-16 units. Use one text-element measurement and keep original selection and JSON values separate. Never remove IDs when two labels share a prefix.
- Independent imports in tests and the Linux first-boot bundle require an explicit dependency path. Keep terminal capability checks behind the adapter boundary. Keep the scope and streams of native commands intact.
- Existing storage tests demand legacy GB strings for powers of 1024. Update their labels while retaining boundaries and byte arithmetic. No change to accepted input syntax, scan count, action selection or thresholds.
- Health, configured VM size, guest runtime, ZFS allocation and node storage do not report the same quantities. Preserve domain-specific labels. Do not infer backend relationships.
- Reuse the approved six phases. Real hosts, credentials, user settings, enrolment, publication and a first-time reader study remain outside isolated testing.
