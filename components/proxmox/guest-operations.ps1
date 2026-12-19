# Fixed Debian operation scripts. All caller-controlled values are either validated
# identifiers or encoded data. No operation permits arbitrary shell commands.
function Get-PmxGuestBase64 {
    param([string]$Text)
    return [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($Text))
}

function Get-PmxGuestScriptBase64 {
    param([string]$Script)
    return Get-PmxGuestBase64 ($Script -replace "`r`n", "`n")
}

function New-PmxGuestRemoteScript {
    param([string]$Operation, [string]$Operand, [int]$Lines = 50, [string]$Uuid, $Plan, [switch]$Apply)
    $invalid = [pscustomobject]@{ Success = $false; Script = ''; Interactive = $false }
    $route = Get-PmxGuestCatalog | Where-Object Id -ceq $Operation | Select-Object -First 1
    if ($Operation -notin @('identity','upgrade verify') -and -not $route) { return $invalid }
    if ($Operand -and (-not $route -or -not (Test-PmxGuestOperand $route.Operand $Operand))) { return $invalid }
    if ($route.Operand -and -not $route.OptionalOperand -and -not $Operand) { return $invalid }
    if ($Lines -lt 1 -or $Lines -gt 500 -or ($Apply -and $route.Effect -ne 'Change')) { return $invalid }
    if ($Uuid -and $Uuid -cnotmatch '^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$') { return $invalid }
    $preamble = @'
set -eu
export LC_ALL=C PATH=/usr/sbin:/usr/bin:/sbin:/bin
uuid_read() { cat /sys/class/dmi/id/product_uuid 2>/dev/null || sudo -n cat /sys/class/dmi/id/product_uuid 2>/dev/null; }
'@
    if ($Uuid) { $preamble += "`n" + ('test "$(uuid_read | tr A-F a-f)" = ''{0}'' || exit 78' -f $Uuid) }
    $interactive = $false
    $scriptBody = ''
    $unit = if ($route.Operand -eq 'unit' -and $Operand -notlike '*.service') { "$Operand.service" } else { $Operand }
    $serviceState = "systemctl show --no-pager -p Id -p LoadState -p ActiveState -p SubState -p UnitFileState -p Result -p CanReload -p InvocationID -- '$unit'"
    $accountState = @'
record=$(awk -F: -v name='@USER@' '$1==name {print $1 ":" $3 ":" $4 ":" $6 ":" $7}' /etc/passwd)
if [ -z "$record" ]; then printf 'Exists=no\n'; exit 0; fi
printf 'Exists=yes\nAccount=%s\n' "$record"
printf 'Groups=%s\n' "$(id -nG '@USER@')"
home_path=$(printf '%s\n' "$record" | cut -d: -f4)
if [ -d "$home_path" ]; then printf 'HomeOwner=%s\n' "$(stat -c %u -- "$home_path" 2>/dev/null || true)"; else printf 'HomeOwner=unknown\n'; fi
status=$(passwd -S '@USER@' 2>/dev/null || sudo -n passwd -S '@USER@' 2>/dev/null) || status=unknown
printf 'PasswordStatus=%s\n' "$(printf '%s\n' "$status" | awk '{print ($2 ? $2 : "unknown")}')"
if [ "$(id -u)" = 0 ]; then
    policy=$(sudo -l -U '@USER@' 2>&1) && administrator=yes || administrator=unknown
else
    policy=$(sudo -n sudo -l -U '@USER@' 2>&1) && administrator=yes || administrator=unknown
fi
if [ "$administrator" = unknown ] && printf '%s\n' "$policy" | grep -Fq 'is not allowed to run sudo'; then administrator=no; fi
printf 'Admin=%s\n' "$administrator"
'@
    $accountState = $accountState.Replace('@USER@', $Operand)
    $dockerGuard = @'
test "${DOCKER_HOST:-unix:///var/run/docker.sock}" = unix:///var/run/docker.sock || exit 79
test "${DOCKER_CONTEXT:-default}" = default || exit 79
test "$(docker context show)" = default || exit 79
d() { docker --host unix:///var/run/docker.sock "$@"; }
'@
    $dockerState = $dockerGuard + "`n" + @'
test "$(d inspect --type container --format '{{.Name}}' '@CONTAINER@')" = '/@CONTAINER@' || exit 79
d inspect --type container --format 'Id={{.Id}}
Running={{.State.Running}}
Status={{.State.Status}}
Health={{if .State.Health}}{{.State.Health.Status}}{{else}}unknown{{end}}
RestartCount={{.RestartCount}}
StartedAt={{.State.StartedAt}}
NetworkMode={{.HostConfig.NetworkMode}}
Networks={{json .NetworkSettings.Networks}}
Configured={{json .HostConfig.PortBindings}}
Active={{json .NetworkSettings.Ports}}' '@CONTAINER@'
'@
    $dockerState = $dockerState.Replace('@CONTAINER@', $Operand)
    $hostnameState = @'
printf 'Static=%s\n' "$(hostnamectl --static hostname)"
printf 'Runtime=%s\n' "$(hostname)"
printf 'LocalResolved=%s\n' "$(getent hosts "$(hostname)" | awk '{print $1}' | paste -sd, - || true)"
if [ -e /etc/cloud/cloud.cfg ] || [ -d /etc/cloud/cloud.cfg.d ]; then printf 'Managed=review\n'; else printf 'Managed=no\n'; fi
if [ -f /etc/hosts ] && [ ! -L /etc/hosts ]; then
    printf 'HostsHash=%s\n' "$(sha256sum /etc/hosts | cut -d ' ' -f 1)"
    printf 'Hosts=%s\n' "$(base64 -w0 /etc/hosts)"
else printf 'HostsHash=unknown\n'; fi
'@
    $packageState = @'
printf 'CacheTime=%s\n' "$(find /var/lib/apt/lists -maxdepth 1 -type f -name '*InRelease' -printf '%T@\n' | sort -n | head -n1 | cut -d. -f1)"
printf 'Held=%s\n' "$(apt-mark showhold | paste -sd, -)"
audit=$(dpkg --audit)
if [ -n "$audit" ]; then printf 'PackageAudit=review\n'; else printf 'PackageAudit=clean\n'; fi
if [ -e /var/run/reboot-required ]; then printf 'RebootPending=yes\n'; else printf 'RebootPending=no\n'; fi
simulation=$(apt-get -s -o APT::Get::AllowUnauthenticated=false upgrade 2>&1)
printf '%s\n' "$simulation" | grep -E '^(Inst |Conf |Remv |Purg |[0-9]+ upgraded,|W:|E:|WARNING:)|DOWNGRADED'
'@
    if (-not $Apply) {
        $scriptBody = switch -Regex ($Operation) {
            '^upgrade verify$' {
                $packages = @($Plan.Packages)
                if (-not $packages.Count -or @($packages | Where-Object { $_ -cnotmatch '^[a-z0-9][a-z0-9+.-]*(?::[a-z0-9-]+)?=[A-Za-z0-9.+:~_-]+$' }).Count) { return $invalid }
                $names = @($packages | ForEach-Object { ($_ -split '=', 2)[0] })
                ('for pkg in {0}; do version=$(dpkg-query -W -f=''${{Version}}'' "$pkg"); printf ''%s=%s\n'' "$pkg" "$version"; done' -f ($names -join ' ')); break
            }
            '^identity$' { @'
printf 'Uuid=%s\n' "$(uuid_read || true)"
printf 'Login=%s\nUid=%s\nHostname=%s\n' "$(id -un)" "$(id -u)" "$(hostname)"
. /etc/os-release
printf 'Os=%s\nVersion=%s\nInit=%s\n' "$ID" "$VERSION_ID" "$(cat /proc/1/comm)"
'@; break }
            '^whoami$' { 'id'; break }
            '^os$' { '. /etc/os-release; printf "Distribution=%s\nVersion=%s\n" "$ID" "$VERSION_ID"; uname -srmo'; break }
            '^uptime$' { 'uptime; cat /proc/uptime'; break }
            '^health$' { 'for part in load memory filesystem services; do printf "\n%s\n" "$part"; case "$part" in load) uptime;; memory) free -h;; filesystem) df -hT;; services) systemctl --failed --no-pager --plain;; esac || printf "Unavailable: %s\n" "$part"; done'; break }
            '^storage$' { 'df -hT; lsblk -o NAME,FSTYPE,SIZE,MOUNTPOINT'; break }
            '^network$' { 'interfaces=$(ip -j -d address show); routes=$(ip -j route show); routes6=$(ip -j -6 route show); printf "Interfaces=%s\nRoutes=%s\nRoutes6=%s\n" "$interfaces" "$routes" "$routes6"; printf "Dns=%s\n" "$(awk ''$1=="nameserver" {print $2}'' /etc/resolv.conf | paste -sd, -)"'; break }
            '^ports$' { 'ss -lntup; printf "Process visibility depends on the guest login.\n"'; break }
            '^failed$' { 'systemctl --failed --no-pager --plain'; break }
            '^hostname(?: |$)' { $hostnameState; break }
            '^service list$' { 'systemctl list-units --all --type=service --no-pager --plain; systemctl list-unit-files --type=service --no-pager'; break }
            '^service logs$' { "journalctl --no-pager -u '$unit' -n $Lines 2>&1"; break }
            '^service ' {
                'state=$(' + $serviceState + ') || { printf ''%s\n'' "$state" | grep -qx ''LoadState=not-found'' || exit 1; }; printf ''%s\n'' "$state"'; break
            }
            '^user list$' { 'awk -F: ''$3>=1000 && $3<65534 {print $1, $3, $6, $7}'' /etc/passwd'; break }
            '^user ' { $accountState; break }
            '^docker list$' { $dockerGuard + "`n" + 'd ps -a --format ''{{.Names}} | {{.Status}} | {{.Ports}}'''; break }
            '^docker logs$' { $dockerGuard + "`n" + ('test "$(d inspect --type container --format ''{{.Name}}'' ''{0}'')" = ''/{0}''; d logs --tail {1} ''{0}'' 2>&1' -f $Operand,$Lines); break }
            '^docker diagnose$' { $dockerState + "`n" + 'printf "Addresses=%s\n" "$(ip -j address show)"'; break }
            '^docker ' { $dockerState; break }
            '^(updates|upgrade)$' { $packageState; break }
        }
    } else {
        # Mutations run on the same verified guest and use the state reviewed by the
        # component. Privileged operations use the native terminal for sudo prompts.
        if (-not $Plan) { return $invalid }
        $requiresRoot = $true
        switch -Regex ($Operation) {
            '^hostname (set|sync)$' {
                if (-not (Test-PmxGuestName $Plan.Next) -or -not (Test-PmxGuestName $Plan.Old) -or "$($Plan.HostsHash)" -cnotmatch '^[a-f0-9]{64}$') { return $invalid }
                $scriptBody = @'
test "$(hostname)" = '@OLD@' && test "$(hostnamectl --static hostname)" = '@OLD@' || exit 78
test ! -e /etc/cloud/cloud.cfg && test ! -d /etc/cloud/cloud.cfg.d || exit 78
test -f /etc/hosts && test ! -L /etc/hosts || exit 78
test "$(sha256sum /etc/hosts | cut -d ' ' -f 1)" = '@HASH@' || exit 78
backup=$(mktemp -d /etc/powerflow-hostname.XXXXXXXX)
chmod 700 "$backup"
cp -a /etc/hosts "$backup/hosts"
cp -a /etc/hostname "$backup/hostname"
printf 'Recovery files: %s\n' "$backup"
if [ '@EDIT@' = yes ]; then
    tmp=$(mktemp /etc/.powerflow-hosts.XXXXXXXX)
    trap 'rm -f -- "$tmp"' EXIT HUP INT TERM
    cp -a /etc/hosts "$tmp"
    printf %s '@DATA@' | base64 -d > "$tmp"
    test -f /etc/hosts && test ! -L /etc/hosts && test "$(sha256sum /etc/hosts | cut -d ' ' -f 1)" = '@HASH@' || exit 78
    mv -T -- "$tmp" /etc/hosts
fi
hostnamectl set-hostname '@NEXT@'
'@
                $scriptBody = $scriptBody.Replace('@OLD@',$Plan.Old).Replace('@NEXT@',$Plan.Next).Replace('@HASH@',$Plan.HostsHash).Replace('@EDIT@',$(if ($Plan.EditHosts) { 'yes' } else { 'no' })).Replace('@DATA@',(Get-PmxGuestBase64 $Plan.Hosts))
                break
            }
            '^service (start|stop|restart|reload|enable|disable)$' {
                $verb = $Operation.Split(' ')[1]
                if ($unit -match '^(ssh|sshd|network|networking|systemd-networkd|NetworkManager|qemu-guest-agent|dbus|systemd-resolved|wg-quick)(?:[.@-]|$)' -or "$($Plan.StateHash)" -cnotmatch '^[a-f0-9]{64}$') { return $invalid }
                $scriptBody = ('test "$(' + $serviceState + ' | sha256sum | cut -d '' '' -f 1)" = ''{0}'' || exit 78' -f $Plan.StateHash) + "`n" + "pf_elevate systemctl $verb -- '$unit'"
                break
            }
            '^user password$' {
                if ("$($Plan.Login)" -cnotmatch '^[a-z_][a-z0-9_-]{0,31}$') { return $invalid }
                $scriptBody = 'test "$(id -un)" = ''{0}'' || exit 78; exec passwd' -f $Plan.Login
                $requiresRoot = $false; $interactive = $true; break
            }
            '^user (add|reset-password|lock|unlock)$' {
                if ($Operand -eq 'root' -or "$($Plan.StateHash)" -cnotmatch '^[a-f0-9]{64}$') { return $invalid }
                # Re-read the local account metadata inside the elevated operation.
                $encodedState = Get-PmxGuestScriptBase64 $accountState
                $scriptBody = ('test "$(/bin/sh -c "$(printf %s {0} | base64 -d)" | sha256sum | cut -d '' '' -f 1)" = ''{1}'' || exit 78' -f $encodedState,$Plan.StateHash) + "`n"
                $scriptBody += switch ($Operation) {
                    'user add' { "pf_elevate useradd -m -U -s /bin/bash '$Operand'" }
                    'user reset-password' { "pf_elevate passwd '$Operand'" }
                    'user lock' { "pf_elevate passwd -l '$Operand'" }
                    'user unlock' { "pf_elevate passwd -u '$Operand'" }
                }
                break
            }
            '^docker (start|stop|restart)$' {
                if ("$($Plan.ContainerId)" -cnotmatch '^[a-f0-9]{64}$' -or "$($Plan.StateHash)" -cnotmatch '^[a-f0-9]{64}$') { return $invalid }
                $encodedState = Get-PmxGuestScriptBase64 $dockerState
                $scriptBody = $dockerGuard + "`n" + ('test "$(/bin/sh -c "$(printf %s {0} | base64 -d)" | sha256sum | cut -d '' '' -f 1)" = ''{1}'' || exit 78' -f $encodedState,$Plan.StateHash) + "`n" + "d $($Operation.Split(' ')[1]) '$($Plan.ContainerId)'"
                $requiresRoot = $false; break
            }
            '^upgrade$' {
                $packages = @($Plan.Packages)
                if (-not $packages.Count -or @($packages | Where-Object { $_ -cnotmatch '^[a-z0-9][a-z0-9+.-]*(?::[a-z0-9-]+)?=[A-Za-z0-9.+:~_-]+$' }).Count -or "$($Plan.StateHash)" -cnotmatch '^[a-f0-9]{64}$') { return $invalid }
                $encodedState = Get-PmxGuestScriptBase64 $packageState
                $scriptBody = ('test "$(/bin/sh -c "$(printf %s {0} | base64 -d)" | sha256sum | cut -d '' '' -f 1)" = ''{1}'' || exit 78' -f $encodedState,$Plan.StateHash) + "`n"
                $expectedPackages = Get-PmxGuestBase64 (($packages | Sort-Object) -join "`n")
                $pkgArgs = $packages -join ' '
                $scriptBody += "apt-get -s --only-upgrade --no-remove -o APT::Get::AllowUnauthenticated=false install $pkgArgs" + "`n"
                $scriptBody += @'
simulation=$(apt-get -s --only-upgrade --no-remove -o APT::Get::AllowUnauthenticated=false install @PACKAGES@ 2>&1)
if printf '%s\n' "$simulation" | grep -Eq '^(Remv|Purg|W:|E:|WARNING:)|^Inst [^ ]+ \(|DOWNGRADED|unauthenticated'; then exit 78; fi
actual=$(printf '%s\n' "$simulation" | sed -n 's/^Inst \([^ ]*\) \[[^]]*\] (\([^ ]*\).*/\1=\2/p' | sort)
test "$actual" = "$(printf %s @EXPECTED@ | base64 -d)" || exit 78
pf_elevate apt-get --only-upgrade --no-remove -o APT::Get::AllowUnauthenticated=false install @PACKAGES@
'@.Replace('@PACKAGES@',$pkgArgs).Replace('@EXPECTED@',$expectedPackages)
                break
            }
        }
        if (-not $scriptBody) { return $invalid }
        if ($requiresRoot -and $Operation -like 'hostname *') {
            $encodedBody = Get-PmxGuestScriptBase64 ("set -eu`nexport LC_ALL=C PATH=/usr/sbin:/usr/bin:/sbin:/bin`n" + $scriptBody)
            $scriptBody = 'if [ "$(id -u)" = 0 ]; then exec /bin/sh -c "$(printf %s ' + $encodedBody + ' | base64 -d)"; else exec sudo /bin/sh -c "$(printf %s ' + $encodedBody + ' | base64 -d)"; fi'
            $interactive = $true
        } elseif ($requiresRoot) {
            # Authenticate before rechecking object state, then elevate only the
            # approved native operation. sudo -n never opens a second delayed prompt.
            $privilegeCheck = @'
if [ "$(id -u)" != 0 ]; then sudo -v; fi
pf_elevate() { if [ "$(id -u)" = 0 ]; then "$@"; else sudo -n "$@"; fi; }
'@
            $scriptBody = $privilegeCheck + "`n" + $scriptBody
            $interactive = $true
        }
    }
    if (-not $scriptBody) { return $invalid }
    return [pscustomobject]@{ Success = $true; Script = (($preamble + "`n" + $scriptBody) -replace "`r`n", "`n"); Interactive = $interactive }
}
