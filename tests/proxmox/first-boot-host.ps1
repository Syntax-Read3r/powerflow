# Optional offline integration. Only the disposable container sees fake system paths.
$ErrorActionPreference='Stop'
$base=(Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$mounts=@('components','platform' | ForEach-Object { '--mount'; "type=bind,source=$(Join-Path $base $_),target=/src/$_,readonly" })
$fixture=@'
set -euo pipefail
mkdir -p /etc/pve /run/systemd/system /var/lib/vz/snippets /run/qemu-server
cat >/usr/sbin/pvesm <<'STORAGE'
#!/bin/sh
case "$1" in
path) echo /var/lib/vz/snippets/powerflow-first-boot ;;
status) echo 'local dir active 10000 0 10000' ;;
*) exit 1 ;;
esac
STORAGE
cat >/usr/sbin/pvesh <<'INVENTORY'
#!/bin/sh
node=$(hostname -s)
case "$2" in
/cluster/resources) echo "[{\"type\":\"qemu\",\"vmid\":4102,\"node\":\"$node\",\"name\":\"lab-web\",\"pool\":\"Web/Demo\",\"status\":\"stopped\"}]" ;;
/nodes/*/qemu/4102/config)
    suffix=
    if test -e /tmp/attached; then suffix=',"hookscript":"local:snippets/powerflow-first-boot"'; fi
    echo "{\"name\":\"lab-web\",\"agent\":1,\"digest\":\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\",\"smbios1\":\"uuid=10000000-2222-3333-4444-555555555555\"$suffix}" ;;
/nodes/*/qemu/4102/status/current)
    if test -e /tmp/started; then echo '{"status":"running"}'; else echo '{"status":"stopped"}'; fi ;;
*) exit 1 ;;
esac
INVENTORY
cat >/usr/sbin/qm <<'QEMU'
#!/bin/sh
case "$*" in
"set 4102 --hookscript local:snippets/powerflow-first-boot --digest aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa") touch /tmp/attached ;;
"guest exec 4102 --timeout 15 -- /bin/bash "*)
    printf '{"exited":1,"exitcode":0,"out-data":"Uuid=10000000-2222-3333-4444-555555555555\\nStatic=lab-web\\nRunning=lab-web\\nSeal=%064d\\nHostname=%s\\nHosts=%s\\nResolved=1\\n"}\n' 0 "$(echo lab-web | base64)" "$(echo '127.0.1.1 lab-web' | base64)" ;;
"guest exec 4102 --timeout 15 -- /usr/bin/ssh-keygen "*)
    echo 'read' >>/tmp/keyreads
    echo '{"exited":1,"exitcode":0,"out-data":"256 SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA lab (ED25519)"}' ;;
*) exit 1 ;;
esac
QEMU
cat >/usr/bin/systemd-run <<'SERVICE'
#!/bin/bash
echo launch >>/tmp/services
while [[ $1 == -* ]]; do shift; done
printf '%s\n' "$@" >/tmp/dispatch
SERVICE
chmod 755 /usr/sbin/{pvesm,pvesh,qm} /usr/bin/systemd-run
bash /src/platform/linux/first-boot/install.sh
owner=$(hostname -s)
control=/usr/local/lib/powerflow-first-boot/control
hook=/var/lib/vz/snippets/powerflow-first-boot
job=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
"$control" check 4102 "$owner" | grep -q '"Available":true'
chmod 777 "$hook"
if "$control" check 4102 "$owner" 2>/dev/null; then exit 2; fi
chmod 700 "$hook"
echo 'PASS  Unsafe hook refused.'
"$control" register 4102 "$owner" "$job" 10000000-2222-3333-4444-555555555555 aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa lab-web Web/Demo
"$control" status 4102 "$owner" | grep -q '"Armed":true'
test "$(stat -c '%u:%a' /var/lib/powerflow/first-boot/4102.json)" = 0:600
"$control" check 4102 "$owner" | grep -q '"Available":false'
echo 'PASS  Pending job survived separate invocations. Reused slot refused.'
"$hook" 4102 pre-start
test ! -e /tmp/dispatch
echo $$ >/run/qemu-server/4102.pid
touch /tmp/started
"$hook" 4102 post-start
mapfile -t invocation </tmp/dispatch
[[ $invocation == "$control" && $(wc -l </tmp/dispatch) == 4 ]]
"$control" worker 4102 "$job"
"$control" status 4102 "$owner" >/tmp/result
grep -q '"State":"complete"' /tmp/result
"$hook" 4102 post-start
"$control" worker 4102 "$job"
test "$(wc -l </tmp/services)" = 1
test "$(wc -l </tmp/keyreads)" = 1
echo 'PASS  One dispatch and one verified matching-name fingerprint. No replay.'
'@
$fixture.Replace("`r",'')+"`nexit 0`n" | docker run --rm --pull=never --network none -i @mounts --entrypoint /bin/bash mcr.microsoft.com/powershell:latest -s
if ($LASTEXITCODE -ne 0) { throw "Isolated first-boot helper failed ($LASTEXITCODE)." }
