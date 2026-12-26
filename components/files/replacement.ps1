# Domain   : Files
# File     : components/files/replacement.ps1
# Purpose  : Share identity, content verification and collision handling across file transfers.
# Functions: Get-PFTransferPath, Join-PFTransferLeaf, Get-PFTransferStamp, Assert-PFTransferStamp,
#            Remove-PFTransferSource, Invoke-PFFileTransfer
# Depends  : platform file-replacement adapter
function Get-PFTransferPath {
    param([string]$Path)
    $provider = $drive = $null
    $full = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path,[ref]$provider,[ref]$drive)
    if ($provider.Name -ne 'FileSystem' -or $full -match '[\r\n]' -or
        ($IsWindows -and $full.Substring(2).Contains(':'))) { throw 'Choose a regular filesystem path.' }
    $full
}

function Join-PFTransferLeaf {
    param([string]$Folder,[string]$Name)
    if ([string]::IsNullOrWhiteSpace($Name) -or $Name -in '.','..' -or $Name -match '[/\\\r\n]' -or
        $Name.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0 -or
        ($IsWindows -and $Name -match '[. ]$|^(con|prn|aux|nul|com[1-9]|lpt[1-9])(\.|$)')) {
        throw 'Enter a single valid filename in this folder.'
    }
    Join-Path $Folder $Name
}

function Get-PFTransferStamp {
    param([string]$Path,[switch]$Optional)
    $parent = Split-Path $Path -Parent
    if (!$parent) { throw 'A filesystem root cannot be moved or replaced.' }
    for ($part=$parent; $part; $part=Split-Path $part -Parent) {
        $dir = Get-Item -LiteralPath $part -Force -ErrorAction Stop
        if (!$dir.PSIsContainer -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw 'Select a folder without links or junctions.'
        }
    }
    $folderId = Get-PFEntryIdentity $parent
    if ($Optional -and !(Test-Path -LiteralPath $Path -ErrorAction Stop)) { return @{Parent=$folderId; Exists=$false} }
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction Stop
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Cannot safely replace a link.' }
    $identity = Get-PFEntryIdentity $Path
    $digest = if (!$item.PSIsContainer) { (Get-FileHash -Algorithm SHA256 -LiteralPath $Path -ErrorAction Stop).Hash }
    if (!$item.PSIsContainer -and !$digest) { throw 'Cannot verify file contents.' }
    @{Exists=$true; Id=$identity; Parent=$folderId; Directory=$item.PSIsContainer; Hash=$digest
      Time=$item.LastWriteTimeUtc.Ticks; Attributes=$item.Attributes}
}

function Assert-PFTransferStamp {
    param([string]$Path,$Expected,[switch]$Relocated)
    $actual = Get-PFTransferStamp $Path -Optional
    foreach ($key in 'Exists','Id','Directory','Hash','Time','Attributes','Parent') {
        if ($Relocated -and $key -eq 'Parent') { continue }
        if ($actual[$key] -cne $Expected[$key]) { throw "File or folder changed. Review and retry: $Path" }
    }
}

# Move the source into private quarantine before deleting it. A late path swap
# must leave the unexpected file recoverable, even when restoration is blocked.
function Remove-PFTransferSource {
    param([string]$Path,$Original,[string]$Target,$Published)
    $dir=Join-Path (Split-Path $Path -Parent) ('.powerflow-transfer-'+[guid]::NewGuid().ToString('N'))
    $held=Join-Path $dir 'source'
    New-PFTransferDirectory $dir
    try {
        Publish-PFFile $Path $held
        Assert-PFTransferStamp $held $Original -Relocated
        Assert-PFTransferStamp $Target $Published
        [IO.File]::Delete($held)
    } catch {
        $reason=$_.Exception.Message
        if (Test-Path -LiteralPath $held) {
            try { Publish-PFFile $held $Path }
            catch { throw "Source cleanup stopped. Check the preserved file at $held" }
        }
        throw $reason
    } finally {
        try { [IO.Directory]::Delete($dir) }
        catch { Write-Warning "Review remaining source files in $dir" }
    }
}

function Invoke-PFFileTransfer {
    param([string]$Source,[string]$Target,$Original,$Destination,[switch]$Move,[switch]$Overwrite)
    $ErrorActionPreference='Stop'
    if ($Destination.Exists) {
        if (!$Overwrite) { throw 'The destination already exists. Choose another name.' }
        if ($Original.Id -ceq $Destination.Id) { throw 'Source and destination are the same file.' }
        if ($Original.Directory -or $Destination.Directory) { throw 'A directory cannot be overwritten. Choose another name.' }
    }
    Assert-PFTransferStamp $Source $Original
    Assert-PFTransferStamp $Target $Destination
    $sameVolume = $Original.Id.Split(':')[0] -eq $Destination.Parent.Split(':')[0]
    if ($Original.Directory) {
        if (!$Move -or !$sameVolume) { throw 'Only same-volume moves to an unused directory name are supported.' }
        Publish-PFFile $Source $Target
        Assert-PFTransferStamp $Target $Original -Relocated
        return
    }
    if ($Move -and $sameVolume -and !$Destination.Exists) {
        Publish-PFFile $Source $Target
        Assert-PFTransferStamp $Target $Original -Relocated
        return
    }

    $work = Join-Path (Split-Path $Target -Parent) ('.powerflow-transfer-' + [guid]::NewGuid().ToString('N'))
    $stage = Join-Path $work 'incoming'
    $backup = if ($Destination.Exists) { Join-Path $work 'previous' }
    $receipt = Join-Path $work 'recovery.json'
    $published = $false
    $complete = $false
    $phase = 'staging'
    New-PFTransferDirectory $work
    try {
        $record = @{Source=$Source;Destination=$Target;Move=[bool]$Move;SourceHash=$Original.Hash;PreviousHash=$Destination.Hash}
        [IO.File]::WriteAllText($receipt,($record | ConvertTo-Json -Compress))
        Copy-PFStage $Source $stage
        $incoming = Get-PFTransferStamp $stage
        if ($incoming.Hash -cne $Original.Hash) { throw 'The staged copy did not match the original.' }
        Assert-PFTransferStamp $Source $Original
        Assert-PFTransferStamp $Target $Destination
        $phase = 'publishing'
        Publish-PFFile $stage $Target $backup
        $published = $true
        if ($backup) { Assert-PFTransferStamp $backup $Destination -Relocated }
        $current = Get-PFTransferStamp $Target
        if ($current.Hash -cne $Original.Hash -or $current.Id -cne $incoming.Id) { throw 'Published file could not be verified.' }
        $phase = 'retiring source'
        if ($Move) {
            Assert-PFTransferStamp $Source $Original
            Assert-PFTransferStamp $Target $current
            Remove-PFTransferSource $Source $Original $Target $current
            if (Test-Path -LiteralPath $Source) { throw 'The source still exists.' }
        }
        $complete = $true
    } catch {
        $problem = $_.Exception.Message
        if ($published -and $phase -eq 'publishing' -and $backup -and [IO.File]::Exists($backup)) {
            try {
                Assert-PFTransferStamp $Target $incoming -Relocated
                Publish-PFFile $backup $Target $stage
                Assert-PFTransferStamp $Target $Destination -Relocated
                $published = $false
            } catch { $problem += ' Automatic restoration could not be verified.' }
        }
        if ($published -or ($backup -and [IO.File]::Exists($backup)) -or
            ($phase -eq 'publishing' -and ![IO.File]::Exists($stage))) {
            throw "Transfer incomplete while $phase. $problem Check both paths before retrying. Recovery files: $work"
        }
        throw $problem
    } finally {
        # Never sweep a directory, even our staging area. Preserve uncertain state for recovery.
        if ($complete -or (!$published -and (!$backup -or ![IO.File]::Exists($backup)) -and
            ($phase -eq 'staging' -or [IO.File]::Exists($stage)))) {
            try {
                if ($complete -and $backup) {
                    Assert-PFTransferStamp $backup $Destination -Relocated
                    [IO.File]::Delete($backup)
                }
                if ([IO.File]::Exists($stage)) {
                    if ($phase -ne 'staging') { Assert-PFTransferStamp $stage $incoming -Relocated }
                    [IO.File]::Delete($stage)
                }
                [IO.File]::Delete($receipt)
                [IO.Directory]::Delete($work)
            } catch { Write-Warning "Review remaining transfer files in $work" }
        }
    }
}
