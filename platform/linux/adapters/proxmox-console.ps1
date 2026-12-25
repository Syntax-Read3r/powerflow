# Domain: Proxmox | File: proxmox-console.ps1
# Purpose: Read local QEMU inventory and hand the existing terminal to qm.
# Functions: Get-PmxConsoleBlocker, Invoke-PmxConsoleQuery, Invoke-PmxConsoleTerminal, Get-PmxConsoleTerminalResult
# Depends: proxmox.ps1, proxmox-management.ps1, common/proxmox-resource-pools.ps1

function Test-PmxConsoleTool {
    param([string]$Path)
    $file=Get-Item -LiteralPath $Path -ErrorAction SilentlyContinue
    return ($file -and $file.UnixStat.ItemType -eq 'File' -and $file.UnixStat.UserId -eq 0 -and
        ($file.UnixFileMode -band [IO.UnixFileMode]::UserExecute) -and
        !($file.UnixFileMode -band ([IO.UnixFileMode]::OtherWrite -bor [IO.UnixFileMode]::GroupWrite)))
}

function Get-PmxConsoleBlocker {
    param([switch]$Check,[switch]$Piped)
    if (!(Test-ProxmoxSupport)) { return 'Sign in as root on the Proxmox node that owns the VM and run pmx console there.' }
    if (!(Test-PmxManagementRoot)) { return 'This requires an existing root session on the owning Proxmox node.' }
    if (!(Test-PmxConsoleTool '/usr/bin/pvesh')) { return 'Cannot verify the local Proxmox pvesh tool. Ask the host administrator to check the installation.' }
    if ($Check) { return }
    if ($Piped -or [Console]::IsInputRedirected -or [Console]::IsOutputRedirected -or [Console]::IsErrorRedirected -or
        [Environment]::GetCommandLineArgs() -match '^-(?:noni|noninteractive)$') {
        return 'Open an interactive terminal on the owning node without pipes or redirection. Use pmx console --check for inventory.'
    }
    if (!(Test-PmxConsoleTool '/usr/sbin/qm') -or !(Test-PmxConsoleTool '/usr/bin/stty')) {
        return 'Cannot verify qm or stty. Ask the host administrator to check the installation or use the private web Console tab.'
    }
}

function Invoke-PmxConsoleQuery {
    param(
        [Parameter(Mandatory)][ValidateSet('Node','Guests','Resources','Ports','Current')][string]$Operation,
        [string]$Node,[string[]]$Vmid,
        [ValidateRange(1,3)][int]$Limit=3
    )
    # No management session, remote target, user-provided path or command. Only local GETs.
    if ($Operation -notin 'Node','Resources' -and
        ($Node -match '\p{C}' -or !(Get-PmxManagementNode @{Node=$Node}).Success)) { throw 'Invalid local node' }
    if ($Operation -in 'Ports','Current') {
        if (!$Vmid.Count) { throw 'Missing VMID' }
        foreach ($id in $Vmid) { if (!(ConvertTo-PmxManagementVmid $id)) { throw 'Invalid VMID' } }
    } else { $Vmid=@('') }

    # Drain both streams while the processes run. Keep at most three children alive,
    # consume in VMID order and bound each wait from launch, including a stalled peer.
    $jobs=[Collections.Generic.Queue[object]]::new()
    $index=0
    try {
        while ($index -lt $Vmid.Count -or $jobs.Count) {
            while ($index -lt $Vmid.Count -and $jobs.Count -lt $Limit) {
                $id=$Vmid[$index++]
                $tokens=switch ($Operation) {
                    Node      { (New-PmxManagementQueryTokens 'cluster-status' @{}).Tokens }
                    Resources { (New-PmxManagementQueryTokens 'vm-list' @{}).Tokens }
                    Guests    { 'pvesh','get',"/nodes/$Node/qemu",'--full','1','--output-format','json' }
                    Ports     { 'pvesh','get',"/nodes/$Node/qemu/$id/pending",'--output-format','json' }
                    Current   { (New-PmxManagementQueryTokens 'vm-config' @{Node=$Node;Vmid=$id;Current=$true}).Tokens }
                }
                if ($tokens[0] -cne 'pvesh' -or $tokens[1] -cne 'get') { throw 'Invalid console read' }
                $info=[Diagnostics.ProcessStartInfo]::new('/usr/bin/pvesh')
                $info.UseShellExecute=$false
                $info.Environment['PATH']='/usr/sbin:/usr/bin:/sbin:/bin'
                $info.RedirectStandardOutput=$info.RedirectStandardError=$true
                $info.ArgumentList.Add('--noproxy')
                foreach ($token in $tokens[1..($tokens.Count-1)]) { $info.ArgumentList.Add($token) }
                $job=@{Id=$id;Process=$null;Timer=[Diagnostics.Stopwatch]::StartNew()}
                $jobs.Enqueue($job)
                try {
                    $job.Process=[Diagnostics.Process]::Start($info)
                    $job.Out=$job.Process.StandardOutput.ReadToEndAsync()
                    $job.Err=$job.Process.StandardError.ReadToEndAsync()
                } catch { $job.Failed=$true }
            }

            $job=$jobs.Peek()
            $failure='read failed'
            $result=$null
            try {
                $remaining=[Math]::Max(0,10000-[int]$job.Timer.ElapsedMilliseconds)
                if ($job.Failed) { $failure='launch failed' }
                elseif (!$job.Process.WaitForExit($remaining) -or !$job.Out.Wait(500) -or !$job.Err.Wait(500)) { $failure='timeout' }
                elseif ($job.Process.ExitCode -eq 0) {
                    $run=@{StdOut=$job.Out.Result;ExitCode=0;NativeCommand='pvesh'}
                    $result=ConvertFrom-PmxManagementDocument $run -ObjectOnly:($Operation -eq 'Current')
                    $failure='invalid response'
                }
            } catch { $failure='read failed' }
            finally {
                Close-PmxConsoleProcess $job.Process
                [void]$jobs.Dequeue()
            }
            if (!$result.Success) { $result=New-PmxManagementResult $false $null $failure $null 'pvesh' }
            Write-Verbose "Console $Operation $($job.Id)  $($job.Timer.ElapsedMilliseconds) ms  $($result.Error)"
            $result | Add-Member -NotePropertyName VmId -NotePropertyValue $job.Id -PassThru
        }
    } finally {
        foreach ($job in $jobs) { Close-PmxConsoleProcess $job.Process }
    }
}

function Close-PmxConsoleProcess {
    param($Process)
    if (!$Process) { return }
    try {
        if (!$Process.HasExited) { $Process.Kill($true); [void]$Process.WaitForExit(1000) }
    } catch { } finally { $Process.Dispose() }
}

function Invoke-PmxConsoleTerminal {
    param([string]$Vmid,[string]$Port)
    $script:PmxConsoleResult=@{Kind='Unavailable';ExitCode=$null}
    if (!(ConvertTo-PmxManagementVmid $Vmid) -or $Port -cnotmatch '\Aserial[0-3]\z' -or (Get-PmxConsoleBlocker)) { return }
    $client=$null
    $modes=$null
    try {
        $modes=& /usr/bin/stty -g 2>$null
        if ($LASTEXITCODE -ne 0 -or $modes -isnot [string] -or $modes -cnotmatch '\A[0-9a-f:]+\z') { $modes=$null; return }
        # Never put the guest stream in a PowerShell pipeline or a management result.
        $info=[Diagnostics.ProcessStartInfo]::new('/usr/sbin/qm')
        $info.UseShellExecute=$false
        $info.Environment['PATH']='/usr/sbin:/usr/bin:/sbin:/bin'
        foreach ($arg in 'terminal',$Vmid,'--iface',$Port) { $info.ArgumentList.Add($arg) }
        $client=[Diagnostics.Process]::Start($info)
        while (!$client.WaitForExit(200)) { }
        $script:PmxConsoleResult=@{Kind='Returned';ExitCode=$client.ExitCode}
    } catch { $script:PmxConsoleResult.Kind='Interrupted' }
    finally {
        Close-PmxConsoleProcess $client
        if ($modes) {
            try {
                & /usr/bin/stty $modes 2>$null
                if ($LASTEXITCODE) { $script:PmxConsoleResult.Kind='RestoreFailed' }
            } catch { $script:PmxConsoleResult.Kind='RestoreFailed' }
        }
        if ($null -ne $script:PmxConsoleResult.ExitCode) { $global:LASTEXITCODE=$script:PmxConsoleResult.ExitCode }
    }
}

function Get-PmxConsoleTerminalResult { $script:PmxConsoleResult }
