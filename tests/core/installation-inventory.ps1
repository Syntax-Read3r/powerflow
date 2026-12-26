. "$repo/platform/common/installation-inventory.ps1"
$root=[IO.Directory]::CreateTempSubdirectory('pf-inventory-').FullName
try {
    $manifestPath=Join-Path $root '.powerflow-manifest.json'
    $profileFile=Join-Path $root 'Microsoft.PowerShell_profile.ps1'
    $record=[ordered]@{version='5.9.2';platform='linux';installRoot=$root;profilePath=$profileFile;dependencies=@()
        files=@($profileFile,(Join-Path $root 'config/PowerFlow.settings.ps1'),(Join-Path $root 'uninstall.ps1'))}
    foreach ($kind in 'missing','corrupt','outside','traversal','duplicate','backup','schema','tool','legacy') {
        $m=[ordered]@{}; foreach ($k in $record.Keys) { $m[$k]=$record[$k] }
        switch ($kind) {
            'missing' { }
            'corrupt' { [IO.File]::WriteAllText($manifestPath,'{') }
            'outside' { $m.files+=@((Join-Path $repo 'README.md')) }
            'traversal' { $m.files+=@((Join-Path $root 'components/../config/private.ps1')) }
            'duplicate' { $m.files+=@($profileFile) }
            'backup' { $m.backup=Join-Path $root 'other.ps1' }
            'schema' { $m.inventorySchema=999 }
            'tool' { $m.dependencies=@(@{name='git';installedByPowerFlow='false'}) }
            'legacy' { [IO.File]::WriteAllText($profileFile,'edited') }
        }
        if ($kind -notin 'corrupt','missing') { [IO.File]::WriteAllText($manifestPath,($m|ConvertTo-Json -Depth 6)) }
        $failed=$false
        try { $preview=Get-PFInstallationInventory $root linux } catch { $failed=$true; if ($kind -eq 'legacy') { throw } }
        Assert-Core ($failed -eq ($kind -ne 'legacy')) "inventory $kind"
    }
    Assert-Core ($preview.Legacy -and $preview.Changed -contains $profileFile) 'legacy edits detected'
} finally { [IO.Directory]::Delete($root,$true) }
