# Domain: Proxmox | File: proxmox-register.ps1
# Purpose: Literal, private local files for the per-user VMID register.
# Functions: Test-PmxRegisterTerminal, Get-PmxRegisterRoot, Resolve-PmxBackupPath, Write-PmxPrivateFile
# Depends: locations.ps1

function Test-PmxRegisterTerminal {
    try {
        return (!$([Console]::IsInputRedirected) -and ![Console]::IsOutputRedirected -and
            !([Environment]::GetCommandLineArgs() -match '^-(?:noni|noninteractive)$'))
    } catch { return $false }
}

function Assert-PmxLiteralPath {
    param([string]$Path)
    $cursor=$Path
    while ($cursor) {
        $item=[IO.FileInfo]::new($cursor)
        if ($item.LinkTarget -or ($item.Attributes -ne -1 -and ($item.Attributes -band [IO.FileAttributes]::ReparsePoint))) {
            throw 'Register: Use a local path without symbolic links.'
        }
        $cursor=[IO.Path]::GetDirectoryName($cursor)
    }
}

function Get-PmxPrivateAcl {
    param([switch]$Directory)
    $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User
    if ($Directory) {
        $acl=[Security.AccessControl.DirectorySecurity]::new()
        $rule=[Security.AccessControl.FileSystemAccessRule]::new($sid,'FullControl','ContainerInherit, ObjectInherit','None','Allow')
    } else {
        $acl=[Security.AccessControl.FileSecurity]::new()
        $rule=[Security.AccessControl.FileSystemAccessRule]::new($sid,'FullControl','Allow')
    }
    $acl.SetOwner($sid)
    $acl.SetAccessRuleProtection($true,$false)
    $acl.AddAccessRule($rule)
    $acl
}

function Get-PmxRegisterRoot {
    param([switch]$Create)
    $path=[IO.Path]::GetFullPath((Join-Path (Get-PowerFlowDataPath) 'pmx/id-registers'))
    if ($path -match '^[/\\]{2}' -or ($script:PowerFlowRoot -and
        $path.StartsWith(([IO.Path]::GetFullPath($script:PowerFlowRoot)+[IO.Path]::DirectorySeparatorChar),[StringComparison]::OrdinalIgnoreCase))) {
        throw 'Register: Choose a private local data directory outside the PowerFlow profile.'
    }
    Assert-PmxLiteralPath $path
    if ($Create) {
        if ($IsWindows) {
            $item=[IO.DirectoryInfo]::new($path)
            $acl=Get-PmxPrivateAcl -Directory
            [IO.FileSystemAclExtensions]::Create($item,$acl)
            [IO.FileSystemAclExtensions]::SetAccessControl($item,$acl)
        } elseif ([Environment]::Version.Major -ge 7) {
            [void][IO.Directory]::CreateDirectory($path,[IO.UnixFileMode]448)
            [IO.File]::SetUnixFileMode($path,[IO.UnixFileMode]448)
        } else {
            # PowerShell 7.0–7.2 predate UnixFileMode.
            & /usr/bin/mkdir -p -m 700 -- $path 2>$null
            if ($LASTEXITCODE) { throw 'Register: Cannot create a private data directory.' }
            & /usr/bin/chmod 700 -- $path 2>$null
            if ($LASTEXITCODE) { throw 'Register: Cannot protect the private data directory.' }
        }
    }
    $path
}

function Resolve-PmxBackupPath {
    param([string]$Path)
    if ($Path -match '[\p{C}*?]|(?:^|[/\\])\.\.(?:[/\\]|$)|^[/\\]{2}|(?<!^[A-Za-z]):' -or
        $Path -notmatch '\.json$') { throw 'Register: Choose a literal local .json path without traversal.' }
    $provider=$drive=$null
    $full=$ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path,[ref]$provider,[ref]$drive)
    if ($provider.Name -ne 'FileSystem' -or $full -match '^[/\\]{2}' -or
        ![IO.Directory]::Exists([IO.Path]::GetDirectoryName($full))) { throw 'Register: Choose an existing local folder.' }
    Assert-PmxLiteralPath $full
    foreach ($root in @((Get-PmxRegisterRoot), (Join-Path $PSScriptRoot '../..'),$script:PowerFlowRoot)) {
        if ($root -and $full.StartsWith(([IO.Path]::GetFullPath($root)+[IO.Path]::DirectorySeparatorChar),[StringComparison]::OrdinalIgnoreCase)) {
            throw 'Register: Keep private backups outside PowerFlow and the register folder.'
        }
    }
    $dir=[IO.DirectoryInfo]::new([IO.Path]::GetDirectoryName($full))
    while ($dir) {
        if (Test-Path -LiteralPath (Join-Path $dir.FullName '.git')) { throw 'Register: Choose a private folder outside version control.' }
        $dir=$dir.Parent
    }
    $full
}

function Read-PmxPrivateFile {
    param([string]$Path)
    Assert-PmxLiteralPath $Path
    if ([IO.FileInfo]::new($Path).Length -gt 16MB) { throw 'Register: File exceeds 16 MiB.' }
    [IO.File]::ReadAllText($Path,[Text.UTF8Encoding]::new($false,$true))
}

function Write-PmxPrivateFile {
    param([string]$Path,[string]$Text,[switch]$Replace)
    Assert-PmxLiteralPath $Path
    $bytes=[Text.Encoding]::UTF8.GetBytes($Text)
    if ($bytes.Length -gt 16MB) { throw 'Register: File exceeds 16 MiB.' }
    $temp=Join-Path ([IO.Path]::GetDirectoryName($Path)) ([guid]::NewGuid().ToString('N')+'.tmp')
    $stream=$null
    try {
        if ($IsWindows) {
            $stream=[IO.FileSystemAclExtensions]::Create([IO.FileInfo]::new($temp),'CreateNew','FullControl','None',4096,'None',(Get-PmxPrivateAcl))
        } elseif ([Environment]::Version.Major -ge 7) {
            $options=[IO.FileStreamOptions]::new()
            $options.Mode='CreateNew'
            $options.Access='Write'
            $options.UnixCreateMode=[IO.UnixFileMode]384
            $stream=[IO.File]::Open($temp,$options)
        } else {
            $temp=& /usr/bin/mktemp -- "$temp.XXXXXXXX" 2>$null
            if ($LASTEXITCODE -or !$temp) { throw 'Register: Cannot create a private temporary file.' }
            $stream=[IO.File]::Open($temp,'Open','Write','None')
        }
        $stream.Write($bytes,0,$bytes.Length)
        $stream.Flush($true)
        $stream.Dispose()
        if ($Replace) {
            Assert-PmxLiteralPath "$Path.bak"
            [IO.File]::Replace($temp,$Path,"$Path.bak")
        } else { [IO.File]::Move($temp,$Path) }
    } finally {
        if ($stream) { $stream.Dispose(); [IO.File]::Delete($temp) }
    }
}
