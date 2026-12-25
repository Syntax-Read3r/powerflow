# Opt-in Linux pseudo-terminal test. Run under script(1) with a disposable Linux root user.
# Substitute both absolute paths in memory before loading the adapter. Never install a shim.
. (Join-Path $PSScriptRoot resource-pool-fixture.ps1)
if (!$IsLinux -or [Console]::IsInputRedirected -or [Console]::IsOutputRedirected) { throw 'Requires a Linux pseudo-terminal' }
$script:forbid=$true
foreach ($module in 'guest-connection','console-inventory','console') { . (Join-Path $root "components/proxmox/$module.ps1") }
$folder=[IO.Directory]::CreateTempSubdirectory('pf-console-')
try {
    $dir=$folder.FullName
    if ($dir -cnotmatch '\A/[A-Za-z0-9._/-]+\z') { throw 'Use a simple temporary path' }
    $adapter=Get-Content -Raw -LiteralPath (Join-Path $root 'platform/linux/adapters/proxmox-console.ps1')
    $adapter=$adapter.Replace('/usr/bin/pvesh',"$dir/read").Replace('/usr/sbin/qm',"$dir/client")
    if ($adapter -match '/usr/(s?bin)/(qm|pvesh)' -or !$adapter.Contains("$dir/read") -or !$adapter.Contains("$dir/client")) { throw 'Invalid shim boundary' }
    . ([scriptblock]::Create($adapter))
    function Test-ProxmoxSupport { $true }
    $reader=@'
#!/bin/sh
set -eu
dir=$(dirname "$0")
echo "$*" >> "$dir/args"
[ "$1" = --noproxy ] && [ "$2" = get ] || exit 20
case "$3" in
    /cluster/status) echo '[{"type":"node","local":1,"name":"lab-a"}]' ;;
    /nodes/lab-a/qemu)
        [ "$4 $5" = '--full 1' ] || exit 21
        n=$(cat "$dir/count")
        printf '['
        while [ "$n" -gt 0 ]; do
            id=$((100+n))
            template=0
            [ "$id" != 101 ] || template=1
            printf '{"vmid":%s,"name":"demo-%s","status":"running","qmpstatus":"running","pid":%s,"template":%s}' "$id" "$id" "$id" "$template"
            n=$((n-1))
            if [ "$n" -gt 0 ]; then printf ','; fi
        done
        echo ']' ;;
    /nodes/lab-a/qemu/102/config)
        [ "$4 $5" = '--current 1' ] || exit 23
        echo '{"name":"demo-102","serial0":"socket","digest":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}' ;;
    /nodes/lab-a/qemu/*/pending)
        id=$(basename "$(dirname "$3")")
        echo + >> "$dir/events"
        sleep 0.06
        echo - >> "$dir/events"
        case "$id" in
            101) echo '[{"key":"template","value":1}]' ;;
            102) echo '[{"key":"name","value":"demo-102"},{"key":"serial0","value":"socket"},{"key":"digest","value":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}]' ;;
            801) echo 'sensitive fixture text' >&2; exit 8 ;;
            802) echo 'not json' ;;
            803) sleep 30 ;;
            *) echo '[{"key":"memory","value":1024}]' ;;
        esac ;;
    *) exit 22 ;;
esac
'@
    $client=@'
#!/bin/sh
set -eu
dir=$(dirname "$0")
[ -t 0 ] && [ -t 1 ] && [ -t 2 ] || exit 51
[ "$#" = 4 ] && [ "$1" = terminal ] && [ "$2" = 102 ] && [ "$3" = --iface ] && [ "$4" = serial0 ] || exit 52
echo "$*" >> "$dir/open"
echo 'shim terminal output'
stty -echo -icanon
rc=$(cat "$dir/exit")
if [ "$rc" = signal ]; then kill -TERM "$$"; fi
exit "$rc"
'@
    foreach ($entry in @{read=$reader;client=$client}.GetEnumerator()) {
        $path=Join-Path $dir $entry.Key
        [IO.File]::WriteAllText($path,$entry.Value.Replace("`r",'')+"`n")
        [IO.File]::SetUnixFileMode($path,[IO.UnixFileMode]'UserRead,UserWrite,UserExecute')
    }
    $blocker=Get-PmxConsoleBlocker
    if ($blocker) { throw $blocker }
    $PSVersionTable.PSVersion.ToString()
    Set-Content "$dir/count" 3
    pmx console --check 6>$null # Warm both the PowerShell renderer and the fake executable.
    foreach ($size in 9,30) {
        Set-Content "$dir/count" $size
        foreach ($limit in 1,3) {
            [IO.File]::WriteAllText("$dir/events",'')
            [IO.File]::WriteAllText("$dir/args",'')
            $PSDefaultParameterValues['Invoke-PmxConsoleQuery:Limit']=$limit
            $timer=[Diagnostics.Stopwatch]::StartNew()
            $screen=Get-PoolText { pmx console --check }
            $timer.Stop()
            $peak=$live=0
            foreach ($event in Get-Content "$dir/events") {
                if ($event -eq '+') { $live++ } else { $live-- }
                $peak=[Math]::Max($peak,$live)
            }
            $calls=@(Get-Content "$dir/args")
            Assert-PmxTest ($screen -match '1 configured' -and $screen -match '0 unknown' -and $screen -match '101.*template' -and
                $screen.IndexOf('demo-101') -lt $screen.IndexOf('demo-102')) "Incorrect check`n$screen"
            Assert-PmxTest ($calls.Count -eq $size+2 -and !$live -and $peak -eq $limit -and !(Test-Path "$dir/open")) 'Unexpected query or process count'
            Assert-PmxTest (!@($calls | Where-Object { $_ -notmatch '^--noproxy get .+ --output-format json$' }).Count) 'Unexpected arguments'
            "$size guests, $($calls.Count) GETs, peak $peak, $($timer.ElapsedMilliseconds) ms"
        }
    }
    foreach ($code in '0','17','signal') {
        Set-Content "$dir/exit" $code
        $before=& /usr/bin/stty -g
        $text=Get-PoolText { pmx console demo-102 }
        $status=$LASTEXITCODE
        $after=& /usr/bin/stty -g
        $expected=if ($code -eq 'signal') { 143 } else { [int]$code }
        Assert-PmxTest ($before -ceq $after -and $status -eq $expected -and $text.Contains('Back on host') -and
            !$text.Contains('shim terminal output')) "Terminal return $code status $status`n$text"
        "Returned $status, all three streams inherited, terminal modes restored"
    }
    Assert-PmxTest (@(Get-Content "$dir/open").Count -eq 3) 'Unexpected terminal invocation'
    $result=@(Invoke-PmxConsoleQuery Ports -Node lab-a -Vmid 801,802,803,102)
    Assert-PmxEqual @('read failed','invalid response','timeout','') $result.Error 'Failure isolation and timeout'
    Assert-PmxTest $result[-1].Success 'Continue after timeout'
    Write-PmxTestPass 'Native GET failure, malformed response, timeout and recovery'
} finally {
    $PSDefaultParameterValues.Remove('Invoke-PmxConsoleQuery:Limit')
    foreach ($file in $folder.GetFiles()) { $file.Delete() }
    $folder.Delete()
}
