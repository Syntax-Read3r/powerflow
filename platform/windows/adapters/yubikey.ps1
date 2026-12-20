# Use the real executable. Never run a similarly named function, alias or shim.
. (Join-Path $PSScriptRoot '../../common/yubikey-native.ps1')
. (Join-Path $PSScriptRoot '../../common/yubikey-ssh.ps1')

function Test-PFYubiAccess {
    param([switch]$Quiet)
    if (!$Quiet) { Write-Host 'Windows requires administrator access for YubiKey FIDO operations.' }
    if (Test-Admin) { return $true }
    Write-Host 'Reopen PowerShell as administrator under the same account and rerun this command.'
    return $false
}

function Test-PFYubiPublisher {
    param($Path,$Publisher)
    $sig = Get-AuthenticodeSignature -LiteralPath $Path -ErrorAction Stop
    return $sig.Status -eq 'Valid' -and $sig.SignerCertificate.Subject -match "(^|,\s*)O=$Publisher(,|$)"
}

function Get-PFYubiPackage {
    if ([Runtime.InteropServices.RuntimeInformation]::OSArchitecture -ne 'X64') { return }
    $root = Get-PackageManagerRoot
    $file = Join-Path $root 'apps/scoop/current/bin/scoop.ps1'
    $manifest = Join-Path $root 'buckets/main/bucket/yubikey-manager-cli.json'
    if ([IO.File]::Exists($file) -and [IO.File]::Exists($manifest)) {
        $pkg = Get-PFYubiPackageName scoop
        return [pscustomobject]@{ Manager='scoop'; Package=$pkg; File=$file
            Description="$pkg from Scoop Main for the current user. Run in a standard PowerShell session." }
    }
    # Use the installed Desktop App Installer package, never an arbitrary PATH hit.
    if (!(Get-Command Get-AppxPackage -ErrorAction SilentlyContinue)) { return }
    $app = Get-AppxPackage -Name Microsoft.DesktopAppInstaller -ErrorAction SilentlyContinue |
        Where-Object PackageFamilyName -eq 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe' | Select-Object -First 1
    if (!$app.InstallLocation) { return }
    $file = Join-Path $app.InstallLocation 'winget.exe'
    if (![IO.File]::Exists($file)) { return }
    $pkg = Get-PFYubiPackageName winget
    [pscustomobject]@{ Manager='winget'; Package=$pkg; File=$file
        Description="Scoop Main is unavailable. WinGet can install $pkg from winget for this machine. Windows may request elevation." }
}

function Install-PFYubiPackage {
    param($Plan)
    if ($Plan.Manager -eq 'scoop') {
        if (Test-Admin) { return New-PFYubiResult 'StandardUser' }
        $shell = Join-Path $PSHOME 'pwsh.exe'
        return Invoke-PFYubiProcess $shell @('-NoProfile','-File',$Plan.File,'install',$Plan.Package) Terminal
    }
    if ($Plan.Manager -eq 'winget') {
        return Invoke-PFYubiProcess $Plan.File @('install','--id',$Plan.Package,'--exact','--source','winget','--no-upgrade') Terminal
    }
    New-PFYubiResult 'Unsupported'
}

function Get-PFYubiStandalonePath {
    Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'Yubico/YubiKey Manager CLI/ykman.exe'
}

function Resolve-PFYubiExecutable {
    $root = Get-PackageManagerRoot
    $standalone = Get-PFYubiStandalonePath
    $binary = Join-Path $root 'apps/yubikey-manager-cli/current/ykman.exe'
    $shim = Join-Path $root 'shims/ykman.exe'
    $found = @($standalone,$binary | Where-Object { [IO.File]::Exists($_) })
    foreach ($app in Get-Command ykman,ykman.exe -All -CommandType Application -ErrorAction SilentlyContinue) {
        if ($app.Source -notin $standalone,$binary,$shim) { return New-PFYubiResult 'Conflict' }
    }
    if ($binary -in $found -or [IO.File]::Exists($shim)) {
        $meta = [IO.Path]::ChangeExtension($shim,'shim')
        if (![IO.File]::Exists($shim) -or ![IO.File]::Exists($meta) -or $binary -notin $found -or
            [IO.File]::ReadAllText($meta) -notmatch ('(?im)^path\s*=\s*"?'+[regex]::Escape($binary)+'"?\s*$')) {
            return New-PFYubiResult 'Untrusted'
        }
    }
    if (!$found.Count) { return New-PFYubiResult 'Missing' }
    if ($found.Count -ne 1) { return New-PFYubiResult 'Conflict' }
    $file = $found[0]
    if ((Get-Item -LiteralPath $file).LinkType -or
        ((Test-Admin) -and !(Test-PFYubiPublisher $file 'Yubico (AB|Inc\.?)'))) {
        return New-PFYubiResult 'Untrusted'
    }
    New-PFYubiResult Ok -Path $file
}

function Get-PFYubiSshDistribution {
    $system = Join-Path ([Environment]::SystemDirectory) 'OpenSSH'
    $programs = Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'OpenSSH'
    $dirs = @()
    foreach ($name in 'ssh','ssh-keygen') {
        $apps = @(Get-Command "$name.exe" -All -CommandType Application -ErrorAction SilentlyContinue)
        if (!$apps.Count) { return New-PFYubiResult 'Missing' }
        foreach ($app in $apps) {
            $dir = [IO.Path]::GetDirectoryName($app.Source)
            if ($dir -notin $system,$programs) { return New-PFYubiResult 'Conflict' }
            if (!(Test-PFYubiPublisher $app.Source 'Microsoft Corporation')) { return New-PFYubiResult 'Untrusted' }
            $dirs += $dir
        }
    }
    if (@($dirs | Sort-Object -Unique).Count -ne 1) { return New-PFYubiResult 'Conflict' }
    $helper = Join-Path $dirs[0] 'ssh-sk-helper.exe'
    if (![IO.File]::Exists((Join-Path ([Environment]::SystemDirectory) 'webauthn.dll')) -or
        ![IO.File]::Exists($helper) -or !(Test-PFYubiPublisher $helper 'Microsoft Corporation')) {
        return New-PFYubiResult 'Provider'
    }
    [pscustomobject]@{Success=$true; Ssh=(Join-Path $dirs[0] 'ssh.exe')
        Keygen=(Join-Path $dirs[0] 'ssh-keygen.exe'); Minimum=[version]'8.9'; NativeWindows=$true}
}

function Test-PFYubiRegularFile {
    param($Path)
    return !([IO.File]::GetAttributes($Path) -band [IO.FileAttributes]::Device)
}

function Get-PFYubiHome {
    $profilePath = [Environment]::GetFolderPath('UserProfile')
    if ($profilePath -eq $HOME -and $profilePath -match '^[A-Za-z]:\\') { return $profilePath }
}

function Get-PFYubiAcl {
    param([switch]$Directory)
    $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User
    if ($Directory) {
        $acl = [Security.AccessControl.DirectorySecurity]::new()
        $rule = [Security.AccessControl.FileSystemAccessRule]::new($sid,'FullControl','ContainerInherit, ObjectInherit','None','Allow')
    } else {
        $acl = [Security.AccessControl.FileSecurity]::new()
        $rule = [Security.AccessControl.FileSystemAccessRule]::new($sid,'FullControl','Allow')
    }
    $acl.SetOwner($sid)
    $acl.SetAccessRuleProtection($true,$false)
    $acl.AddAccessRule($rule)
    return $acl
}

function New-PFYubiDirectory {
    param($Path)
    [IO.FileSystemAclExtensions]::Create([IO.DirectoryInfo]::new($Path),(Get-PFYubiAcl -Directory))
}

function Set-PFYubiPrivate {
    param($Path,[switch]$Directory)
    $acl = Get-PFYubiAcl -Directory:$Directory
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    [IO.FileSystemAclExtensions]::SetAccessControl($item,$acl)
    $saved = Get-Acl -LiteralPath $Path -ErrorAction Stop
    if (!$saved.AreAccessRulesProtected -or $saved.Access.Count -ne 1 -or
        $saved.GetOwner([Security.Principal.SecurityIdentifier]) -ne [Security.Principal.WindowsIdentity]::GetCurrent().User) {
        throw 'Permission check failed'
    }
}
