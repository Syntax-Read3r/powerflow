$selectionState=@{Rejected=0}
$root=[IO.Directory]::CreateTempSubdirectory('pf-release-').FullName
try {
    . "$repo/install.ps1" -ReleaseFunctionsOnly
    $ver=Get-PFSettingsVersion $repo
    foreach ($pair in @(
        @('install.ps1',"`$bootstrapVersion='$ver'"),
        @('install.sh',('$tag="v'+$ver+'"')),
        @('install-gui.sh',"/releases/download/v$ver/install.sh")
    )) {
        Assert-Core ([IO.File]::ReadAllText((Join-Path $repo $pair[0])).Contains($pair[1])) "bootstrap version $($pair[0])"
    }
    $asset=@{id=20;state='uploaded';name="powerflow-v$ver.zip";digest='sha256:'+('a'*64);size=12
        browser_download_url="https://github.com/Syntax-Read3r/powerflow/releases/download/v$ver/powerflow-v$ver.zip"}
    $meta=@{tag_name="v$ver";id=12;draft=$false;prerelease=$false;published_at='2026-01-01';assets=@($asset)}
    function Invoke-RestMethod { $meta }
    & {
        $PROFILE=Join-Path $root 'Microsoft.PowerShell_profile.ps1'
        function Invoke-RestMethod { throw 'Offline bootstrap fixture' }
        $blocked=$false
        try { & ([scriptblock]::Create([IO.File]::ReadAllText("$repo/install.ps1"))) -Yes -NoDeps }
        catch { $blocked=$_.Exception.Message -eq 'Offline bootstrap fixture' }
        Assert-Core $blocked 'piped bootstrap fails closed without a release'
    }
    $selected=Get-PFReleaseSelection $ver
    Assert-Core ($selected.AssetId -eq 20 -and $selected.ReleaseId -eq 12) 'immutable release identity'
    foreach ($prop in 'draft','prerelease','tag_name','assets') {
        $old=$meta[$prop]
        $meta[$prop]=if ($prop -eq 'assets') { @($asset,$asset) } else { $true }
        $refused=$false
        try { Get-PFReleaseSelection $ver } catch { $refused=$true }
        Assert-Core $refused "reject $prop"
        $meta[$prop]=$old
    }
    foreach ($bad in 'digest','browser_download_url','name','size') {
        $old=$asset[$bad]
        $asset[$bad]='invalid'
        $refused=$false
        try { Get-PFReleaseSelection $ver } catch { $refused=$true }
        Assert-Core $refused "reject $bad"
        $asset[$bad]=$old
    }
    foreach ($case in 'valid','bad-hash','missing','missing-common','missing-view','duplicate','traversal','wrong-version','link','catalogue') {
        $archive=Join-Path $root "$case.zip"
        $destination=Join-Path $root $case
        $zip=[IO.Compression.ZipFile]::Open($archive,'Create')
        try {
            foreach ($file in 'install.ps1','uninstall.ps1','Microsoft.PowerShell_profile.ps1','config/PowerFlow.settings.ps1',
                'platform/common/legacy-installation.json','docs/git-rl/README.md','components/files/replacement.ps1',
                'platform/linux/adapters/file-replacement.ps1','platform/windows/adapters/file-replacement.ps1',
                'platform/common/installation-inventory.ps1','platform/common/powerflow-update.ps1','components/core/releases.json',
                'components/shared/terminal.ps1','components/proxmox/resource-readings.ps1',
                'platform/common/container.ps1','platform/common/proxmox-management.ps1','platform/common/ssh-session.ps1','platform/common/reachability.ps1',
                'platform/linux/adapters/container.ps1','platform/linux/adapters/proxmox-management.ps1','platform/linux/adapters/ssh-session.ps1','platform/linux/adapters/reachability.ps1',
                'platform/windows/adapters/container.ps1','platform/windows/adapters/proxmox-management.ps1','platform/windows/adapters/ssh-session.ps1','platform/windows/adapters/reachability.ps1') {
                if ($case -eq 'missing-view' -and $file -eq 'components/proxmox/resource-readings.ps1') { continue }
                if ($case -eq 'missing-common' -and $file -eq 'platform/common/container.ps1') { continue }
                if ($case -eq 'missing' -and $file -eq 'install.ps1') { continue }
                if ($case -eq 'catalogue' -and $file -eq 'components/core/releases.json') {
                    $writer=[IO.StreamWriter]::new($zip.CreateEntry($file).Open())
                    try { $writer.Write((@{schema=1;retired=@();releases=@(@{version=$ver})} | ConvertTo-Json -Depth 5)) }
                    finally { $writer.Dispose() }
                    continue
                }
                $null=[IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,(Join-Path $repo $file),$file)
            }
            if ($case -eq 'duplicate') { $null=$zip.CreateEntry('INSTALL.PS1') }
            if ($case -eq 'traversal') { $null=$zip.CreateEntry('../escaped') }
            if ($case -eq 'link') { $zip.CreateEntry('link').ExternalAttributes=0xA1FF0000 }
        } finally { $zip.Dispose() }
        $selected.Size=(Get-Item $archive).Length
        $selected.Hash=if ($case -eq 'bad-hash') { '0'*64 } else { (Get-FileHash $archive).Hash }
        $selected.Version=if ($case -eq 'wrong-version') { '9.9.9' } else { $ver }
        $refused=$false
        try { Expand-PFVerifiedRelease $selected $archive $destination }
        catch { $refused=$true; if ($case -eq 'valid') { throw } }
        Assert-Core ($refused -eq ($case -ne 'valid') -and !(Test-Path "$root/escaped")) "archive $case"
    }
} finally { [IO.Directory]::Delete($root,$true) }
