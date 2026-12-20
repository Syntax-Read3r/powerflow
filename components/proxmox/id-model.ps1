# Domain: Proxmox | File: id-model.ps1
# Purpose: Validate complete register snapshots and commit reviewed revisions under one local lock.
# Functions: Test-PmxIdLabel, Test-PmxIdProject, Get-PmxIdProjects, ConvertFrom-PmxRegister, Get-PmxIdRegisters, Save-PmxIdRegister
# Depends: shared.ps1, resource-pool-catalog.ps1, proxmox-register adapter

function Test-PmxIdLabel {
    param($Value)
    return $Value -is [string] -and $Value -cmatch '\A[\p{L}\p{Nd}][\p{L}\p{Nd} ._-]{0,95}\z' -and
        $Value -notmatch '[ .]$|\.\.'
}

function Test-PmxIdProject {
    param($Value)
    if ($Value -isnot [string] -or $Value.Length -gt 256 -or $Value -match '^\d+(?:[-. ]|$)|^\d.*-\d+$' -or
        $Value -in 'help','next','add','edit','remove','export','import') { return $false }
    foreach ($piece in $Value.Split('/')) { if (!(Test-PmxIdLabel $piece)) { return $false } }
    return $true
}

function Get-PmxIdProjects {
    param($Data)
    $names=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($item in $Data.ranges+$Data.entries) {
        foreach ($path in $item.project,$item.parent) {
            while ($path) {
                [void]$names.Add($path)
                if (!$path.Contains('/')) { break }
                $path=$path.Substring(0,$path.LastIndexOf('/'))
            }
        }
    }
    $names | Sort-Object
}

function Get-PmxIdFailure {
    param($Failure)
    if ($Failure.Exception.Message.StartsWith('Register: ')) { return $Failure.Exception.Message.Substring(10) }
    'Cannot access the private register or backup. Check permissions, file format and other editors.'
}

function Write-PmxIdFailure { param($Failure) Write-Host (Get-PmxIdFailure $Failure) -ForegroundColor Yellow }

function Read-PmxIdElement {
    param($Element)
    # Do not coerce date-like text, flatten singleton arrays or accept duplicate JSON keys.
    switch ($Element.ValueKind.ToString()) {
        Object {
            $obj=[ordered]@{}
            foreach ($field in $Element.EnumerateObject()) {
                if ($obj.Contains($field.Name)) { throw 'Register: Duplicate JSON field.' }
                $obj[$field.Name]=Read-PmxIdElement $field.Value
            }
            return $obj
        }
        Array { return ,@(foreach ($child in $Element.EnumerateArray()) { Read-PmxIdElement $child }) }
        Number { return $Element.GetInt64() }
        True { return $true }
        False { return $false }
        String { return $Element.GetString() }
        Null { return $null }
        default { throw 'Register: Invalid value.' }
    }
}

function Assert-PmxIdFields {
    param($Item,[string]$Required,[string]$Optional)
    if ($Item -isnot [Collections.IDictionary]) { throw 'Register: Expected an object.' }
    $allowed=($Required+' '+$Optional).Split(' ')
    foreach ($key in $Required.Split(' ')) {
        if (!$Item.Contains($key) -or ($null -eq $Item[$key] -and $key -ne 'targetBinding')) { throw "Register: Missing $key." }
    }
    foreach ($key in $Item.Keys) {
        if (!$key -or $key -cnotin $allowed) { throw 'Register: Unexpected field.' }
        $v=$Item[$key]
        if ($key -in 'ranges','entries','targetBinding','hold') { continue }
        if ($key -in 'revision','schemaVersion','first','last','vmid','sourceId') {
            if (($v -isnot [int] -and $v -isnot [long]) -or ($key -notin 'revision','schemaVersion' -and !(Test-PmxVmId $v))) {
                throw "Register: Invalid number for $key."
            }
            continue
        }
        if ($key -eq 'temporary') {
            if ($v -isnot [bool]) { throw 'Register: Invalid temporary flag.' }
            continue
        }
        if ($v -isnot [string] -or !$v.Trim() -or $v.Length -gt 512 -or $v -cne (ConvertTo-PmxDisplayText $v) -or
            $v -match '[\p{Cc}\p{Cf}]|://|BEGIN .*PRIVATE KEY|(?:password|token|secret|pwd)\s*[:=]|PVEAPIToken|ssh-(?:rsa|ed25519)\s|\S+@\S+:\d+') {
            throw "Register: Invalid $key. Use plain text without credentials or connection details."
        }
        if ($key -in 'project','parent' -and !(Test-PmxIdProject $v)) { throw 'Register: Use a project name or full group/project path.' }
        if ($key -eq 'intendedPool' -and !(Test-PmxPoolId $v)) { throw 'Register: Invalid intended pool.' }
        if ($key -eq 'reviewDate') {
            $date=[datetime]::MinValue
            if (![datetime]::TryParseExact($v,'yyyy-MM-dd',[cultureinfo]::InvariantCulture,'None',[ref]$date)) {
                throw 'Register: Use a real review date in YYYY-MM-DD format.'
            }
        }
    }
}

function Assert-PmxIdRegister {
    param($Data)
    Assert-PmxIdFields $Data 'schemaVersion revision registerId displayName targetBinding ranges entries'
    $guid=[guid]::Empty
    if ($Data.schemaVersion -ne 1 -or $Data.revision -lt 1 -or $Data.revision -ge [long]::MaxValue -or
        ![guid]::TryParseExact($Data.registerId,'D',[ref]$guid) -or $guid.ToString() -cne $Data.registerId -or
        !(Test-PmxIdLabel $Data.displayName) -or $Data.ranges -isnot [array] -or $Data.entries -isnot [array]) {
        throw 'Register: Invalid register identity, revision or unsupported schema.'
    }
    if ($null -ne $Data.targetBinding) {
        Assert-PmxIdFields $Data.targetBinding 'targetHash clusterHash'
        foreach ($hash in $Data.targetBinding.Values) {
            if ($hash -cnotmatch '\A[0-9a-f]{64}\z') { throw 'Register: Invalid target identity.' }
        }
    }
    $end=0
    foreach ($r in $Data.ranges | Sort-Object { $_.first }) {
        Assert-PmxIdFields $r 'first last project use' 'parent intendedPool'
        if ($r.first -gt $r.last -or $r.first -le $end) { throw 'Register: Reversed or overlapping ranges.' }
        if ($r.use -cnotin 'active','reserved','temporary') { throw 'Register: Invalid range use.' }
        $end=$r.last
    }
    $ids=@{}
    $moves=@{}
    foreach ($e in $Data.entries) {
        if ($null -eq $e.name) { Assert-PmxIdFields $e 'vmid hold' }
        else {
            Assert-PmxIdFields $e 'vmid name kind state' 'purpose project expectedNode intendedPool sourceId temporary owner reviewDate hold'
            if (!(Test-PmxGuestName $e.name) -or $e.kind -cnotin 'vm','container','template' -or
                $e.state -cnotin 'planned','assigned' -or ($e.expectedNode -and !(Test-PmxIdLabel $e.expectedNode)) -or
                ($e.temporary -and (!$e.owner -or !$e.reviewDate))) { throw 'Register: Invalid guest, state or temporary owner and date.' }
        }
        if ($e.Contains('hold')) { Assert-PmxIdFields $e.hold 'reason' 'reviewDate' }
        if ($ids.ContainsKey("$($e.vmid)")) { throw 'Register: Duplicate VMID.' }
        $ids["$($e.vmid)"]=$true
        if ($e.sourceId) {
            if ($moves.ContainsKey("$($e.sourceId)")) { throw 'Register: That source already has a planned move.' }
            $moves["$($e.sourceId)"]="$($e.vmid)"
        }
    }
    $done=@{}
    foreach ($id in $moves.Keys) {
        $seen=@{}
        while ($moves[$id] -and !$done[$id]) {
            if ($seen[$id]) { throw 'Register: A move cannot link to itself or form a cycle.' }
            $seen[$id]=$true
            $id=$moves[$id]
        }
        foreach ($step in $seen.Keys) { $done[$step]=$true }
    }
}

function ConvertFrom-PmxRegister {
    param([string]$Text)
    $document=[Text.Json.JsonDocument]::Parse($Text,[Text.Json.JsonDocumentOptions]@{MaxDepth=8})
    try { $data=Read-PmxIdElement $document.RootElement } finally { $document.Dispose() }
    Assert-PmxIdRegister $data
    $data
}

function Get-PmxIdRegisters {
    $root=Get-PmxRegisterRoot
    if (![IO.Directory]::Exists($root)) { return }
    $names=@{}
    foreach ($path in [IO.Directory]::EnumerateFiles($root,'*.json')) {
        $raw=Read-PmxPrivateFile $path
        $data=ConvertFrom-PmxRegister $raw
        if ([IO.Path]::GetFileNameWithoutExtension($path) -cne $data.registerId -or $names.ContainsKey($data.displayName)) {
            throw 'Register: Conflicting register names or identities. Check the private files.'
        }
        $names[$data.displayName]=$true
        [pscustomobject]@{Data=$data;Raw=$raw}
    }
}

function Save-PmxIdRegister {
    param($Data,$Previous)
    $Data.revision=if ($Previous) { $Previous.Data.revision+1 } else { 1 }
    Assert-PmxIdRegister $Data
    $raw=ConvertTo-Json -InputObject $Data -Depth 10
    $root=Get-PmxRegisterRoot -Create
    $path=Join-Path $root ($Data.registerId+'.json')
    $lockPath=Join-Path $root '.edit.lock'
    Assert-PmxLiteralPath $lockPath
    $lock=[IO.File]::Open($lockPath,'OpenOrCreate','ReadWrite','None')
    try {
        $matchesNow=@(Get-PmxIdRegisters | Where-Object {
            $_.Data.displayName -eq $Data.displayName -or $_.Data.registerId -eq $Data.registerId
        })
        if (($Previous -and ($matchesNow.Count -ne 1 -or $matchesNow[0].Raw -cne $Previous.Raw -or
                $Data.registerId -cne $Previous.Data.registerId -or $Data.displayName -cne $Previous.Data.displayName)) -or
            (!$Previous -and $matchesNow.Count)) { throw 'Register: Changed since review. Reopen and try again.' }
        Write-PmxPrivateFile $path $raw -Replace:([bool]$Previous)
    } finally { $lock.Dispose() }
    [pscustomobject]@{Data=$Data;Raw=$raw}
}
