# Synthetic topology only. Never resolve test disk names against a host.
. (Join-Path $PSScriptRoot 'test-helpers.ps1')
$repo=(Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
function Register-PFCommand {}
foreach ($file in 'shared','guest-catalog','id-catalog','resource-pool-catalog','zfs-model','zfs','help','command') {
    . (Join-Path $repo "components/proxmox/$file.ps1")
}
function Get-ZfsText { param([scriptblock]$RenderZfs) (& $RenderZfs 6>&1) -join [Environment]::NewLine }
function Copy-ZfsFixture { param($Data) ConvertFrom-Json -InputObject (ConvertTo-Json -InputObject $Data -Depth 20 -Compress) -NoEnumerate }
function New-ZfsFakeDisk {
    param([int]$Number)
    $wwn='0x{0:x16}' -f $Number
    [pscustomobject]@{
        Id="/dev/disk/by-id/wwn-$wwn"; Wwn=$wwn; Path="/dev/fake$Number"; Model='Lab fixture'; Serial="S-$Number"
        Size=1200243695616L; Logical=512; Physical=512; MajorMinor="8:$Number"; DiskSeq="$Number"; ReadOnly=$false
        Eligible=$true; Reasons=@(); Bay=$null
    }
}
function New-ZfsFakeMirror {
    param([int]$Index,$Left,$Right,[int]$Part)
    $leaves=@(foreach ($disk in $Left,$Right) {
        [pscustomobject]@{
            Type='disk'; Name=$disk.Id; Guid="90000$($disk.DiskSeq)"; State='ONLINE'; Read='0'; Write='0'; Checksum='0'
            Path="$($disk.Id)-part$Part"; Parent=$disk.Path; Wwn=$disk.Wwn; FileSystem='zfs_member'; Partition="$Part"
            PartUuid="00000000-0000-4000-8000-$($disk.DiskSeq.PadLeft(12,'0'))"
        }
    })
    [pscustomobject]@{ Type='mirror'; Guid="1000$Index"; Name="mirror-$Index"; State='ONLINE'; Ashift=12
        Read='0'; Write='0'; Checksum='0'; Leaves=$leaves }
}
function Reset-ZfsFixture {
    $script:pool=[pscustomobject]@{
        Name='labpool'; Guid='18014398509481931234'; State='ONLINE'; Node='lab-node'; BootPool=$true
        Machine=('a'*32); Boot='11111111-2222-3333-4444-555555555555'; Size=1800000000000L; Allocated=28668906700L
        Free=1771331093300L; DataErrors='0'; Read='0'; Write='0'; Checksum='0'; Issues=@(); Display=@()
        Scan='SCRUB FINISHED  2026-01-01 00:00:00Z  errors 0'
        Groups=@(0..2 | ForEach-Object { New-ZfsFakeMirror $_ (New-ZfsFakeDisk (20+2*$_)) (New-ZfsFakeDisk (21+2*$_)) 3 })
    }
    $script:media=@(1..10 | ForEach-Object { New-ZfsFakeDisk $_ })
    $script:pairs=@(0..4 | ForEach-Object { [pscustomobject]@{Left=$media[$_];Right=$media[$_+5]} })
    $script:before=Copy-ZfsFixture $script:pool
    $script:after=Copy-ZfsFixture $script:pool
    $script:after.Groups+=@(0..4 | ForEach-Object { New-ZfsFakeMirror ($_+3) $pairs[$_].Left $pairs[$_].Right 1 })
    $script:after.Size=7762552092099L
    $script:after.Free=$script:after.Size-$script:after.Allocated
    $script:preview=@("would update 'labpool' to the following configuration:",'',"`tlabpool")
    foreach ($group in $before.Groups) {
        $script:preview+=@("`t  $($group.Name)","`t    $($group.Leaves[0].Name)","`t    $($group.Leaves[1].Name)")
    }
    foreach ($pair in $pairs) {
        $script:preview+=@("`t  mirror","`t    $($pair.Left.Id)","`t    $($pair.Right.Id)")
    }
    $script:preview=$script:preview -join [Environment]::NewLine
    $script:answers=[Collections.Generic.Queue[string]]::new()
    $script:previews=@(); $script:adds=@(); $script:events=@()
    $script:record=$null; $script:locks=0; $script:reads=0; $script:scans=0
    $script:id='a'*64
    $script:interactive=$true; $script:rootUser=$true; $script:enabled=$false
    $script:onLock={}; $script:commit={ $script:pool=Copy-ZfsFixture $script:after; [pscustomobject]@{Success=$true} }
}
function Set-ZfsAnswers { param([string[]]$Values) foreach ($value in $Values) { $script:answers.Enqueue($value) } }
function Read-Host { param($Prompt) if (!$script:answers.Count) { throw "Unexpected prompt $Prompt" }; $script:answers.Dequeue() }
function Test-PmxZfsTerminal { $script:interactive }
function Get-ProxmoxZfsContext { [pscustomobject]@{Root=$script:rootUser} }
function Get-ProxmoxZfsSnapshot { param($Pool) $script:reads++; Copy-ZfsFixture $script:pool }
function Sync-ProxmoxZfsDevices {}
function Get-ProxmoxZfsCandidates { param($Snapshot) $script:scans++; $script:media }
function Invoke-ProxmoxZfsPreview { param($Tokens) $script:previews+=,($Tokens -join ' '); $script:preview }
function Save-ProxmoxZfsPlan {
    param($Plan)
    $script:record=[pscustomobject]@{Plan=(Copy-ZfsFixture $Plan);Attempted=$false}
    $script:id
}
function Read-ProxmoxZfsPlan { param($Id) if (!$script:record -or $Id -cne $script:id) { throw 'Missing plan' }; Copy-ZfsFixture $script:record }
function Test-ProxmoxZfsApplyEnabled { $script:enabled }
function Enter-ProxmoxZfsLocks { param($Plan) $script:locks++; & $script:onLock; [pscustomobject]@{Held=$true} }
function Exit-ProxmoxZfsLocks { param($Lock) $script:locks-- }
function Write-ProxmoxZfsEvent {
    param($Id,$Outcome)
    if ($Outcome -eq 'Attempted') {
        if ($script:record.Attempted) { throw 'Repeat attempt' }
        $script:record.Attempted=$true
    }
    $script:events+=$Outcome
}
function Invoke-ProxmoxZfsAdd {
    param($Tokens)
    if (!$script:enabled -or !$script:record.Attempted -or $script:locks -ne 1) { throw 'Missing dispatch protection' }
    $script:adds+=,($Tokens -join ' ')
    & $script:commit
}
function New-ZfsSavedFixture {
    Reset-ZfsFixture
    Set-ZfsAnswers @('1','6','2','7','3','8','4','9','5','10','','y')
    $text=Get-ZfsText {pmx zfs plan labpool}
    Assert-PmxTest ($script:record -and $text -match 'Saved plan' -and $script:previews.Count -eq 1 -and !$script:adds.Count) "Planning failed $text"
    return $text
}
Reset-ZfsFixture
