$ErrorActionPreference='Stop'
. "$PSScriptRoot/test-helpers.ps1"
$repo=(Resolve-Path "$PSScriptRoot/../..").Path
foreach ($os in 'windows','linux') {
    . "$repo/platform/$os/adapters/reachability.ps1"
    Assert-True ((Get-PFReachabilityMap).Count -eq 0) "$os empty inventory"
}
# Replace only constructors in a disposable copy, so the identical worker is
# imported inside real parallel runspaces. No address leaves the process.
$lab=[IO.Directory]::CreateTempSubdirectory('pf-probe-').FullName
try {
    $source=[IO.File]::ReadAllText("$repo/platform/common/reachability.ps1")
    $fake=@'
function New-TestTransport {
    param($Kind)
    $t=[pscustomobject]@{Kind=$Kind}
    $t | Add-Member ScriptMethod ConnectAsync {
        param($Name,$Port)
        if ($Name -eq 'throw') { throw 'private failure' }
        $this | Add-Member NoteProperty Connected ($Name -eq 'open' -and $Port -eq 22)
        $task=[pscustomobject]@{}
        $task | Add-Member ScriptMethod Wait { param($Ms) $Ms -eq 1200 }
        return $task
    }
    $t | Add-Member ScriptMethod SendPingAsync {
        param($Name,$Ms)
        $task=[pscustomobject]@{Result=@{Status=if ($Name -eq 'ping' -and $Ms -eq 800) { 'Success' } else { 'TimedOut' }}}
        $task | Add-Member ScriptMethod Wait { param($Ms) $Ms -eq 800 }
        return $task
    }
    $t | Add-Member ScriptMethod Dispose { [IO.File]::WriteAllText("$PSScriptRoot/$($this.Kind)-$([guid]::NewGuid())",'disposed') }
    $t
}
'@
    if (!$source.Contains('[Net.Sockets.TcpClient]::new()') -or !$source.Contains('[Net.NetworkInformation.Ping]::new()')) { throw 'Update probe fakes before running' }
    $source=$source.Replace('[Net.Sockets.TcpClient]::new()', 'New-TestTransport tcp').Replace('[Net.NetworkInformation.Ping]::new()', 'New-TestTransport ping')
    [IO.File]::WriteAllText("$lab/worker.ps1",$fake+"`n"+$source)
    . "$lab/worker.ps1"
    function Get-HomePath { $lab }
    function Register-PFCommand {}
    . "$repo/components/network/servers.ps1"
    $targets=@(
        @{Key='B';TargetHost='ping';Port=22}
        @{Key='A';TargetHost='open';Port=22}
        @{Key='C';TargetHost='throw';Port=22}
        @{Key='D';TargetHost='$(throw "private")';Port=22}
    )
    $map=Get-PFHostReachability -Targets $targets -ThrottleLimit 2
    Assert-True ($map.Count -eq 4 -and $map.A -eq 'online' -and $map.B -eq 'no-ssh' -and $map.C -eq 'offline' -and $map.D -eq 'offline') 'parallel results and keys'
    foreach ($item in $targets) {
        $result=Test-ServerOnline $item.TargetHost $item.Port
        Assert-True ($map[$item.Key] -ceq $result) 'same bounded worker and no private diagnostics'
    }
    Assert-True (@(Get-ChildItem "$lab/tcp-*").Count -eq 8 -and @(Get-ChildItem "$lab/ping-*").Count -eq 6) 'both transports disposed'
    Assert-True ((Test-ServerOnline open -TimeoutMs 1) -eq 'offline') 'small timeout passed through'
} finally {
    if ((Split-Path $lab -Parent) -eq [IO.Path]::GetTempPath().TrimEnd('\','/') -and (Split-Path $lab -Leaf) -like 'pf-probe-*') {
        Remove-Item -LiteralPath $lab -Force -Recurse
    }
}
