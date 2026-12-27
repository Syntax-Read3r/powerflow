# Shared by the two filesystem adapters. The selected root is the boundary.
function Resolve-PFStorageDirectory {
    param([string]$Root,[string]$Relative,$Boundary)
    if (!$Relative.Trim() -or $Relative -match '^(?:/|[a-zA-Z]:|[^/]+::)' -or ($Boundary.Windows -and $Relative.StartsWith('\')) -or
        ($Boundary.Windows -and $Relative.Contains(':'))) { throw 'Use a relative folder below the selected volume.' }
    $separator=if ($Boundary.Windows) { '[/\\]' } else { '/' }
    $dir=Get-Item -LiteralPath $Root -Force -ErrorAction Stop
    if (!$dir.PSIsContainer -or $dir.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Unsafe root.' }
    $names=[Collections.Generic.List[string]]::new()
    foreach ($part in ($Relative -split $separator)) {
        if (!$part -or $part -eq '.') { continue }
        if ($part -eq '..' -or ($Boundary.Windows -and $part -match '[. ]$')) { throw 'Parent paths are outside this request.' }
        # Enumerate one level for actual spelling. No wildcard or provider expansion.
        $match=$null
        foreach ($child in $dir.EnumerateDirectories()) {
            if ($child.Name -ceq $part) { $match=$child; break }
            if ($Boundary.Windows -and $child.Name -ieq $part) { $match=$child }
        }
        if (!$match -or ($match.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $Boundary.Mounts.Contains($match.FullName)) {
            throw 'Folder unavailable or redirected.'
        }
        $dir=$match
        $names.Add($dir.Name)
    }
    if (!$names.Count) { throw 'Choose a folder below this volume.' }
    [pscustomobject]@{Path=$dir.FullName;Relative=$names -join '/'}
}

# Walk each subtree once. Use an explicit stack so depth is not tied to the
# PowerShell recursion limit. Never present an unreadable branch as empty.
function Measure-PFStorageTree {
    param([string]$Path,$Boundary)
    $pending=[Collections.Generic.Stack[IO.DirectoryInfo]]::new()
    $pending.Push([IO.DirectoryInfo]::new($Path))
    [long]$bytes=0
    $skipped=0
    while ($pending.Count) {
        $dir=$pending.Pop()
        try {
            $dir.Refresh()
            if (!$dir.Exists -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $Boundary.Mounts.Contains($dir.FullName)) {
                $skipped++; continue
            }
            foreach ($entry in $dir.EnumerateFileSystemInfos()) {
                if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { $skipped++; continue }
                if ($entry -is [IO.DirectoryInfo]) { $pending.Push($entry) }
                else { $bytes+=$entry.Length }
            }
        } catch { $skipped++ }
    }
    [pscustomobject]@{Bytes=$bytes;Skipped=$skipped;Complete=($skipped -eq 0)}
}
