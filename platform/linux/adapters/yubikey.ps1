# The distro package and native OpenSSH live in system paths. Never run a PATH candidate.
. (Join-Path $PSScriptRoot '../../common/yubikey-native.ps1')
. (Join-Path $PSScriptRoot '../../common/yubikey-ssh.ps1')

function Test-PFYubiAccess { param([switch]$Quiet) return $true }

function Get-PFYubiDistro {
    $line = Get-Content -LiteralPath /etc/os-release -ErrorAction SilentlyContinue |
        Where-Object { $_ -cmatch '^ID=' } | Select-Object -First 1
    if ($line) { return $line.Substring(3).Trim('"',"'") }
    return 'unknown'
}

function Get-PFYubiPackage {
    $manager = Get-PackageManagerName
    $expected = @{debian='apt';ubuntu='apt';fedora='dnf';arch='pacman';alpine='apk'}
    if ($expected[(Get-PFYubiDistro)] -ne $manager) { return }
    $package = Resolve-PackageName 'ykman'
    switch ($manager) {
        apt {
            $probe = Invoke-PFYubiProcess '/usr/bin/apt-cache' @('policy',$package)
            if ($probe.Text -notmatch '(?m)^\s*Candidate:\s+[0-9a-zA-Z]') { return }
            $exe = '/usr/bin/apt-get'
            $options = @('install','--no-upgrade',$package)
        }
        dnf {
            $exe = '/usr/bin/dnf'
            $probe = Invoke-PFYubiProcess $exe @('list','--available',$package)
            $options = @('install',$package)
        }
        pacman {
            $exe = '/usr/bin/pacman'
            $probe = Invoke-PFYubiProcess $exe @('-Si',$package)
            $options = @('-S','--needed',$package)
        }
        apk {
            $exe = '/sbin/apk'
            $probe = Invoke-PFYubiProcess $exe @('search','-x',$package)
            if ($probe.Text -notmatch '^yubikey-manager-[0-9]') { return }
            $options = @('add',$package)
        }
        default { return }
    }
    if (!$probe.Success) { return }
    [pscustomobject]@{Manager=$manager; Package=$package; File=$exe; Options=$options
        Description="$package from configured $manager repositories. Requires root or sudo."}
}

function Install-PFYubiPackage {
    param($Plan)
    if ((Invoke-PFYubiProcess '/usr/bin/id' @('-u')).Text.Trim() -eq '0') {
        return Invoke-PFYubiProcess $Plan.File $Plan.Options Terminal
    }
    if (!(Test-Path -LiteralPath /usr/bin/sudo)) { return New-PFYubiResult 'Denied' }
    Invoke-PFYubiProcess '/usr/bin/sudo' (@('--',$Plan.File) + $Plan.Options) Terminal
}

function Test-PFYubiLinuxPackage {
    param($File)
    switch (Get-PackageManagerName) {
        apt {
            $owner = Invoke-PFYubiProcess '/usr/bin/dpkg-query' @('-S',$File)
            if (!$owner.Success -or $owner.Text -notmatch '^(yubikey-manager|python3-ykman): ') { return $false }
            $check = Invoke-PFYubiProcess '/usr/bin/dpkg' @('--verify',$Matches[1])
        }
        dnf { $check = Invoke-PFYubiProcess '/usr/bin/rpm' @('-Vf',$File) }
        pacman {
            $check = Invoke-PFYubiProcess '/usr/bin/pacman' @('-Qkk','yubikey-manager')
            return $check.Success -and $check.Text -match ' 0 altered files'
        }
        apk {
            $check = Invoke-PFYubiProcess '/sbin/apk' @('info','--who-owns',$File)
            return $check.Success -and $check.Text -match 'owned by yubikey-manager-'
        }
        default { return $false }
    }
    return $check.Success -and !$check.Text.Trim()
}

function Test-PFYubiLinuxPath {
    param($Name)
    foreach ($app in Get-Command $Name -All -CommandType Application -ErrorAction SilentlyContinue) {
        if ($app.Source -ceq "/usr/bin/$Name") { continue }
        if ($app.Source -ceq "/bin/$Name" -and (Get-Item /bin).ResolvedTarget -ceq '/usr/bin') { continue }
        return $false
    }
    return $true
}

function Resolve-PFYubiExecutable {
    $file = '/usr/bin/ykman'
    if (!(Test-PFYubiLinuxPath 'ykman')) { return New-PFYubiResult 'Conflict' }
    if (![IO.File]::Exists($file)) { return New-PFYubiResult 'Missing' }
    if ((Get-Item -LiteralPath $file).LinkType -or !(Test-PFYubiLinuxPackage $file)) {
        return New-PFYubiResult 'Untrusted'
    }
    New-PFYubiResult Ok -Path $file
}

function Get-PFYubiSshDistribution {
    foreach ($name in 'ssh','ssh-keygen') {
        if (!(Test-PFYubiLinuxPath $name)) { return New-PFYubiResult 'Conflict' }
        if (![IO.File]::Exists("/usr/bin/$name")) { return New-PFYubiResult 'Missing' }
        if ((Get-Item -LiteralPath "/usr/bin/$name").LinkType) { return New-PFYubiResult 'Untrusted' }
    }
    $helper = @('/usr/lib/openssh/ssh-sk-helper','/usr/libexec/openssh/ssh-sk-helper',
        '/usr/lib/ssh/ssh-sk-helper','/usr/libexec/ssh-sk-helper') | Where-Object { [IO.File]::Exists($_) }
    if (@($helper).Count -ne 1 -or (Get-Item -LiteralPath $helper).LinkType) { return New-PFYubiResult 'Provider' }
    $deps = Invoke-PFYubiProcess '/usr/bin/ldd' @($helper)
    if (!$deps.Success -or $deps.Text -notmatch 'libfido2\.so' -or $deps.Text -match 'not found') {
        return New-PFYubiResult 'Provider'
    }
    [pscustomobject]@{Success=$true; Ssh='/usr/bin/ssh'; Keygen='/usr/bin/ssh-keygen'
        Minimum=[version]'8.4'; NativeWindows=$false}
}

function Test-PFYubiRegularFile {
    param($Path)
    # Never open a named pipe, socket, device or hard link during public discovery.
    $stat = if ([IO.File]::Exists('/usr/bin/stat')) { '/usr/bin/stat' } else { '/bin/stat' }
    $mode = & $stat -c '%f:%h' -- $Path 2>$null
    return $LASTEXITCODE -eq 0 -and $mode -match '^8[0-9a-f]{3}:1$'
}

function Get-PFYubiHome {
    $id = Invoke-PFYubiProcess '/usr/bin/id' @('-u')
    if (!$id.Success -or $env:SUDO_USER) { return }
    $user = Invoke-PFYubiProcess '/usr/bin/getent' @('passwd',$id.Text.Trim())
    if ($user.Success -and ($user.Text -split ':')[5] -ceq $HOME) { return $HOME }
}

function Set-PFYubiPrivate {
    param($Path,[switch]$Directory)
    $mode = if ($Directory) { 448 } else { 384 }
    [IO.File]::SetUnixFileMode($Path,[IO.UnixFileMode]$mode)
    if ([int][IO.File]::GetUnixFileMode($Path) -ne $mode) { throw 'Permission check failed' }
}

function New-PFYubiDirectory {
    param($Path)
    $null = [IO.Directory]::CreateDirectory($Path,[IO.UnixFileMode]448)
}
