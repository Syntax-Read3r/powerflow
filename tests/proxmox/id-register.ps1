param([string]$EvidencePath)
. (Join-Path $PSScriptRoot 'id-fixture.ps1')
try {
    $script:forbid=$true
    $empty=Get-PoolText { pmx id }
    Save-IdCapture 'pmx id' $empty
    Assert-PmxTest ($empty -match 'pmx id add' -and !(Test-Path (Get-PmxRegisterRoot))) 'Empty install created private files'
    foreach ($query in @(@('4101'),@('Web'),@('4100-4199'),@('--register','Unknown'))) {
        $view=pmx id @query --json | ConvertFrom-Json
        Assert-PmxTest ($view.result -eq 'empty' -and $view.rows -is [array] -and !$view.rows.Count) 'Empty read'
    }
    Invoke-IdDialog { pmx id add } @('1','Discard','n','Q') 'Cancelled'
    Assert-PmxTest (!(Test-Path (Get-PmxRegisterRoot))) 'Cancel created a register'
    Invoke-IdDialog { pmx id add } @('1','Example lab','n','Web/Example','4100','4199','','Web','Web/Example','y','y',
        '2','n','4101','example-api','','assigned','API','','','','','n','y','y',
        '2','n','4102','example-worker','','','Background jobs','','','','','n','y','n') 'revision 3'
    $one=pmx id --json | ConvertFrom-Json
    Save-IdCapture 'pmx id Web/Example' (Get-PoolText { pmx id Web/Example })
    Assert-PmxTest ($one.ranges -is [array] -and $one.ranges[0].counts.total -eq 100 -and $one.ranges[0].counts.unrecorded -eq 98) 'Range counts'
    foreach ($id in 4100,4199,4200) {
        $view=pmx id $id -j | ConvertFrom-Json
        Assert-PmxTest ($view.rows -is [array] -and $view.rows.Count -eq 1 -and $view.ranges.Count -eq [int]($id -lt 4200)) 'Inclusive endpoints'
    }
    foreach ($query in 'Web','Example','Web/Example','4100-4199') {
        $view=pmx id $query -j | ConvertFrom-Json
        Assert-PmxEqual @(4101,4102) $view.rows.vmid 'Project matches'
        Assert-PmxEqual @(4100,4103) $view.ranges[0].counts.gaps.first 'Sparse gaps'
    }
    $suggestions=(TabExpansion2 'pmx id Web/' 11).CompletionMatches.CompletionText
    Assert-PmxTest ('Web/Example' -in $suggestions -and 'edit' -in (TabExpansion2 'pmx id ed' 9).CompletionMatches.CompletionText) 'Saved project or action completion'
    Assert-PmxTest (!$calls.Count -and !$sessions) 'Offline use resolved a target'
    Write-PmxTestPass 'R01-R03 empty, cancel, guided addition, reload, endpoints, groups and completion'

    $script:EvidencePath=''
    foreach ($bad in '099','99','1000000000','999-100','4100-','4x-2','-4101','4100-4199-4200','4100..4199','4100-a','--live --live','-t -j','add 4100','edit Web','remove 100 101','next','--register','import file --json','--register ../file') {
        Assert-PmxTest (!(ConvertFrom-PmxIdArguments $bad.Split(' '))) "Accepted $bad"
    }
    foreach ($selector in '','4101','Web','4100-4199') {
        foreach ($bits in 0..7) {
            $argv=@(if ($selector) { $selector }; if ($bits -band 1) { '--live' }; if ($bits -band 2) { '--json' }; if ($bits -band 4) { '--register'; 'Example lab' })
            Assert-PmxTest ((ConvertFrom-PmxIdArguments $argv).Action -eq 'read') 'Rejected valid option combination'
        }
    }
    Invoke-IdDialog { pmx id add 4199-4200 Group } @('n','','','') 'overlapping'
    Invoke-IdDialog { pmx id add 4101 duplicate } @('n') 'Duplicate'
    Invoke-IdDialog { pmx id add 4200-4299 Other/Example } @('n','reserved','','','y','n')
    $ambiguous=pmx id Example -j | ConvertFrom-Json
    Assert-PmxEqual @('Other/Example','Web/Example') $ambiguous.choices 'Ambiguity'
    Invoke-IdDialog { pmx id add 100-100 Web/add } @('n','','','','y','n')
    Invoke-IdDialog { pmx id add 4300-999999999 Future } @('n','reserved','','','y','n')
    Assert-PmxTest ((pmx id 100-999999999 -j | ConvertFrom-Json).interval.total -eq 999999900) 'Maximum interval'
    Write-PmxTestPass 'R03-R04, R12 valid options, invalid operands, bounds, overlap and action-like projects'

    Invoke-IdDialog { pmx id add 3901 old-api } @('n','','assigned','','Web/Example','','','','','y','n')
    Invoke-IdDialog { pmx id add 4103 new-api } @('n','','assigned','','','','Other','3901','y','Team','2027-01-01','y','n') 'Different pool'
    Invoke-IdDialog { pmx id add } @('3','n','4101','Retained backup','2020-01-01','y','n')
    Invoke-IdDialog { pmx id edit 4101 } @('n','n','','','','','','','','','','y')
    $held=pmx id Web/Example -j | ConvertFrom-Json
    Assert-PmxTest ($held.ranges[0].counts.held -eq 1 -and !$held.ranges[0].counts.assigned -and $held.rows[0].moveTo -eq 4103 -and
        $held.rows[-1].saved.state -eq 'planned' -and $held.rows[-1].saved.owner -eq 'Team') 'Holds or moves double counted'
    Invoke-IdDialog { pmx id remove 4101 } @() 'release'
    Invoke-IdDialog { pmx id edit 4100-4199 } @('n','','4102','','','','','y') 'Affected IDs  4101, 4102, 4103'
    $backup=Join-Path $sandbox 'Example lab.json'
    Invoke-IdDialog { pmx id export $backup } @('y') 'backup saved'
    Invoke-IdDialog { pmx id export $backup } @() 'exists'
    Invoke-IdDialog { pmx id remove 4102-4199 } @('y')
    Assert-PmxEqual @(3901,4103) (pmx id 3901 -j | ConvertFrom-Json).rows.vmid 'Source or destination lost'
    Invoke-IdDialog { pmx id import $backup } @('n') 'Cancelled'
    Assert-PmxTest (!(pmx id 4103 -j | ConvertFrom-Json).ranges.Count) 'Cancelled restore changed data'
    Invoke-IdDialog { pmx id import $backup } @('y') 'Restored'
    Assert-PmxTest ((pmx id 4103 -j | ConvertFrom-Json).ranges.Count -eq 1) 'Restore failed'
    Invoke-IdDialog { pmx id remove 4102 } @('n') 'Cancelled'
    Invoke-IdDialog { pmx id remove 4102 } @('y')
    Invoke-IdDialog { pmx id edit 4101 } @('n','y','','','','','','','','','','y')
    Assert-PmxTest ((pmx id 4101 -j | ConvertFrom-Json).rows[0].localUse -eq 'assigned') 'Hold release'
    Write-PmxTestPass 'R05 holds and migration exceptions survive range changes, deletion and restore'

    $prev=Get-PmxIdRegisters
    $copy=ConvertFrom-PmxRegister $prev.Raw
    ($copy.entries | Where-Object { $_.vmid -eq 3901 }).sourceId=4103
    Assert-IdFailure { Assert-PmxIdRegister $copy }
    $copy=ConvertFrom-PmxRegister $prev.Raw
    $copy.entries[0].purpose="unsafe$([char]27)[31m"
    Assert-IdFailure { Assert-PmxIdRegister $copy }
    $copy=ConvertFrom-PmxRegister $prev.Raw
    $copy.entries[0].purpose='$(throw "executed")'
    Assert-PmxIdRegister $copy
    Assert-PmxTest ((Get-PoolText { Show-PmxIdPreview 'Preview' $copy }).Contains('$(throw "executed")')) 'Free text evaluated'
    Assert-PmxTest ((pmx id add 4105 sample --json | ConvertFrom-Json).result -eq 'invalid') 'Unsupported change switch accepted'
    $path=Join-Path (Get-PmxRegisterRoot) ($prev.Data.registerId+'.json')
    if ($IsWindows) {
        Assert-PmxTest ((Get-Acl -LiteralPath $backup).AreAccessRulesProtected -and (Get-Acl -LiteralPath $path).Access.Count -eq 1) 'Windows private ACL'
    } else {
        Assert-PmxTest ([int][IO.File]::GetUnixFileMode($backup) -eq 384 -and [int][IO.File]::GetUnixFileMode((Get-PmxRegisterRoot)) -eq 448) 'Unix private modes'
    }
    foreach ($bad in '../bad.json','./../bad.json','./bad*.json',$path) { Assert-IdFailure { Resolve-PmxBackupPath $bad } }
    $corrupt=Join-Path $sandbox 'broken.json'
    foreach ($bad in '{', '[]', '{"schemaVersion":1,"schemaVersion":1}', ($prev.Raw.Replace('"schemaVersion": 1','"schemaVersion": 2')),
        ($prev.Raw.Replace('"planned"','"invalid"')), ($prev.Raw.Replace('"sourceId": 3901','"sourceId": 4103')),
        ($prev.Raw.Replace('"sourceId": 3901','"sourceId": "3901"')), ($prev.Raw.Replace('Background jobs','token=unsafe').Replace('"API"','"token=unsafe"'))) {
        [IO.File]::WriteAllText($corrupt,$bad)
        Assert-IdFailure { ConvertFrom-PmxRegister $bad }
        Assert-PmxTest ((Get-PoolText { pmx id import $corrupt }) -notmatch 'Proposed replacement') 'Invalid import preview'
    }
    $lock=[IO.File]::Open((Join-Path (Get-PmxRegisterRoot) '.edit.lock'),'Open','ReadWrite','None')
    try { Assert-IdFailure { Save-PmxIdRegister (ConvertFrom-PmxRegister $prev.Raw) $prev } } finally { $lock.Dispose() }
    & {
        function Write-PmxPrivateFile { throw 'Interrupted' }
        Assert-IdFailure { Save-PmxIdRegister (ConvertFrom-PmxRegister $prev.Raw) $prev }
    }
    Assert-PmxEqual $prev.Raw ([IO.File]::ReadAllText($path)) 'Failed write changed the register'
    $newer=Save-PmxIdRegister (ConvertFrom-PmxRegister $prev.Raw) $prev
    Assert-IdFailure { Save-PmxIdRegister (ConvertFrom-PmxRegister $prev.Raw) $prev }
    Assert-PmxEqual $prev.Raw ([IO.File]::ReadAllText("$path.bak")) 'Last-good backup'
    [IO.File]::WriteAllText($path,'broken')
    Assert-PmxTest ((pmx id -j | ConvertFrom-Json).result -eq 'error' -and [IO.File]::ReadAllText($path) -ceq 'broken') 'Corruption lost'
    Assert-PmxTest (!$calls.Count -and !$writes.Count -and !$sessions) 'Offline tests contacted Proxmox'
    Write-PmxTestPass 'R09-R10 private permissions, locking, concurrent revisions, interrupted writes, corrupt files and invalid imports'
} finally { Remove-IdFixture }
