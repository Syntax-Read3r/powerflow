# A TCP connection says only that a port answered. Never authenticate here.
function Invoke-PFReachabilityProbe {
    param(
        [Parameter(Mandatory)][string]$TargetHost,
        [int]$Port=22,
        [ValidateRange(1,60000)][int]$TimeoutMs=1200,
        [ValidateRange(1,60000)][int]$PingTimeoutMs=800
    )
    $client=$ping=$null
    try {
        $client=[Net.Sockets.TcpClient]::new()
        $task=$client.ConnectAsync($TargetHost,$Port)
        if ($task.Wait($TimeoutMs) -and $client.Connected) { return 'online' }
    } catch {} finally { if ($client) { $client.Dispose() } }
    try {
        $ping=[Net.NetworkInformation.Ping]::new()
        $task=$ping.SendPingAsync($TargetHost,$PingTimeoutMs)
        if ($task.Wait($PingTimeoutMs) -and $task.Result.Status -eq 'Success') { return 'no-ssh' }
    } catch {} finally { if ($ping) { $ping.Dispose() } }
    return 'offline'
}

function Get-PFReachabilityMap {
    param(
        [object[]]$Targets=@(),
        [ValidateRange(1,60000)][int]$TimeoutMs=1200,
        [ValidateRange(1,60000)][int]$PingTimeoutMs=800,
        [ValidateRange(1,64)][int]$ThrottleLimit=8
    )
    $map=@{}
    if (!$Targets.Count) { return $map }

    # Parallel workers have their own function table. Import this installed file,
    # never a script or path supplied by an inventory record.
    $worker=$PSCommandPath
    $results=$Targets | ForEach-Object -ThrottleLimit $ThrottleLimit -Parallel {
        $target=$_
        $path=$using:worker
        . $path
        $state=try {
            Invoke-PFReachabilityProbe -TargetHost $target.TargetHost -Port $target.Port `
                -TimeoutMs $using:TimeoutMs -PingTimeoutMs $using:PingTimeoutMs
        } catch { 'offline' }
        [pscustomobject]@{Key=$target.Key;State=$state}
    }
    foreach ($result in $results) { $map[$result.Key]=$result.State }
    return $map
}
