. "$repo/platform/common/installation-inventory.ps1"
$box=[IO.Directory]::CreateTempSubdirectory('pf-recovery-').FullName
try {
    $old=Join-Path $box 'existing'
    $new=Join-Path $box 'new'
    $original=Join-Path $box 'original'
    [IO.File]::WriteAllText($old,'old')
    [IO.File]::WriteAllText($new,'update')
    $tx=Start-PFInstallTransaction $box
    $fail=$false
    try {
        Set-PFInstallEntry $tx $old (Get-PFInstallHash $old) $new (Get-PFInstallHash $new)
        Set-PFInstallEntry $tx $original '' $new (Get-PFInstallHash $new)
        Set-PFInstallEntry $tx $old 'incorrect digest'
    } catch { $fail=$true }
    Assert-Core ($fail -and [IO.File]::ReadAllText($old) -ceq 'update') 'mid-install fault'
    $blocked=$false
    try { Start-PFInstallTransaction $box } catch { $blocked=$true }
    Assert-Core $blocked 'interrupted transaction blocks a second writer'
    Close-PFInstallTransaction $tx
    Assert-Core ((Get-Content $old) -ceq 'old' -and !(Test-Path $original)) 'rollback restores earlier bytes'
    $conflict=Join-Path $box 'conflict'
    [void][IO.Directory]::CreateDirectory($conflict)
    $protected=Join-Path $conflict 'user'
    [IO.File]::WriteAllText($protected,'old')
    $tx=Start-PFInstallTransaction $conflict
    Set-PFInstallEntry $tx $protected (Get-PFInstallHash $protected) $new (Get-PFInstallHash $new)
    [IO.File]::WriteAllText($protected,'concurrent edit')
    $blocked=$false
    try { Close-PFInstallTransaction $tx } catch { $blocked=$true }
    Assert-Core ($blocked -and [IO.File]::ReadAllText($protected) -ceq 'concurrent edit' -and
        [IO.File]::ReadAllText("$($tx.Dir)/0.old") -ceq 'old' -and (Test-Path "$($tx.Dir)/journal.jsonl")) 'rollback conflict keeps both copies and journal'
    $platform=if ($IsWindows) { 'windows' } else { 'linux' }
    $profileDir=Join-Path $box 'profile'
    [void][IO.Directory]::CreateDirectory($profileDir)
    $PROFILE=Join-Path $profileDir 'Microsoft.PowerShell_profile.ps1'
    [IO.File]::WriteAllText($PROFILE,'# previous profile')
    $previousLocal=$env:LOCALAPPDATA
    $previousXdg=$env:XDG_DATA_HOME
    $env:LOCALAPPDATA=$env:XDG_DATA_HOME=$box
    try {
        # Fake only package-manager detection. Never install a tool from a test.
        $source=Join-Path $box 'source'
        [void][IO.Directory]::CreateDirectory("$source/docs")
        foreach ($item in 'components','platform','config','windows-only','install.ps1','uninstall.ps1','Microsoft.PowerShell_profile.ps1','docs/git-rl') {
            Copy-Item -LiteralPath (Join-Path $repo $item) -Destination (Join-Path $source $item) -Recurse
        }
        Set-Content -LiteralPath "$source/platform/$platform/adapters/packages.ps1" -Value 'function Test-PackageManager { $false }; function Install-PackageManager { throw "Unexpected install" }'
        if ($IsWindows) { Set-Content -LiteralPath "$source/platform/$platform/adapters/packages.ps1" -Value 'function Test-PackageManager { $true }; function Confirm-PackageManagerRemoval { $false }' }
        & "$source/install.ps1" -Prefix $source -Yes -NoDeps 6>$null
        Add-Content -LiteralPath "$profileDir/config/PowerFlow.settings.ps1" -Value '# keep me'
        $private=Join-Path $profileDir 'components/core/private.txt'
        [IO.File]::WriteAllText($private,'unowned')
        & "$source/install.ps1" -Prefix $source -Yes -NoDeps 6>$null
        Assert-Core ((Get-Content $private) -ceq 'unowned') 'unowned nested file survived reinstall'
        $recordPath=Join-Path $profileDir '.powerflow-manifest.json'
        $record=[IO.File]::ReadAllText($recordPath)
        $forged=$record|ConvertFrom-Json
        $forged.dependencies=@(@{name='git';installedByPowerFlow=$true})
        [IO.File]::WriteAllText($recordPath,($forged|ConvertTo-Json -Depth 8))
        $blocked=$false
        try { Get-PFInstallationInventory $profileDir $platform } catch { $blocked=$_.Exception.Message -match 'Ownership record' }
        Assert-Core $blocked 'forged tool ownership blocked'
        [IO.File]::WriteAllText($recordPath,$record)
        $script:PowerFlowRoot=$profileDir
        . "$repo/components/core/recovery.ps1"
        function Read-Host { 'no' }
        $preview=Get-CoreOutput { powerflow-uninstall }
        Assert-Core ($preview -match 'verified PowerFlow files' -and (Test-Path "$profileDir/uninstall.ps1")) 'profile removal can decline'
        $receipt="$profileDir/.powerflow-ownership.sha256"
        $saved=[IO.File]::ReadAllText($receipt)
        & {
            function Read-Host { [IO.File]::WriteAllText($receipt,'changed'); 'yes' }
            $result=Get-CoreOutput { powerflow-uninstall }
            Assert-Core ($result -match 'Review again' -and (Test-Path $recordPath) -and (Test-Path "$profileDir/uninstall.ps1")) 'changed preview blocks removal'
        }
        [IO.File]::WriteAllText($receipt,$saved)
        & "$profileDir/uninstall.ps1" -Yes -KeepDeps 6>$null
        Assert-Core ((Get-Content $PROFILE) -ceq '# previous profile' -and (Test-Path $private) -and
            ([IO.File]::ReadAllText("$profileDir/config/PowerFlow.settings.ps1").Contains('# keep me')) -and !(Test-Path "$profileDir/.powerflow-manifest.json")) 'restore and preserve'
    } finally { $env:LOCALAPPDATA=$previousLocal; $env:XDG_DATA_HOME=$previousXdg }
} finally { Remove-Item -LiteralPath $box -Recurse -Force }
