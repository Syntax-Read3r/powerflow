# Optional integration check. Requires a locally cached PowerShell Linux image.
# No host mounts, networking, live guest, host keys or changes outside container tmpfs.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '../../platform/common/proxmox-agent.ps1')
$harness=@'
set -eu
cd /tmp
mkdir -p fixture/etc fixture/backups fixture/sys
touch fixture/etc/debian_version
echo ID=debian >fixture/etc/os-release
echo lab-base >fixture/etc/hostname
echo 10000000-2222-3333-4444-555555555555 >fixture/sys/product_uuid
printf '127.0.0.1 localhost\n  127.0.1.1\tlab-base.demo.test lab-base  alias # lab-base\n::1 localhost\n' >fixture/etc/hosts
cp fixture/etc/hosts /tmp/initial
chmod 640 fixture/etc/hosts
sed 's/\tlab-base.demo.test lab-base/\tlab-web.demo.test lab-web/' /tmp/initial >/tmp/expected
function hostname() { cat /tmp/fixture/etc/hostname; }
function hostnamectl() {
  if [[ "$1" == '--static' ]]; then hostname; else
    [[ "$1" == set-hostname && "$2" == lab-web ]]
    echo "$2" > /tmp/fixture/etc/hostname
  fi
}
function getent() { echo "127.0.1.1 STREAM $2"; }
function fakekey() { echo '256 SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA lab (ED25519)'; }
export -f hostname hostnamectl getent fakekey
/bin/bash -c 'READ_PROGRAM' powerflow >/tmp/state
seal=$(grep '^Seal=' /tmp/state | cut -d= -f2)
reviewed=$(sha256sum /tmp/expected | cut -d' ' -f1)
nonce=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
key=SHA256:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
if /bin/bash -c 'WRITE_PROGRAM' powerflow lab-base lab-web bad "$reviewed" "$nonce" "$key"; then exit 2; else [[ $? -eq 44 ]]; fi
[[ -z "$(ls fixture/backups)" ]]
if /bin/bash -c 'WRITE_PROGRAM' powerflow lab-base lab-web "$seal" "$reviewed" "$nonce" incorrect; then exit 2; else [[ $? -eq 45 ]]; fi
[[ -z "$(ls fixture/backups)" ]]
echo 'PASS  Drift and changed key stopped before backups.'
/bin/bash -c 'WRITE_PROGRAM' powerflow lab-base lab-web "$seal" "$reviewed" "$nonce" "$key" >/tmp/response
grep -q '^Saved=' /tmp/response
backup=fixture/backups/powerflow-hostname-$nonce
cmp /tmp/initial "$backup/hosts"
grep -qx lab-base "$backup/hostname"
[[ $(stat -c '%a' "$backup") == 700 && $(stat -c '%a' fixture/etc/hosts) == 640 && $(stat -c '%a' fixture/etc/hostname) == 644 ]]
echo 'PASS  Both original files backed up under 0700. File permissions retained.'
cmp /tmp/expected fixture/etc/hosts
echo 'PASS  Exact replacement preserved aliases, tabs, comments, localhost and IPv6.'
/bin/bash -c 'READ_PROGRAM' powerflow >/tmp/state
grep -qx Running=lab-web /tmp/state
grep -qx Static=lab-web /tmp/state
grep -qx Resolved=1 /tmp/state
echo 'PASS  Fresh synthetic name and resolution checks.'
'@
foreach ($change in $false,$true) {
    $code=(Get-PmxAgentHostnameScript -Change:$change).Replace('/etc/','/tmp/fixture/etc/').Replace('/sys/class/dmi/id/','/tmp/fixture/sys/').Replace('/var/backups','/tmp/fixture/backups').Replace('/var/lib/cloud/','/tmp/fixture/cloud/').Replace('/usr/bin/ssh-keygen','fakekey')
    if ($code.Contains("'")) {throw 'Unsupported quoting'}
    $harness=$harness.Replace($(if ($change){'WRITE_PROGRAM'}else{'READ_PROGRAM'}),$code)
}
$harness.Replace("`r",'')+"`nexit 0`n" | docker run --pull=never --rm --network none --read-only --tmpfs /tmp -i --entrypoint /bin/bash mcr.microsoft.com/powershell:latest -s
if ($LASTEXITCODE -ne 0) { throw "Isolated guest file checks failed ($LASTEXITCODE)." }
