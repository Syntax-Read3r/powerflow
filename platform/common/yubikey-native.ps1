# Shared process boundary. Only the native program reads a PIN or passphrase.
function Test-PFYubiTerminal {
    if ($Host.Name -ne 'ConsoleHost' -or [Console]::IsInputRedirected -or
        [Console]::IsOutputRedirected -or [Console]::IsErrorRedirected -or
        [Environment]::GetCommandLineArgs() -match '^[-/]noni' -or
        $env:CI -in 'true','1' -or $env:SSH_CONNECTION) { return $false }
    return [Environment]::UserInteractive
}

function New-PFYubiResult {
    param([string]$Kind, [string]$Text = '', [string]$Path = '')
    [pscustomobject]@{ Kind = $Kind; Success = $Kind -eq 'Ok'; Text = $Text; Path = $Path }
}

function Get-PFYubiFailure {
    param([string]$Message)
    switch -Regex ($Message) {
        'denied|permission|administrator|privileges|not permitted' { return 'Denied' }
        'cancel|abort|interrupt' { return 'Cancelled' }
        'time[ -]?out|timed out' { return 'Timeout' }
        'disabled' { return 'Disabled' }
        'does not support|not supported|unsupported' { return 'Unsupported' }
        'blocked' { return 'Blocked' }
        'no (matching )?(device|YubiKey)|disconnected' { return 'MissingKey' }
        'network|offline|resolve host|connection failed' { return 'Offline' }
        default { return 'Failed' }
    }
}

function New-PFYubiProcessInfo {
    param($File, [string[]]$Arguments, $Mode, [switch]$OpenSsh)
    $psi = [Diagnostics.ProcessStartInfo]::new()
    $psi.FileName = $File
    $psi.UseShellExecute = $false
    $psi.WorkingDirectory = [IO.Path]::GetDirectoryName($File)
    foreach ($arg in $Arguments) { $psi.ArgumentList.Add($arg) }
    $psi.RedirectStandardOutput = $Mode -ne 'Terminal'
    $psi.RedirectStandardError = $Mode -notin 'Terminal','Derive'
    $psi.RedirectStandardInput = $Mode -in 'Read','Verify'
    foreach ($name in 'PYTHONPATH','PYTHONHOME','PYTHONSTARTUP','LD_PRELOAD','LD_LIBRARY_PATH') {
        $null = $psi.Environment.Remove($name)
    }
    $psi.Environment['PYTHONNOUSERSITE'] = '1'
    if ($Mode -eq 'Read') { $psi.Environment['LC_ALL'] = 'C' }
    if ($OpenSsh) {
        foreach ($name in 'SSH_AGENT_PID','SSH_SK_PROVIDER','SSH_ASKPASS','SSH_SK_HELPER') {
            $null = $psi.Environment.Remove($name)
        }
        # An unset socket can select the default Windows agent. Use a nonexistent one.
        $psi.Environment['SSH_AUTH_SOCK'] = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N'))
        $psi.Environment['SSH_ASKPASS_REQUIRE'] = 'never'
    }
    return $psi
}

function Invoke-PFYubiProcess {
    param([string]$File, [string[]]$Arguments,
        [ValidateSet('Read','Terminal','Derive','Verify')]$Mode = 'Read',
        [byte[]]$Bytes, [switch]$OpenSsh)
    if ($Mode -in 'Terminal','Derive' -and !(Test-PFYubiTerminal)) { return New-PFYubiResult 'Redirected' }
    $proc = [Diagnostics.Process]::new()
    try {
        $psi = New-PFYubiProcessInfo $File $Arguments $Mode -OpenSsh:$OpenSsh
        $proc.StartInfo = $psi
        if (!$proc.Start()) { return New-PFYubiResult 'Failed' }
        if ($psi.RedirectStandardOutput) { $stdout = $proc.StandardOutput.ReadToEndAsync() }
        if ($psi.RedirectStandardError) { $stderr = $proc.StandardError.ReadToEndAsync() }
        if ($psi.RedirectStandardInput) {
            if ($Mode -eq 'Verify') { $proc.StandardInput.BaseStream.Write($Bytes, 0, $Bytes.Length) }
            $proc.StandardInput.Close()
        }
        if ($Mode -in 'Terminal','Derive') { $proc.WaitForExit() }
        elseif (!$proc.WaitForExit(30000)) {
            $proc.Kill($true)
            return New-PFYubiResult 'Timeout'
        }
        $output = if ($psi.RedirectStandardOutput) { $stdout.GetAwaiter().GetResult() }
        $diagnostic = if ($psi.RedirectStandardError) { $stderr.GetAwaiter().GetResult() }
        if ($proc.ExitCode -ne 0) {
            if ($proc.ExitCode -in 130,-1073741510) { return New-PFYubiResult 'Cancelled' }
            return New-PFYubiResult (Get-PFYubiFailure "$diagnostic $output")
        }
        # ssh -V writes its version on stderr. Never merge incidental warnings into device data.
        if ($OpenSsh -and $Arguments[0] -eq '-V') { $output = "$output $diagnostic".Trim() }
        if ($Arguments[0] -eq 'list' -and $diagnostic -match 'access denied|permission denied') {
            return New-PFYubiResult 'Denied'
        }
        New-PFYubiResult 'Ok' $output
    } catch { New-PFYubiResult 'Failed' }
    finally { $proc.Dispose() }
}

function Invoke-PFYubiDevice {
    param($Tool,[ValidateSet('List','Info','Fido','Pin','Reset')]$Operation,[string]$Serial)
    if ($Operation -eq 'List') { return Invoke-PFYubiProcess $Tool.Path @('list') }
    if ($Serial -cnotmatch '\A[1-9][0-9]{0,9}\z') { return New-PFYubiResult 'Identity' }
    $selector = @('--device',$Serial)
    switch ($Operation) {
        'Info'  { Invoke-PFYubiProcess $Tool.Path ($selector + 'info') }
        'Fido'  { Invoke-PFYubiProcess $Tool.Path ($selector + 'fido','info') }
        'Pin'   { Invoke-PFYubiProcess $Tool.Path ($selector + 'fido','access','change-pin') Terminal }
        'Reset' {
            if ($Tool.Version -ne '5.9.2') { return New-PFYubiResult 'Unsupported' }
            Invoke-PFYubiProcess $Tool.Path ($selector + 'fido','reset') Terminal
        }
    }
}

function Save-PFYubiOwnership {
    param($Plan)
    try {
        $manifest = Join-Path $PowerFlowRoot '.powerflow-manifest.json'
        if (!(Test-Path -LiteralPath $manifest -PathType Leaf) -or (Get-Item -LiteralPath $manifest -Force).LinkType) {
            throw 'Missing manifest'
        }
        $data = Get-Content -LiteralPath $manifest -Raw -ErrorAction Stop | ConvertFrom-Json -AsHashtable
        $cli = Get-OptionalTools | Where-Object Feature -eq 'YubiKey'
        $keep = @($data.optionalDependencies | Where-Object { $_ -and $_.name -ne $cli.Name })
        $data.optionalDependencies = $keep + @{
            name = $cli.Name; package = $Plan.Package; source = $Plan.Manager; installedByPowerFlow = $true
        }
        $tmp = "$manifest.$([guid]::NewGuid()).tmp"
        [IO.File]::WriteAllText($tmp, ($data | ConvertTo-Json -Depth 20))
        [IO.File]::Move($tmp, $manifest, $true)
    } catch { Write-Host 'Could not record optional package ownership. Keep this installation during removal.' }
}
