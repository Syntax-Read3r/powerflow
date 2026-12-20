# Both management transports execute the same fixed guest operations.
# No caller can supply a script, executable, file name or hosts-file body.
function Get-PmxAgentHostnameScript {
    param([switch]$Change)
    $common=@'
set -euo pipefail
export LC_ALL=C PATH=/usr/sbin:/usr/bin:/sbin:/bin
umask 077
inspect() {
  [[ $EUID == 0 && -f /etc/debian_version ]] || exit 41
  grep -qx "ID=debian" /etc/os-release || exit 41
  [[ ! -e /etc/cloud/cloud.cfg && ! -d /etc/cloud/cloud.cfg.d && ! -d /var/lib/cloud/instance ]] || exit 42
  for f in /etc/hostname /etc/hosts; do
    [[ -f "$f" && ! -L "$f" && -r "$f" && -w "$f" ]] || exit 43
    [[ $(stat -c "%u:%h:%a" "$f") =~ ^0:1:6[04][04]$ ]] || exit 43
    [[ $(stat -c "%s" "$f") -le 65536 ]] || exit 43
  done
  uuid=$(tr "[:upper:]" "[:lower:]" </sys/class/dmi/id/product_uuid)
  static=$(hostnamectl --static hostname)
  running=$(hostname)
  meta=$(stat -c "%u:%g:%a:%d:%i:%s:%y:%z" /etc/hostname /etc/hosts | sha256sum)
  state=$(sha256sum /etc/hostname /etc/hosts | sha256sum)
  seal=$(printf "%s\n" "$uuid" "$static" "$running" "$meta" "$state" | sha256sum)
  seal=${seal%% *}
}
inspect
'@
    if (!$Change) {
        $scriptText=@'
printf "Uuid=%s\nStatic=%s\nRunning=%s\nSeal=%s\n" "$uuid" "$static" "$running" "$seal"
printf "Hostname="
base64 -w0 /etc/hostname
printf "\nHosts="
base64 -w0 /etc/hosts
printf "\n"
if getent ahostsv4 "$static" | awk "\$1==\"127.0.1.1\"{ok=1} END {exit !ok}"; then echo Resolved=1; else echo Resolved=0; fi
'@
    } else {
        $scriptText=@'
old=$1
next=$2
expected=$3
reviewed=$4
backup=/var/backups/powerflow-hostname-$5
key=$6
guard() {
  [[ "$seal" == "$expected" && "$static" == "$old" && "$running" == "$old" && "$old" != "$next" ]] || exit 44
  if [[ "$key" != unavailable ]]; then
    read -r bits actual rest < <(/usr/bin/ssh-keygen -l -E sha256 -f /etc/ssh/ssh_host_ed25519_key.pub)
    [[ "$actual" == "$key" && "$bits" == 256 && "$rest" == *"(ED25519)" ]] || exit 45
  fi
}
guard
[[ -d /var/backups && ! -L /var/backups && $(stat -c "%u" /var/backups) == 0 ]]
mkdir -m 700 -- "$backup"
cp -p -- /etc/hostname /etc/hosts "$backup/"
cmp -s /etc/hosts "$backup/hosts"
cmp -s /etc/hostname "$backup/hostname"
tmp=$(mktemp /etc/.powerflow-hosts.XXXXXXXX)
trap "rm -f -- \"$tmp\"" EXIT
sed -E "s/^([[:blank:]]*127[.]0[.]1[.]1[[:blank:]]+([^#[:blank:]]+[[:blank:]]+)*)$old([[:blank:]]|#|$)/\\1$next\\3/" "$backup/hosts" |
  sed -E "s/^([[:blank:]]*127[.]0[.]1[.]1[[:blank:]]+([^#[:blank:]]+[[:blank:]]+)*)$old[.]/\\1$next./" >"$tmp"
hash=$(sha256sum "$tmp")
[[ "${hash%% *}" == "$reviewed" ]] || exit 46
chown --reference="$backup/hosts" "$tmp"
chmod --reference="$backup/hosts" "$tmp"
inspect
guard
mv -fT -- "$tmp" /etc/hosts
hostnamectl set-hostname "$next"
[[ -f /etc/hostname && ! -L /etc/hostname ]]
chown --reference="$backup/hostname" /etc/hostname
chmod --reference="$backup/hostname" /etc/hostname
printf "Saved=%s\n" "$backup"
'@
    }
    ($common+"`n"+$scriptText).Replace("`r",'')
}

function New-PmxAgentSetupTokens {
    param([string]$Operation,[hashtable]$Parameters,[switch]$Change)
    $bad=New-PmxManagementTokenResult $false @() 'Invalid fixed guest operation or arguments.'
    $keys=@('Vmid','Node')
    if ($Change) {
        if ($Operation -cne 'vm-guest-hostname-sync') { return $bad }
        $keys+=@('Old','Next','Seal','Reviewed','Nonce','Fingerprint')
    } elseif ($Operation -cnotin 'vm-guest-fingerprint','vm-guest-hostname-state') { return $bad }
    if ($Parameters.Count -ne $keys.Count -or @($keys | Where-Object { !$Parameters.ContainsKey($_) }).Count) { return $bad }
    $id=ConvertTo-PmxManagementVmid $Parameters.Vmid
    if (!$id -or $Parameters.Vmid -is [array] -or $id -match '\s' -or $Parameters.Node -isnot [string] -or
        $Parameters.Node -match '\s' -or !(Get-PmxManagementNode $Parameters).Success) { return $bad }
    $tokens=@('qm','guest','exec',"$id",'--timeout','15','--')
    if ($Operation -ceq 'vm-guest-fingerprint') {
        $tokens+=@('/usr/bin/ssh-keygen','-l','-E','sha256','-f','/etc/ssh/ssh_host_ed25519_key.pub')
    } else {
        $tokens+=@('/bin/bash','--noprofile','--norc','-c',(Get-PmxAgentHostnameScript -Change:$Change),'powerflow')
        if ($Change) {
            foreach ($key in $keys[2..7]) {
                $value=$Parameters[$key]
                $pattern=switch ($key) {
                    Old { '\A[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\z' }
                    Next { '\A[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\z' }
                    Nonce { '\A[a-f0-9]{32}\z' }
                    Fingerprint { '\A(?:unavailable|SHA256:[A-Za-z0-9+/]{43})\z' }
                    default { '\A[a-f0-9]{64}\z' }
                }
                if ($value -isnot [string] -or $value -cnotmatch $pattern) { return $bad }
                $tokens+=$value
            }
        }
    }
    New-PmxManagementTokenResult $true $tokens ''
}

function Get-PmxAgentRemoteTokens {
    param([string[]]$Tokens)
    if ($Tokens.Count -gt 12 -and $Tokens[7] -ceq '/bin/bash' -and $Tokens[11] -and $Tokens[12] -ceq 'powerflow') {
        # OpenSSH concatenates the remote arguments. Quote only the fixed Bash program.
        $Tokens=$Tokens.Clone()
        if ($Tokens[11].Contains("'")) { throw 'Unexpected quoting in fixed operation.' }
        $Tokens[11]="'"+$Tokens[11]+"'"
    }
    $Tokens
}

function ConvertFrom-PmxAgentSetupReply {
    param($Run)
    if (!$Run.Success) {
        $kind=if ($Run.Error -match 'timeout|timed out') { 'timeout' }
            elseif ($Run.Error -match 'denied|not authorized') { 'permission-denied' }
            elseif ($Run.Error -match 'agent') { 'agent-unavailable' } else { 'unconfirmed' }
        return New-PmxManagementResult $false $null 'Guest operation was not confirmed.' $Run.ExitCode $Run.NativeCommand $kind
    }
    ConvertFrom-PmxManagementDocument $Run -ObjectOnly
}
