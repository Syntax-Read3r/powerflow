# Shared read-only transport. Resolve tools once per batch. Never accept a native command.
function Invoke-ProxmoxMetricBatch {
    param($Connection,[object[]]$Requests,[Diagnostics.Stopwatch]$Clock)
    $results=@{}
    if (!$Requests.Count -or $Clock.ElapsedMilliseconds -ge 12000) { return $results }
    $resolved=Resolve-PmxManagementAdapterConnection $Connection
    if (!$resolved.Success) { return $results }
    $endpoint=$resolved.Data
    $active=[Collections.Generic.List[object]]::new()
    $next=0
    try {
        while (($next -lt $Requests.Count -or $active.Count) -and $Clock.ElapsedMilliseconds -lt 12000) {
            while ($active.Count -lt 4 -and $next -lt $Requests.Count -and $Clock.ElapsedMilliseconds -lt 12000) {
                $request=$Requests[$next++]
                if ($request.Operation -cnotin 'vm-config','vm-fsinfo','node-zfs','node-status') { continue }
                $query=New-PmxManagementQueryTokens $request.Operation $request.Parameters
                if (!$query.Success -or $query.Tokens[0] -cne 'pvesh' -or $query.Tokens[1] -cne 'get') { continue }
                $info=[Diagnostics.ProcessStartInfo]::new()
                $info.UseShellExecute=$false
                $info.CreateNoWindow=$true
                $info.RedirectStandardInput=$info.RedirectStandardOutput=$info.RedirectStandardError=$true
                if ($endpoint.Transport -eq 'local') {
                    $info.FileName=$endpoint.PveshPath
                    $argv=$query.Tokens[1..($query.Tokens.Count-1)]
                } else {
                    $info.FileName=$endpoint.SshPath
                    $argv=@('-o','BatchMode=yes','-o','ConnectTimeout=3','-p',"$($endpoint.Port)",$endpoint.Target)+$query.Tokens
                }
                foreach ($arg in $argv) { $info.ArgumentList.Add($arg) }
                $job=@{Request=$request;Start=$Clock.ElapsedMilliseconds;Buffer=[byte[]]::new(1MB)}
                $active.Add($job)
                try {
                    $job.Process=[Diagnostics.Process]::Start($info)
                    $job.Process.StandardInput.Close()
                    $job.Output=[IO.MemoryStream]::new($job.Buffer)
                    $job.Read=$job.Process.StandardOutput.BaseStream.CopyToAsync($job.Output)
                    $job.Drain=$job.Process.StandardError.BaseStream.CopyToAsync([IO.Stream]::Null)
                } catch { $job.Failed=$true }
            }
            foreach ($job in $active.ToArray()) {
                $done=!$job.Failed -and $job.Process.HasExited -and $job.Read.IsCompleted -and $job.Drain.IsCompleted
                if (!$done -and !$job.Failed -and !$job.Read.IsFaulted -and ($Clock.ElapsedMilliseconds-$job.Start) -lt 3000) { continue }
                $key=$job.Request.Key
                try {
                    if ($done -and $job.Process.ExitCode -eq 0 -and $job.Read.IsCompletedSuccessfully) {
                        $json=[Text.Encoding]::UTF8.GetString($job.Buffer,0,$job.Output.Position)
                        $results[$key]=ConvertFrom-PmxManagementDocument @{StdOut=@($json);ExitCode=0} -ObjectOnly:($job.Request.Operation -ne 'node-zfs')
                    } else {
                        $results[$key]=@{Success=$false;FailureKind=$(if ($done -or $job.Failed) {'unavailable'} else {'timeout'})}
                    }
                } finally {
                    Close-PmxMetricProcess $job
                    [void]$active.Remove($job)
                }
            }
            if ($active.Count) { Start-Sleep -Milliseconds 12 }
        }
    } finally {
        foreach ($job in $active) { Close-PmxMetricProcess $job }
    }
    return $results
}

function Close-PmxMetricProcess {
    param($Job)
    try { if ($Job.Process -and !$Job.Process.HasExited) { $Job.Process.Kill($true) } }
    catch { }
    finally {
        if ($Job.Process) { $Job.Process.Dispose() }
        if ($Job.Output) { $Job.Output.Dispose() }
    }
}
