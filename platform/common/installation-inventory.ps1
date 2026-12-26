# Shared by the standalone installer and both removal entry points.
# All authority comes from the current profile root and the trusted distribution.
function Get-PFInstallHash {
    param([string]$Path,[switch]$Text)
    if (![IO.File]::Exists($Path)) { throw "Missing installation file: $Path" }
    $sha=[Security.Cryptography.SHA256]::Create()
    try {
        if ($Text) {
            $data=[Text.Encoding]::UTF8.GetBytes([IO.File]::ReadAllText($Path).Replace("`r`n","`n"))
            $bytes=$sha.ComputeHash($data)
        } else {
            $stream=[IO.File]::OpenRead($Path)
            try { $bytes=$sha.ComputeHash($stream) } finally { $stream.Dispose() }
        }
        [BitConverter]::ToString($bytes).Replace('-','')
    } finally { $sha.Dispose() }
}

function Assert-PFInstallPath {
    param([string]$Path)
    if (!$Path -or ![IO.Path]::IsPathFullyQualified($Path) -or [IO.Path]::GetFullPath($Path) -cne $Path -or
        $Path -match '[\x00-\x1f]' -or ($IsWindows -and $Path.Substring(2).Contains(':'))) { throw 'Invalid installation path.' }
    for ($p=$Path; $p; $p=[IO.Path]::GetDirectoryName($p)) {
        try { $attr=[IO.File]::GetAttributes($p) }
        catch [IO.FileNotFoundException] { continue }
        catch [IO.DirectoryNotFoundException] { continue }
        if ($attr -band [IO.FileAttributes]::ReparsePoint) { throw "Installation path contains a link: $p" }
    }
}

function Get-PFOwnedRelativePath {
    param([string]$Root,[string]$Path)
    $prefix=$Root+[IO.Path]::DirectorySeparatorChar
    if (!$Path.StartsWith($prefix,[StringComparison]::Ordinal)) { throw 'Installation manifest points outside the profile.' }
    $relative=$Path.Substring($prefix.Length).Replace([IO.Path]::DirectorySeparatorChar,'/')
    if ($relative -cnotmatch '\A(?:Microsoft\.PowerShell_profile\.ps1|(?:un)?install\.ps1|(?:components|config|platform|windows-only|docs/git-rl)/[A-Za-z0-9._/-]+\.(?:ps1|json|sh|cs|md))\z' -or
        $relative -match '(^|/)\.{1,2}(/|$)|//') { throw "Unexpected installation file: $relative" }
    Assert-PFInstallPath $Path
    if ([IO.Directory]::Exists($Path)) { throw "Expected a file, found a directory: $relative" }
    $relative
}

# Detect missing, stale or independently edited ownership records. Optional
# tool metadata and notice state can change without authorising file removal.
function Get-PFOwnershipDigest {
    param($Record)
    $fields=@($Record.installId,$Record.version,$Record.platform,$Record.installRoot,
        $Record.profilePath,$Record.backup,$Record.backupHash,$Record.customSettings)
    foreach ($file in $Record.files) {
        $key=Get-PFOwnedRelativePath $Record.installRoot $file
        $fields+=@($file,$Record.hashes.PSObject.Properties[$key].Value)
    }
    foreach ($tool in $Record.dependencies) { $fields+=@($tool.name,$tool.kind,$tool.installedByPowerFlow) }
    $bytes=[Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $fields -Compress))
    $sha=[Security.Cryptography.SHA256]::Create()
    try { [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-','') }
    finally { $sha.Dispose() }
}

function Get-PFInstallationInventory {
    param([string]$Root,[string]$Platform,[switch]$ForInstall)
    $ErrorActionPreference='Stop'
    $path=Join-Path $Root '.powerflow-manifest.json'
    Assert-PFInstallPath $path
    $receipt=Join-Path $Root '.powerflow-ownership.sha256'
    Assert-PFInstallPath $receipt
    $inventory=@{ReceiptPath=$receipt;ReceiptHash=$null;Files=@{};Changed=@();Record=$null;Digest=$null;Legacy=$false}
    if (!(Test-Path -LiteralPath $path)) {
        if ($ForInstall -and !(Test-Path -LiteralPath $receipt)) { return $inventory }
        throw 'Installation manifest missing. Restore the matching manifest or reinstall from a trusted copy before removing files.'
    }
    $inventory.Digest=Get-PFInstallHash $path
    $m=Get-Content -Raw -LiteralPath $path | ConvertFrom-Json -ErrorAction Stop
    $profileFile=Join-Path $Root 'Microsoft.PowerShell_profile.ps1'
    if (!$m -or $m -is [array] -or $m.installRoot -cne $Root -or $m.profilePath -cne $profileFile -or
        $m.platform -cne $Platform -or $m.files -isnot [array] -or !$m.files.Count -or
        $m.version -isnot [string] -or !$m.version -or $m.dependencies -isnot [array]) { throw 'Invalid installation manifest or platform.' }
    $inventory.Record=$m
    $legacy=$null -eq $m.inventorySchema
    $inventory.Legacy=$legacy
    if ($legacy) {
        if ((Test-Path -LiteralPath $receipt) -or $m.version -notin '5.9.1','5.9.2') { throw 'Unrecognised legacy manifest. Restore a verified inventory for this release before continuing.' }
        $reference=Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'legacy-installation.json') | ConvertFrom-Json -AsHashtable
    } elseif ($m.inventorySchema -isnot [long] -or $m.inventorySchema -ne 1 -or $m.installId -isnot [string] -or $m.installId -cnotmatch '^[a-f0-9]{32}$' -or
        !$m.hashes -or @($m.hashes.PSObject.Properties).Count -ne $m.files.Count) {
        throw 'Unsupported or damaged installation manifest.'
    }
    if (!$legacy) {
        $inventory.ReceiptHash=Get-PFInstallHash $receipt
        if ([IO.File]::ReadAllText($receipt).Trim() -cne (Get-PFOwnershipDigest $m)) {
            throw 'Ownership record does not match the manifest. Restore the matching pair before continuing.'
        }
    }
    if ($m.backup) {
        if ($m.backup -isnot [string] -or $m.backup -cnotmatch ('\A'+[regex]::Escape($profileFile)+'\.powerflow-backup\.\d{8}-\d{6}(?:-[a-f0-9]{32})?\z')) {
            throw 'Invalid profile backup path.'
        }
        Assert-PFInstallPath $m.backup
        $inventory.BackupHash=Get-PFInstallHash $m.backup
        if (!$legacy -and $inventory.BackupHash -cne $m.backupHash) { throw 'The original profile backup changed. Restore it before continuing.' }
    }
    $tools=@{}
    foreach ($d in $m.dependencies) {
        if ($d.name -isnot [string] -or $d.name -notin 'starship','fzf','zoxide','lsd','git','nerd-font' -or
            $d.installedByPowerFlow -isnot [bool] -or $tools.ContainsKey($d.name) -or
            (($d.name -eq 'nerd-font') -ne ($d.kind -eq 'font'))) { throw 'Invalid tool ownership in installation manifest.' }
        $tools[$d.name]=$true
    }
    foreach ($file in $m.files) {
        if ($file -isnot [string] -or $inventory.Files.ContainsKey($file)) { throw 'Duplicate or invalid installation entry.' }
        $key=Get-PFOwnedRelativePath $Root $file
        $expected=if ($legacy) { $reference[$key][$m.version] } else { $m.hashes.PSObject.Properties[$key].Value }
        if ($expected -isnot [string] -or $expected -cnotmatch '^[0-9A-F]{64}$') { throw "Missing ownership evidence for $key." }
        $actual=if ([IO.File]::Exists($file)) { Get-PFInstallHash $file }
        $inventory.Files[$file]=$actual
        if (!$actual) { continue }
        $comparison=if ($legacy) { Get-PFInstallHash $file -Text } else { $actual }
        if ($expected -cne $comparison -or ($key -ceq 'config/PowerFlow.settings.ps1' -and $m.customSettings)) { $inventory.Changed+=$file }
    }
    foreach ($essential in 'Microsoft.PowerShell_profile.ps1','config/PowerFlow.settings.ps1','uninstall.ps1') {
        if (!$inventory.Files.ContainsKey((Join-Path $Root $essential))) { throw "Missing $essential in installation manifest." }
    }
    if ($inventory.Digest -cne (Get-PFInstallHash $path)) { throw 'Installation manifest changed during review.' }
    return $inventory
}

function Start-PFInstallTransaction {
    param([string]$Root)
    $dir=Join-Path $Root '.powerflow-recovery'
    Assert-PFInstallPath $dir
    if (Test-Path -LiteralPath $dir) { throw "An earlier operation needs review. Preserve $dir and restore the journalled files before retrying." }
    [void](New-Item -ItemType Directory -Path $dir -ErrorAction Stop)
    if ($IsLinux) {
        & (Get-Command chmod -CommandType Application -ErrorAction Stop)[0].Source 700 -- $dir
        if ($LASTEXITCODE -ne 0) { throw 'Cannot make the recovery directory private.' }
    }
    @{Dir=$dir; Root=$Root; Entries=[Collections.Generic.List[object]]::new()}
}

function Set-PFInstallEntry {
    param($Transaction,[string]$Path,[string]$Expected,[string]$Source,[string]$Hash)
    $ErrorActionPreference='Stop'
    Assert-PFInstallPath $Path
    $n=$Transaction.Entries.Count
    $saved=Join-Path $Transaction.Dir "$n.old"
    $temp=Join-Path $Transaction.Dir "$n.new"
    if ($Source) {
        [IO.File]::Copy($Source,$temp,$false)
        if ((Get-PFInstallHash $temp) -cne $Hash) { throw 'Staged file verification failed.' }
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($Path))
    }
    if ($Expected) {
        if ((Get-PFInstallHash $Path) -cne $Expected) { throw "File changed during review: $Path" }
    } elseif (Test-Path -LiteralPath $Path) { throw "An unexpected file appeared: $Path" }
    $entry=@{Path=$Path;Old=$Expected;New=$Hash;Index=$n}
    [IO.File]::AppendAllText((Join-Path $Transaction.Dir 'journal.jsonl'),($entry|ConvertTo-Json -Compress)+"`n")
    $Transaction.Entries.Add($entry)
    if ($Expected) { [IO.File]::Move($Path,$saved) }
    if ($Source) { [IO.File]::Move($temp,$Path) }
    if ($Expected -and (Get-PFInstallHash $saved) -cne $Expected) { throw "File changed during replacement: $Path" }
    if ($Source -and (Get-PFInstallHash $Path) -cne $Hash) { throw "Installation readback failed: $Path" }
}

function Close-PFInstallTransaction {
    param($Transaction,[switch]$Commit)
    if (!$Transaction) { return }
    $ErrorActionPreference='Stop'
    $dir=$Transaction.Dir
    if (!$Commit) {
        for ($n=$Transaction.Entries.Count-1;$n -ge 0;$n--) {
            $e=$Transaction.Entries[$n]
            $saved=Join-Path $dir "$n.old"
            Assert-PFInstallPath $e.Path
            if ($e.Old -and ![IO.File]::Exists($saved)) { continue }
            if (Test-Path -LiteralPath $e.Path) {
                if (!$e.New -or (Get-PFInstallHash $e.Path) -cne $e.New) { throw "Concurrent change preserved. Review recovery files at $dir" }
                [IO.File]::Move($e.Path,(Join-Path $dir "$n.undo"))
            }
            if ($e.Old) {
                [IO.File]::Move($saved,$e.Path)
                if ((Get-PFInstallHash $e.Path) -cne $e.Old) { throw "Review restored file and journal in $dir" }
            }
        }
    }
    # Only retire our own entries. Unknown children keep the recovery folder intact.
    try {
        foreach ($n in 0..$Transaction.Entries.Count) {
            foreach ($ext in 'old','new','undo') { [IO.File]::Delete((Join-Path $dir "$n.$ext")) }
        }
        foreach ($file in 'journal.jsonl','manifest','settings','ownership') { [IO.File]::Delete((Join-Path $dir $file)) }
        [IO.Directory]::Delete($dir)
    } catch { Write-Warning "Review remaining recovery files in $dir" }
}
