# Root-only plan and attempt records. Never accept a caller-supplied path.
function Get-PmxZfsRecordRoot { '/var/lib/powerflow-zfs' }

function Get-PmxZfsDirectory {
    param([switch]$Create)
    if (!(Get-ProxmoxZfsContext).Root) { throw 'Plan records require local root.' }
    $root=Get-PmxZfsRecordRoot
    if ($Create) { [void][IO.Directory]::CreateDirectory($root,[IO.UnixFileMode]448) }
    $mode=(Invoke-PmxZfsProbe /usr/bin/stat @('-c','%u:%a:%F','--',$root)).Trim()
    if ($mode -cne '0:700:directory') { throw 'ZFS plan directory must be a private, root-owned directory.' }
    return $root
}

function Get-PmxZfsContentId {
    param([byte[]]$Bytes)
    return [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($Bytes)).ToLowerInvariant()
}

function Write-PmxZfsRecord {
    param([string]$Id,[string]$Kind,[byte[]]$Bytes)
    if ($Id -cnotmatch '\A[a-f0-9]{64}\z' -or $Kind -cnotin 'json','attempt','outcome') { throw 'Invalid record identity.' }
    $root=Get-PmxZfsDirectory -Create
    $options=[IO.FileStreamOptions]::new()
    $options.Mode='CreateNew'
    $options.Access='Write'
    $options.Share='None'
    $options.UnixCreateMode=[IO.UnixFileMode]384
    $file=[IO.FileStream]::new("$root/$Id.$Kind",$options)
    try { $file.Write($Bytes,0,$Bytes.Length); $file.Flush($true) }
    finally { $file.Dispose() }
    # Persist the directory entry too. A failed sync must never permit dispatch.
    $null=Invoke-PmxZfsProbe /usr/bin/sync @('-f',$root)
}

function Save-ProxmoxZfsPlan {
    param($Plan)
    $bytes=[Text.Encoding]::UTF8.GetBytes((ConvertTo-Json -InputObject $Plan -Depth 24 -Compress))
    $id=Get-PmxZfsContentId $bytes
    Write-PmxZfsRecord $id json $bytes
    return $id
}

function Read-ProxmoxZfsPlan {
    param([string]$Id)
    if ($Id -cnotmatch '\A[a-f0-9]{64}\z') { throw 'Invalid ZFS plan ID.' }
    try {
        $root=Get-PmxZfsDirectory
        $path="$root/$Id.json"
        $mode=(Invoke-PmxZfsProbe /usr/bin/stat @('-c','%u:%a:%h:%F','--',$path)).Trim()
        if ($mode -cne '0:600:1:regular file') { throw 'Invalid file.' }
        $bytes=[IO.File]::ReadAllBytes($path)
        if ((Get-PmxZfsContentId $bytes) -cne $Id) { throw 'Altered content.' }
        $plan=ConvertFrom-Json -InputObject ([Text.Encoding]::UTF8.GetString($bytes)) -Depth 24 -ErrorAction Stop
        if ($plan.Version -ne 1 -or $plan.Pairs -isnot [array] -or !$plan.Pairs.Count -or $plan.Expires-$plan.Created -ne 900) { throw 'Wrong format.' }
        $markers=@(Get-ChildItem -LiteralPath $root -Force -ErrorAction Stop | Where-Object Name -CIn "$Id.attempt","$Id.outcome")
        return [pscustomobject]@{ Plan=$plan; Attempted=($markers.Count -ne 0) }
    } catch { throw 'Plan missing, changed, unreadable or insecure on this node. Use the exact saved ID.' }
}

function Write-ProxmoxZfsEvent {
    param([string]$Id,[string]$Outcome)
    if ($Outcome -cnotin 'Attempted','Verified','Observed','Unverified') { throw 'Invalid ZFS event.' }
    $kind=if ($Outcome -ceq 'Attempted') { 'attempt' } else { 'outcome' }
    $bytes=[Text.Encoding]::UTF8.GetBytes("$([DateTimeOffset]::UtcNow.ToUnixTimeSeconds()) $Outcome")
    Write-PmxZfsRecord $Id $kind $bytes
}

function Enter-ProxmoxZfsLocks {
    param($Plan)
    $root=Get-PmxZfsDirectory
    if ($Plan.Before.Guid -cnotmatch '\A[1-9][0-9]{0,19}\z') { throw 'Invalid pool lock identity.' }
    $paths=@("$root/$($Plan.Before.Guid).lock")
    $identities=@(foreach ($pair in $Plan.Pairs) { $pair.Left.MajorMinor; $pair.Right.MajorMinor })
    foreach ($key in $identities | Sort-Object -Unique) {
        if ($key -cnotmatch '\A[0-9]+:[0-9]+\z') { throw 'Invalid disk lock identity.' }
        $paths+="/run/lock/powerflow-pmx-$($key.Replace(':','_')).lock"
    }
    $handles=@()
    try {
        foreach ($path in $paths) {
            $handles+=[IO.File]::Open($path,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
        }
        return [pscustomobject]@{ Handles=$handles }
    } catch {
        foreach ($handle in $handles) { $handle.Dispose() }
        throw 'Pool or disk lock unavailable. Another operation may be active.'
    }
}

function Exit-ProxmoxZfsLocks {
    param($Lock)
    foreach ($handle in $Lock.Handles) { $handle.Dispose() }
}
