param([string]$EvidencePath)
. (Join-Path $PSScriptRoot 'id-fixture.ps1')
try {
    $out=$script:EvidencePath
    $script:EvidencePath=''
    $status='pvesh get /cluster/status --output-format json'
    $cluster='[{"type":"cluster","cluster-id":"example-cluster-1","quorate":1,"nodes":2},{"type":"node","local":1,"online":1,"name":"lab-a"},{"type":"node","online":1,"name":"lab-b"}]'
    $replyOverrides[$status]=$cluster
    Invoke-IdDialog { pmx id add 200-212 Web/Demo --register Lab } @('y','example-cluster-1','y','','','Web/Demo','y','n')
    Invoke-IdDialog { pmx id add 201 example-api } @('container','assigned','','','lab-a','Web/Demo','','','y','n')
    Invoke-IdDialog { pmx id add 206 planned } @('','','','','','','208','','y','n')
    Invoke-IdDialog { pmx id add } @('3','209','Backup','','y','n')
    Assert-PmxTest (!$calls.Count) 'Add contacted Proxmox'
    $raw=(Get-PmxIdRegisters).Raw
    Assert-PmxTest ($raw -notmatch 'example-cluster-1|fixture|private.invalid') 'Connection details persisted'
    $live=pmx id Web/Demo --live --json | ConvertFrom-Json
    $script:EvidencePath=$out
    Save-IdCapture 'pmx id 201 --live' (Get-PoolText { pmx id 201 --live })
    $script:EvidencePath=''
    Assert-PmxTest ($live.coverage -eq 'complete' -and $live.target -eq 'fixture' -and $live.checkedAt -and
        $live.rows[0].observed.template -and $live.rows[1].observed.status -eq 'stopped' -and
        $live.rows[1].saved.name -eq 'example-api' -and $live.rows[1].observed.name -eq 'demo-lab') "Incomplete live view $($live.message)"
    Assert-PmxEqual @('name','kind','node','pool') $live.rows[1].differences 'Expected differences'
    Assert-PmxTest ($live.rows[6].liveCheck -eq 'Not seen' -and $live.rows[7].liveCheck -eq 'Found in Proxmox only' -and
        $live.rows[7].observed.type -eq 'lxc') 'Live-only or missing guest'
    $sample.vmList+=@([pscustomobject]@{vmid=190;node='lab-a';pool='Web/Demo';type='qemu';name='legacy';status='running';template=0})
    Assert-PmxTest ((pmx id Web --live -j | ConvertFrom-Json).rows[0].vmid -eq 190) 'No legacy pool member'
    Assert-PmxEqual $raw (Get-PmxIdRegisters).Raw 'Live read changed plan'
    Write-PmxTestPass 'R06 live mismatch, container, template, stopped, live-only, legacy, local-only and private identity'

    $prefix='pvesh get /cluster/nextid --vmid'
    $replyOverrides["$prefix 210 --output-format json"]=@{code=1;error='vmid: guest ID 210 is already in use'}
    $replyOverrides["$prefix 211 --output-format json"]='211'
    $choice=pmx id next Web -j | ConvertFrom-Json
    Assert-PmxTest ($choice.candidate -eq 211 -and $choice.message -match 'No reservation made' -and
        ($calls -like "$prefix*").Count -eq 2) "Missing targeted check $($choice.message)"
    Assert-PmxEqual $raw (Get-PmxIdRegisters).Raw 'Suggestion mutated register'
    $stale=@{Watch=@{Elapsed=@{TotalSeconds=31}};Model=@{Guests=@()}}
    $before=$calls.Count
    Assert-IdFailure { Find-PmxIdCandidate (Get-PmxIdRegisters) @{first=100;last=999999999} $stale @{coverage='complete'} }
    Assert-PmxTest ($before -eq $calls.Count) 'Expired snapshot allowed a candidate probe'
    $replyOverrides["$prefix 210 --output-format json"]='999'
    Assert-PmxTest (!(pmx id next Web -j | ConvertFrom-Json).candidate) 'Wrong targeted answer'
    $replyOverrides["$prefix 210 --output-format json"]=@{code=1;error='permission denied'}
    Assert-PmxTest (!(pmx id next Web -j | ConvertFrom-Json).candidate) 'Unconfirmed collision'
    $calls.Clear()
    foreach ($bad in '[]',$cluster.Replace('cluster-1','cluster-2'),$cluster.Replace('"online":1','"online":0'),$cluster.Replace('"quorate":1','"quorate":0')) {
        $replyOverrides[$status]=$bad
        $view=pmx id 201 --live -j | ConvertFrom-Json
        Assert-PmxTest ($view.rows[0].saved.name -eq 'example-api' -and $view.rows[0].liveCheck -eq 'Unknown' -and !$view.rows[0].observed -and
            !(pmx id next Web -j | ConvertFrom-Json).candidate) 'Joined missing, stale or wrong cluster'
    }
    $replyOverrides[$status]=$cluster
    $count=$calls.Count
    $connection.Label='other'
    Assert-PmxTest (!(pmx id next Web -j | ConvertFrom-Json).candidate -and $calls.Count -eq $count) 'Contacted wrong environment'
    $connection.Label='fixture'
    $replyOverrides['pvesh get /pools --output-format json']=@{code=1;error='permission denied'}
    $partial=pmx id 206 --live -j | ConvertFrom-Json
    Assert-PmxTest ($partial.coverage -eq 'partial' -and $partial.rows[0].liveCheck -eq 'Unknown' -and
        !(pmx id next Web -j | ConvertFrom-Json).candidate -and !($calls -like "$prefix*")) 'Partial inventory implied availability'
    $replyOverrides.Remove('pvesh get /pools --output-format json')
    Invoke-IdDialog { pmx id add 100-199 Future } @('reserved','','','y','n')
    Assert-PmxTest ((pmx id next Future -j | ConvertFrom-Json).result -eq 'inactive') 'Suggested reserved ID'
    Invoke-IdDialog { pmx id add 300-300 Web/Other } @('','','','y','n')
    $ambiguous=pmx id next Web -j | ConvertFrom-Json
    Assert-PmxTest ($ambiguous.result -eq 'ambiguous' -and $ambiguous.choices.Count -eq 2) 'JSON selection'
    $replyOverrides["$prefix 300 --output-format json"]='300'
    Invoke-IdDialog { pmx id next Web } @('2') '300\s+Unused'
    Invoke-IdDialog { pmx id add 300 booked } @('','','','','','','','','y','n')
    Assert-PmxTest ((pmx id next Other -j | ConvertFrom-Json).result -eq 'exhausted') 'Exhausted range'
    Invoke-IdDialog { pmx id add 201 elsewhere --register Other } @('n','','','','','','','','','y','n')
    $selected=pmx id 201 --register Other --live -j | ConvertFrom-Json
    Assert-PmxTest ($selected.rows[0].saved.name -eq 'elsewhere' -and !$selected.rows[0].observed -and
        (pmx id 201 --register Lab -j | ConvertFrom-Json).rows[0].saved.name -eq 'example-api' -and
        (pmx id -j | ConvertFrom-Json).result -eq 'ambiguous') 'Cross-register leak'
    $path=Join-Path $sandbox 'one.json'
    Invoke-IdDialog { pmx id export $path --register Lab } @('y') 'backup saved'
    Invoke-IdDialog { pmx id import $path --register Other } @() 'does not match'
    Assert-PmxTest (!$writes.Count -and !($calls | Where-Object { $_ -notmatch '^pvesh get ' })) 'Proxmox mutation'
    Write-PmxTestPass 'R07-R10 wrong target, stale and partial results, allocation races, ambiguity, exhaustion, isolation and zero Proxmox writes'
} finally { Remove-IdFixture }
