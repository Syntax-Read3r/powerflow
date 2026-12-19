# Shared implementation of the Windows and Linux guest transport adapters.
# Only the platform wrappers expose these operations to components.
function Invoke-PmxGuestProcess {
    param([string]$Executable, [string[]]$Arguments, [int]$TimeoutSeconds = 20, [switch]$Interactive, [hashtable]$Environment = @{})
    $failure = [pscustomobject]@{ Success = $false; Output = ''; Kind = 'transport-failed'; ExitCode = $null }
    if ($PSVersionTable.PSVersion.Major -lt 7) { $failure.Kind = 'requires-powershell-7'; return $failure }
    $process = [Diagnostics.Process]::new()
    $outputs = @()
    try {
        $startInfo = [Diagnostics.ProcessStartInfo]::new()
        $startInfo.FileName = $Executable
        $startInfo.UseShellExecute = $false
        foreach ($argument in $Arguments) { $startInfo.ArgumentList.Add($argument) }
        foreach ($key in $Environment.Keys) { $startInfo.Environment[$key] = $Environment[$key] }
        $startInfo.RedirectStandardOutput = -not $Interactive
        $startInfo.RedirectStandardError = -not $Interactive
        $startInfo.RedirectStandardInput = -not $Interactive
        $process.StartInfo = $startInfo
        if (-not $process.Start()) { return $failure }
        if ($Interactive) {
            if (-not $process.WaitForExit($TimeoutSeconds * 1000)) { $failure.Kind = 'timeout'; return $failure }
            return [pscustomobject]@{ Success = $process.ExitCode -eq 0; Output = ''; Kind = $(if ($process.ExitCode -eq 0) { '' } else { 'native-failed' }); ExitCode = $process.ExitCode }
        }
        $process.StandardInput.Close()
        $streams = @($process.StandardOutput.BaseStream, $process.StandardError.BaseStream)
        $buffers = @([byte[]]::new(8192), [byte[]]::new(8192))
        $outputs = @([IO.MemoryStream]::new(), [IO.MemoryStream]::new())
        $reads = @($streams[0].ReadAsync($buffers[0], 0, 8192), $streams[1].ReadAsync($buffers[1], 0, 8192))
        $deadline = [Diagnostics.Stopwatch]::StartNew()
        while ($null -ne $reads[0] -or $null -ne $reads[1]) {
            if ($deadline.Elapsed.TotalSeconds -ge $TimeoutSeconds) { $failure.Kind = 'timeout'; return $failure }
            for ($index = 0; $index -lt 2; $index++) {
                if ($null -eq $reads[$index] -or -not $reads[$index].IsCompleted) { continue }
                $count = $reads[$index].GetAwaiter().GetResult()
                if (-not $count) { $reads[$index] = $null; continue }
                if ($outputs[$index].Length + $count -gt 262144) { $failure.Kind = 'output-limit'; return $failure }
                $outputs[$index].Write($buffers[$index], 0, $count)
                $reads[$index] = $streams[$index].ReadAsync($buffers[$index], 0, 8192)
            }
            Start-Sleep -Milliseconds 10
        }
        $remaining = [Math]::Max(0, [int](($TimeoutSeconds - $deadline.Elapsed.TotalSeconds) * 1000))
        if (-not $process.WaitForExit($remaining)) { $failure.Kind = 'timeout'; return $failure }
        $stdout = [Text.Encoding]::UTF8.GetString($outputs[0].ToArray())
        $stderr = [Text.Encoding]::UTF8.GetString($outputs[1].ToArray())
        $kind = if ($process.ExitCode -eq 0) { '' } elseif ($stderr -match 'Host key verification failed|REMOTE HOST IDENTIFICATION HAS CHANGED') { 'host-key-failed' } elseif ($stderr -match 'QEMU guest agent is not running|guest agent is not running') { 'agent-unavailable' } elseif ($stderr -match 'Permission denied|Authentication failed') { 'authentication-denied' } elseif ($process.ExitCode -eq 255) { 'connection-failed' } else { 'native-failed' }
        return [pscustomobject]@{ Success = $process.ExitCode -eq 0; Output = $stdout; Kind = $kind; ExitCode = $process.ExitCode }
    }
    catch { return $failure }
    finally {
        try { if (-not $process.HasExited) { $process.Kill($true) } } catch { }
        $process.Dispose()
        if ($outputs) { foreach ($outputBuffer in $outputs) { $outputBuffer.Dispose() } }
    }
}

function Get-PmxGuestSshTrustCore {
    param([string]$Alias)
    if ($Alias -cnotmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$') { return $null }
    $keygen = Get-Command ssh-keygen -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    $path = Join-Path (Get-HomePath) '.ssh/known_hosts'
    if (-not $keygen -or -not (Test-Path -LiteralPath $path -PathType Leaf)) { return $null }
    $query = Invoke-PmxGuestProcess -Executable $keygen.Source -Arguments @('-F', $Alias, '-f', $path)
    if (-not $query.Success) { return $null }
    $keys = @()
    foreach ($line in ($query.Output -split '\r?\n')) {
        if (-not $line -or $line.StartsWith('#')) { continue }
        # Reject revoked/cert-authority markers and unknown key forms. Pin only actual host keys.
        if ($line -cnotmatch '^\S+\s+(ssh-ed25519|ecdsa-sha2-nistp(?:256|384|521)|ssh-rsa)\s+([A-Za-z0-9+/]+={0,2})(?:\s.*)?$' -or $line.StartsWith('@')) { return $null }
        $keys += "$Alias $($matches[1]) $($matches[2])"
    }
    if (-not $keys.Count) { return $null }
    return (@($keys | Sort-Object -Unique) -join "`n")
}

function Invoke-PmxGuestSshCore {
    param([string]$Alias, $Server, [string]$Trust, [string]$Operation, [string]$Operand, [int]$Lines = 50, [string]$Uuid, $Plan, [switch]$Apply, [switch]$AllowPrompt)
    $invalid = [pscustomobject]@{ Success = $false; Output = ''; Kind = 'invalid-connection'; ExitCode = $null }
    $port = 0
    if ($Alias -cnotmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$' -or "$($Server.user)" -cnotmatch '^[A-Za-z_][A-Za-z0-9._-]{0,63}$' -or
        "$($Server.host)" -cnotmatch '^[A-Za-z0-9][A-Za-z0-9.-]{0,252}$' -or -not [int]::TryParse("$($Server.port)", [ref]$port) -or $port -lt 1 -or $port -gt 65535) { return $invalid }
    if (-not $Trust -or (Get-PmxGuestSshTrustCore -Alias $Alias) -cne $Trust) { $invalid.Kind = 'host-key-unverified'; return $invalid }
    $ssh = Get-Command ssh -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $ssh) { $invalid.Kind = 'client-missing'; return $invalid }
    $remote = New-PmxGuestRemoteScript -Operation $Operation -Operand $Operand -Lines $Lines -Uuid $Uuid -Plan $Plan -Apply:$Apply
    if (-not $remote.Success) { $invalid.Kind = 'unsupported-operation'; return $invalid }
    $terminal = -not [Console]::IsInputRedirected -and -not [Console]::IsOutputRedirected
    if ($remote.Interactive -and (-not $terminal -or -not $AllowPrompt)) { $invalid.Kind = 'terminal-required'; return $invalid }
    $pinFile = [IO.Path]::GetTempFileName()
    try {
        [IO.File]::WriteAllText($pinFile, $Trust + "`n", [Text.UTF8Encoding]::new($false))
        if (-not $IsWindows) { & chmod 600 -- $pinFile; if ($LASTEXITCODE -ne 0) { return $invalid } }
        $environment = @{}
        $batch = 'yes'
        if ($AllowPrompt -and $terminal) {
            $helper = Get-PFPrivateSshAskPassPath
            if ($helper) {
                $batch = 'no'
                $environment = @{ SSH_ASKPASS = $helper; SSH_ASKPASS_REQUIRE = 'force'; DISPLAY = 'powerflow'; POWERFLOW_SRV_ALIAS = $Alias }
            }
        }
        $encoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($remote.Script))
        if (-not $remote.Interactive) {
            $framedScript = ('printf ''__PF_GUEST_BEGIN__\n''; /bin/sh -c "$(printf %s {0} | base64 -d)"; result=$?; printf ''\n__PF_GUEST_END__\n''; exit "$result"' -f $encoded)
            $encoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($framedScript))
        }
        # A single quoted POSIX command works from both ash/bash and PowerShell login
        # shells. The script is fixed by the typed operation builder; no raw user shell.
        $remoteCommand = '/bin/sh -c ''exec /bin/sh -c "$(printf %s ' + $encoded + ' | base64 -d)"'''
        $arguments = @('-F', 'none', '-q', '-p', "$port", '-o', "BatchMode=$batch", '-o', 'StrictHostKeyChecking=yes', '-o', 'UpdateHostKeys=no',
            '-o', 'GlobalKnownHostsFile=none', '-o', "UserKnownHostsFile=`"$pinFile`"", '-o', "HostKeyAlias=$Alias", '-o', 'ConnectTimeout=10', '-o', 'ServerAliveInterval=5', '-o', 'ServerAliveCountMax=2',
            $(if ($remote.Interactive) { '-tt' } else { '-T' }), '--', "$($Server.user)@$($Server.host)", $remoteCommand)
        $result = Invoke-PmxGuestProcess -Executable $ssh.Source -Arguments $arguments -TimeoutSeconds $(if ($remote.Interactive) { 900 } elseif ($Apply) { 90 } else { 25 }) -Interactive:$remote.Interactive -Environment $environment
        if (-not $remote.Interactive) {
            $frame = [regex]::Match($result.Output, '(?ms)^__PF_GUEST_BEGIN__\r?\n(.*?)\r?\n__PF_GUEST_END__\r?$')
            if ($result.Success -and (-not $frame.Success -or @([regex]::Matches($result.Output, '(?m)^__PF_GUEST_(?:BEGIN|END)__\r?$')).Count -ne 2)) { $result.Success = $false; $result.Kind = 'invalid-output' }
            $result.Output = if ($result.Success) { $frame.Groups[1].Value } else { '' }
        }
        return $result
    } catch { return $invalid }
    finally { [IO.File]::Delete($pinFile) }
}

function Save-PmxGuestLinksAtomicCore {
    param([string]$Expected, [string]$Content)
    $parent = Get-PowerFlowConfigPath
    $path = Join-Path $parent 'pmx-guest-links.json'
    $lock = $null
    $temporary = $null
    try {
        [IO.Directory]::CreateDirectory($parent) | Out-Null
        $lock = [IO.File]::Open("$path.lock", 'OpenOrCreate', 'ReadWrite', 'None')
        $current = if ([IO.File]::Exists($path)) { [IO.File]::ReadAllText($path) } else { '' }
        if ($current -cne $Expected) { return $false }
        $temporary = "$path.$([guid]::NewGuid().ToString('N')).tmp"
        [IO.File]::WriteAllText($temporary, '', [Text.UTF8Encoding]::new($false))
        if (-not $IsWindows) { & chmod 600 -- $temporary; if ($LASTEXITCODE -ne 0) { return $false } }
        [IO.File]::WriteAllText($temporary, $Content, [Text.UTF8Encoding]::new($false))
        [IO.File]::Move($temporary, $path, $true)
        return $true
    } catch { return $false }
    finally {
        if ($lock) { $lock.Dispose() }
        if ($temporary -and [IO.File]::Exists($temporary)) { [IO.File]::Delete($temporary) }
    }
}
