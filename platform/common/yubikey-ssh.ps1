# Local OpenSSH only. No calls accept a host, arbitrary options or credential text.
function Get-PFYubiSshTools {
    $tools = Get-PFYubiSshDistribution
    if (!$tools.Success) { return $tools }
    $version = Invoke-PFYubiProcess $tools.Ssh @('-V') -OpenSsh
    if (!$version.Success -or $version.Text -cnotmatch '^OpenSSH(_for_Windows)?_(\d+\.\d+)' -or
        [bool]$Matches[1] -ne $tools.NativeWindows -or [version]$Matches[2] -lt $tools.Minimum) {
        return New-PFYubiResult Version
    }
    $list = Invoke-PFYubiProcess $tools.Ssh @('-Q','key') -OpenSsh
    $supported = @($list.Text -split '\r?\n' | Where-Object {
        $_ -cin 'sk-ssh-ed25519@openssh.com','sk-ecdsa-sha2-nistp256@openssh.com'
    })
    if (!$list.Success -or !$supported.Count) { return New-PFYubiResult Provider }
    $tools | Add-Member -NotePropertyName Types -NotePropertyValue $supported
    return $tools
}

function Test-PFYubiVacant {
    param([string]$Path)
    try { $null = [IO.File]::GetAttributes($Path); return $false }
    catch [IO.FileNotFoundException] { return $true }
    catch [IO.DirectoryNotFoundException] { return $true }
    catch { return $false }
}

function Test-PFYubiPlain {
    param([string]$Path,[switch]$Directory)
    try {
        $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
        if ($item.PSIsContainer -ne [bool]$Directory -or $item.LinkType -or
            ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { return $false }
        if (!$Directory) {
            if ($item.Length -le 0 -or $item.Length -gt 65536 -or !(Test-PFYubiRegularFile $Path)) { return $false }
            $item = $item.Directory
        }
        while ($item) {
            if (!$item.Exists -or $item.Attributes -band [IO.FileAttributes]::ReparsePoint) { return $false }
            $item = $item.Parent
        }
        return $true
    } catch { return $false }
}

function Get-PFYubiSshFolder {
    $base = Get-PFYubiHome
    if (!$base -or !(Test-PFYubiPlain $base -Directory)) { return }
    $folder = Join-Path $base '.ssh'
    if (!(Test-PFYubiVacant $folder) -and !(Test-PFYubiPlain $folder -Directory)) { return }
    return $folder
}

function Format-PFYubiPath {
    param($Path)
    # The account home has already been validated. Keep usernames out of routine output.
    $base = Get-PFYubiHome
    if ($base -and $Path.StartsWith($base + [IO.Path]::DirectorySeparatorChar,[StringComparison]::Ordinal)) {
        return '~' + $Path.Substring($base.Length).Replace('\','/')
    }
    return [IO.Path]::GetFileName($Path)
}

function Get-PFYubiPublicFiles {
    param($Folder)
    if (Test-PFYubiVacant $Folder) { return }
    if (!(Test-PFYubiPlain $Folder -Directory)) { throw 'Unsafe directory' }
    foreach ($file in Get-ChildItem -LiteralPath $Folder -File -Filter '*.pub' -Force -ErrorAction Stop) {
        if ($file.Name -cmatch '\A[\p{L}\p{Nd}._+ @()-]+\.pub\z' -and (Test-PFYubiPlain $file.FullName)) {
            $file.FullName
        }
    }
}

function ConvertFrom-PFYubiPublic {
    param([string]$Text)
    if ($Text.Trim() -cnotmatch '\A(sk-ssh-ed25519@openssh\.com|sk-ecdsa-sha2-nistp256@openssh\.com)[ \t]+([A-Za-z0-9+/]+={0,2})(?:[ \t]+[^\r\n]*)?\z') { return }
    $type = $Matches[1]
    try { $bytes = [Convert]::FromBase64String($Matches[2]) } catch { return }
    if ($bytes.Length -le (4 + $type.Length) -or [Net.IPAddress]::NetworkToHostOrder([BitConverter]::ToInt32($bytes,0)) -ne $type.Length -or
        [Text.Encoding]::ASCII.GetString($bytes,4,$type.Length) -cne $type) { return }
    $fingerprint = [Convert]::ToBase64String([Security.Cryptography.SHA256]::HashData($bytes)).TrimEnd('=')
    [pscustomobject]@{Type=$type; Line="$type $([Convert]::ToBase64String($bytes))"; Fingerprint="SHA256:$fingerprint"}
}

function Get-PFYubiPair {
    param($Tools,$Handle,[switch]$Derive)
    $pub = "$Handle.pub"
    if (!(Test-PFYubiPlain $pub)) { return }
    $key = ConvertFrom-PFYubiPublic ([IO.File]::ReadAllText($pub))
    if (!$key) { return }
    $read = Invoke-PFYubiProcess $Tools.Keygen @('-lf',$pub,'-E','sha256') -OpenSsh
    if (!$read.Success -or $read.Text.Trim() -cnotmatch '^\d+ (SHA256:[\w+/]+) [^\r\n]+$' -or
        $Matches[1] -cne $key.Fingerprint) { return }
    $complete = Test-PFYubiPlain $Handle
    if ($Derive) {
        if (!$complete) { return }
        $derived = Invoke-PFYubiProcess $Tools.Keygen @('-y','-f',$Handle) Derive -OpenSsh
        if (!$derived.Success -or (ConvertFrom-PFYubiPublic $derived.Text).Line -cne $key.Line) { return }
    }
    [pscustomobject]@{Handle=$Handle; Public=$pub; Name=[IO.Path]::GetFileName($pub)
        Key=$key; Complete=$complete}
}

function Get-PFYubiNamedHandle {
    param($Folder,[string]$Name)
    if ($Name -cnotmatch '\A[\p{L}\p{Nd}._+ @()-]+(?:[/\\][\p{L}\p{Nd}._+ @()-]+)*\z' -or
        $Name -match '(^|[/\\])(\.{1,2}|(con|nul|aux|prn|com\d|lpt\d)(\..*)?)([/\\]|$)') { return }
    $stem = $Name -creplace '\.pub$',''
    if (!$stem) { return }
    $path = Join-Path $Folder $stem
    if ((Test-PFYubiPlain $path) -and (Test-PFYubiPlain "$path.pub")) { return $path }
}

function Get-PFYubiHandlePath {
    param($Folder,[string]$Stem)
    if ($Stem -cnotmatch '\A[a-zA-Z0-9][a-zA-Z0-9_-]{0,39}\z' -or
        $Stem -match '^(con|prn|aux|nul|com[0-9]|lpt[0-9])$') { return }
    $path = Join-Path $Folder "$Stem-sk"
    if ((Test-PFYubiVacant $path) -and (Test-PFYubiVacant "$path.pub")) { return $path }
}

function New-PFYubiWorkspace {
    param($Parent)
    if (!(Test-PFYubiPlain $Parent -Directory)) { throw 'Unsafe parent' }
    $work = Join-Path $Parent ('.powerflow-' + [guid]::NewGuid().ToString('N'))
    if (!(Test-PFYubiVacant $work)) { throw 'Workspace collision' }
    New-PFYubiDirectory $work
    if (!(Test-PFYubiPlain $work -Directory)) { throw 'Unsafe workspace' }
    Set-PFYubiPrivate $work -Directory
    return $work
}

function New-PFYubiPair {
    param($Tools,$Folder,$Label,$Handle,[ValidateSet('ed25519-sk','ecdsa-sk')]$Algorithm,[bool]$Resident)
    $published = $false
    $moved = $false
    $work = $null
    try {
        if ((Get-PFYubiSshFolder) -cne $Folder -or (Get-PFYubiHandlePath $Folder $Label) -cne $Handle) { return }
        if (Test-PFYubiVacant $Folder) { New-PFYubiDirectory $Folder }
        $work = New-PFYubiWorkspace $Folder
        $stage = Join-Path $work 'handle'
        $options = @('-t',$Algorithm,'-O','verify-required','-C',$Label,'-f',$stage)
        if ($Resident) {
            $options += @('-O','resident','-O',('application=ssh:powerflow-' + [guid]::NewGuid().ToString('N')))
        }
        if (!(Test-PFYubiVacant $stage) -or !(Test-PFYubiVacant "$stage.pub")) { return }
        $created = Invoke-PFYubiProcess $Tools.Keygen $options Terminal -OpenSsh
        if (!$created.Success -or !(Test-PFYubiPlain $stage)) { return }
        Set-PFYubiPrivate $stage
        $pair = Get-PFYubiPair $Tools $stage -Derive
        $type = if ($Algorithm -eq 'ed25519-sk') { 'sk-ssh-ed25519@openssh.com' } else { 'sk-ecdsa-sha2-nistp256@openssh.com' }
        if (!$pair -or $pair.Key.Type -cne $type -or !(Test-PFYubiPlain $stage) -or !(Test-PFYubiPlain "$stage.pub") -or
            (Get-PFYubiHandlePath $Folder $Label) -cne $Handle) { return }
        # Both moves forbid replacement. A race on the public path leaves the handle intact.
        [IO.File]::Move($stage,$Handle,$false)
        $moved = $true
        [IO.File]::Move("$stage.pub","$Handle.pub",$false)
        $published = $true
        $pair.Handle = $Handle
        $pair.Public = "$Handle.pub"
        $pair.Name = [IO.Path]::GetFileName($pair.Public)
        return $pair
    } catch { return }
    finally {
        if ($work) {
            try { [IO.Directory]::Delete($work,$false) }
            catch { Write-Host "Review protected partial files in $(Format-PFYubiPath $work)" }
        }
        if (!$published) {
            if ($moved) { Write-Host "Private handle saved at $(Format-PFYubiPath $Handle). Review the public file separately." }
            Write-Host 'Creation incomplete. After a touch, a credential may already exist. Review the files and key before trying again.'
        }
    }
}

function Test-PFYubiSignature {
    param($Tools,$Pair)
    $work = $null
    try {
        $current = Get-PFYubiPair $Tools $Pair.Handle
        if (!$current.Complete -or $current.Key.Line -cne $Pair.Key.Line) { return $false }
        $work = New-PFYubiWorkspace ([IO.Path]::GetDirectoryName($Pair.Handle))
        $challenge = Join-Path $work 'challenge'
        $allowed = Join-Path $work 'allowed'
        $bytes = [Security.Cryptography.RandomNumberGenerator]::GetBytes(64)
        [IO.File]::WriteAllBytes($challenge,$bytes)
        $entry = "powerflow-local $($Pair.Key.Line)`n"
        [IO.File]::WriteAllText($allowed,$entry)
        $namespace = 'powerflow-yubi-ssh'
        $sign = Invoke-PFYubiProcess $Tools.Keygen @('-Y','sign','-f',$Pair.Handle,'-n',$namespace,$challenge) Terminal -OpenSsh
        if (!$sign.Success -or !(Test-PFYubiPlain "$challenge.sig") -or !(Test-PFYubiPlain $allowed) -or
            [IO.File]::ReadAllText($allowed) -cne $entry) { return $false }
        $verify = Invoke-PFYubiProcess $Tools.Keygen @('-Y','verify','-f',$allowed,'-I','powerflow-local',
            '-n',$namespace,'-s',"$challenge.sig") Verify -Bytes $bytes -OpenSsh
        return $verify.Success
    } catch { return $false }
    finally {
        if ($work -and (Test-PFYubiPlain $work -Directory)) {
            try {
                foreach ($name in 'challenge.sig','challenge','allowed') { [IO.File]::Delete((Join-Path $work $name)) }
                [IO.Directory]::Delete($work,$false)
            } catch { Write-Host "Check temporary proof files in $(Format-PFYubiPath $work). Cleanup incomplete." }
        }
    }
}
