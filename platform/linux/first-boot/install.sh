#!/bin/bash
# Explicit owner installation from a trusted checkout, separate from the profile installer.
set -euo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
umask 077
cd -- "$(dirname -- "$0")/../../.."
lib=/usr/local/lib/powerflow-first-boot
jobs=/var/lib/powerflow/first-boot
snippet=/var/lib/vz/snippets/powerflow-first-boot
[[ $EUID == 0 && -x /usr/bin/pwsh && -d /etc/pve && -d /run/systemd/system ]]
for tool in qm pvesm pvesh systemd-run; do command -v "$tool" >/dev/null; done
[[ $(pvesm path local:snippets/powerflow-first-boot) == "$snippet" ]]
pvesm status --content snippets --storage local | awk '$1=="local" && $2=="dir" && $3=="active"{ok=1} END{exit !ok}'
for dir in /usr /usr/local /usr/local/lib /var /var/lib /var/lib/vz /var/lib/vz/snippets /var/lib/powerflow; do
    if [[ ! -e $dir ]]; then mkdir -m 755 -- "$dir"; fi
    [[ -d $dir && ! -L $dir && $(stat -c '%u:%a' -- "$dir") =~ ^0:[0-7][0145][0145]$ ]]
done
for item in "$lib" "$snippet" "$jobs"; do
    if [[ -e $item || -L $item ]]; then echo "Existing $item. Inspect the installation and jobs before upgrading." >&2; exit 1; fi
done
mkdir -m 700 -- "$lib" "$jobs"
for file in platform/linux/first-boot/{host,jobs}.ps1 platform/linux/adapters/proxmox-management.ps1 \
    platform/common/{proxmox-management,guest-ssh,proxmox-agent,proxmox-resource-pools,proxmox-first-boot}.ps1 \
    components/shared/terminal.ps1 components/proxmox/{shared,disk-model,vm-read,guest-connection,guest-change,guest-agent,guest,resource-pool-catalog,clone-plan,clone-deployment}.ps1; do
    install -D -m 600 -- "$file" "$lib/$file"
done
cat >"$lib/control" <<'CONTROL'
#!/bin/sh
umask 077
exec /usr/bin/env -i HOME=/root LANG=C.UTF-8 PATH=/usr/sbin:/usr/bin:/sbin:/bin /usr/bin/pwsh -NoLogo -NoProfile -NonInteractive -File /usr/local/lib/powerflow-first-boot/platform/linux/first-boot/host.ps1 "$@"
CONTROL
cat >"$lib/hook" <<'HOOK'
#!/bin/sh
[ "$2" = post-start ] || exit 0
case "$1" in ''|*[!0-9]*) exit 1 ;; esac
umask 077
# Even a failed dispatch consumes this boot. Never fall through to a later boot.
mkdir -- "/var/lib/powerflow/first-boot/$1.consumed" 2>/dev/null || exit 0
exec /usr/local/lib/powerflow-first-boot/control hook "$1"
HOOK
chmod 700 "$lib/control" "$lib/hook"
install -m 700 -- "$lib/hook" "$snippet"
echo 'Installed the local first-boot helper. No VM configuration changed.'
