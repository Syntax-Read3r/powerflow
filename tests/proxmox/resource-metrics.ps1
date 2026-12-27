. "$PSScriptRoot/resource-pool-fixture.ps1"
function Invoke-ProxmoxManagementChange { throw 'No change allowed' }
function Test-ProxmoxSupport { $true }
function Show-PmxPools { 'physical' }
function Show-PmxManagedStorage { 'images' }
Assert-PmxTest ((pmx -s) -eq 'physical' -and (pmx storage list) -eq 'images') 'storage selectors'
$script:forbid=$true
foreach ($bad in '-tt','-tsx','-tss','-ts --storage','-st','-s -t','-t -t','-m','-tC','-t -CM','-t -j -t','tree -ms -s','tree --cpu --cpu','tree -mc storage','pool mv 205 into Web') {
    $parts=$bad.Split(' ')
    Assert-PmxTest ((Get-PoolText {pmx @parts}) -match 'Usage|Unknown|Invalid') "Invalid $bad"
}
Reset-PoolFixture
function Test-PlainTreeDocument([string]$Text) {
    $Text -notmatch '\x1b' -and $Text.TrimStart().StartsWith('{') -and $Text.TrimEnd().EndsWith('}')
}
$plain=pmx tree -j
Assert-PmxTest ((Test-PlainTreeDocument $plain) -and !(Test-PlainTreeDocument ("`e[32m"+$plain))) 'Plain tree document boundary'
Assert-PmxEqual $plain (pmx -t -j) 'plain JSON bytes'
Assert-PmxTest ($script:calls.Count -eq 6) 'plain query budget'
$script:counts=@{}
function Invoke-ProxmoxMetricBatch {
    param($Connection,$Requests,$Clock)
    $results=@{}
    foreach ($request in $Requests) {
        $script:counts[$request.Operation]++
        if ($request.Operation -eq 'vm-fsinfo' -and $request.Parameters.Vmid -eq $script:omitReading) {
            $results[$request.Key]=@{Success=$false}
            continue
        }
        $vm=$script:sample.vmList | Where-Object vmid -eq $request.Parameters.Vmid
        $data=switch ($request.Operation) {
            'node-status' { @{cpu=0.125;cpuinfo=@{cpus=16};memory=@{used=8GB;total=32GB}} }
            'node-zfs' { @(@{name='tank';size=1TB;alloc=1GB},@{name='tank';size=1TB;alloc=1GB}) }
            'vm-config' {
                if ($vm.type -cne 'qemu' -or $vm.node -cne $request.Parameters.Node -or !$request.Parameters.Current) { throw 'Unsafe config' }
                [pscustomobject]@{name=$vm.name;template=$vm.template;agent='1';scsi0='pool:alpha,size=32G';virtio1='pool:beta,size=16G';ide2='pool:cloudinit,media=cdrom';unused0='pool:unused,size=5G'}
            }
            'vm-fsinfo' {
                if ($vm.status -ne 'running' -or $vm.template) { throw 'Ineligible agent' }
                $fs=@{name='disk1';type='ext4';mountpoint='/private-mount';disk=@(@{'bus-type'='scsi'});'used-bytes'=3GB}
                @{result=@($fs,$fs,@{type='nfs'})}
            }
            default { throw 'Unexpected query' }
        }
        $results[$request.Key]=@{Success=$true;Data=$data}
    }
    $results
}
foreach ($vm in $sample.vmList) {
    $vm | Add-Member NoteProperty cpu 0.125 -Force
    $vm | Add-Member NoteProperty maxcpu 4 -Force
    $vm | Add-Member NoteProperty mem 0 -Force
    $vm | Add-Member NoteProperty maxmem 2GB -Force
}
$sample.vmList[3].cpu=1.25
foreach ($form in '-tm','-c','-tc','-tmc','-tcm','-t -m -c','tree --cpu --memory') {
    $argsForTest=$form.Split(' ')
    $data=pmx @argsForTest -j | ConvertFrom-Json
    Assert-PmxTest ($data.schemaVersion -eq 2 -and !$data.hostSummary.storage -and !$data.guests[0].metrics.disk) "Unexpected storage for $form"
}
Assert-PmxTest ($counts.Count -eq 1 -and $counts['node-status'] -eq 7) 'One host fallback and no guest calls'
foreach ($form in '-ts','-t storage','tree storage','-tsm','-tms','-tsc','-tcs','-tsmc','-tscm','-tmcs','-tmsc','-tcsm','-tcms','-ts -mc','-t -smc','tree -mc --storage','-t -s -m -c','tree --storage --memory --cpu') {
    $script:counts=@{}
    $argsForTest=$form.Split(' ')
    $json=pmx @argsForTest --json --explain --show-native
    Assert-PmxTest (Test-PlainTreeDocument $json) 'Metrics must remain undecorated JSON'
    $data=$json | ConvertFrom-Json
    Assert-PmxTest ($data.schemaVersion -eq 2 -and $data.hostSummary.storage.pools.Count -eq 1 -and $data.guests[0].metrics.disk.capacityBytes -eq 48GB -and $null -eq $data.guests[0].metrics.disk.usedBytes) "Disk readings $form"
    Assert-PmxTest ($counts['node-zfs'] -eq 1 -and $counts['vm-config'] -eq 7 -and $counts['vm-fsinfo'] -eq $data.metricCoverage.runningVMs -and $json -notmatch 'private-mount') "Read budget $form"
}
Assert-PmxTest ($data.guests[3].metrics.cpu.fraction -eq 1.25 -and $data.hostSummary.cpu.busyEquivalent -eq 2 -and $data.guests[3].metrics.disk.usedBytes -eq 3GB) 'CPU scaling and distinct mounts'
foreach ($width in 40,60,80,120) {
    function Get-PmxTextWidth { $width }
    $text=Get-PoolText {pmx -tsmc}
    Assert-PmxTest ($text -match 'Selected server' -and $text -match '125%' -and $text -match '12.5%' -and $text -match '0/2' -and $text -match '3/48') "Columns $width $text"
    $flat=$text -replace '\s+',' '
    $countsText=$data.metricCoverage
    foreach ($measure in 'disk','memory','cpu') {
        $scope=if ($measure -eq 'disk') { "$($countsText.runningVMs) running VMs" } else { "$($data.totals.running) running guests" }
        $title=if ($measure -eq 'memory') { 'RAM' } else { $measure }
        Assert-PmxTest ($flat -match "Guest $title readings . $($countsText.$measure) of $scope") "Coverage for $measure at $width"
    }
    foreach ($line in $text.Split("`n")) { Assert-PmxTest ((Get-PmxCells $line.TrimEnd()) -le $width) "Overflow $width $line" }
}
$script:omitReading=202
try {
    $partial=Get-PoolText { pmx -tsmc }
    Assert-PmxTest ($partial -match 'Guest disk readings . 1 of 2 running VMs' -and
        $partial -match 'Guest CPU readings . 3 of 3 running guests') 'A missing disk reading must leave CPU coverage intact'
} finally { $script:omitReading=$null }
Assert-PmxTest ($null -eq (Get-PmxFilesystemUsage @(@{type='ext4';name='disk';disk=@()}))) 'Unknown disk'
Assert-PmxTest ((Format-PmxMetricNumber 0.001) -eq '<0.1') 'Small positive value'
Assert-PmxTest (!(New-PmxManagementQueryTokens vm-fsinfo @{Node='bad/path';Vmid=102}).Success) 'Unsafe owner'
Assert-PmxTest ((New-PmxManagementQueryTokens vm-fsinfo @{Node='lab';Vmid=102}).Tokens[2] -ceq '/nodes/lab/qemu/102/agent/get-fsinfo') 'Fixed filesystem request'
Write-PmxTestPass 'Tree selectors, CPU and disk readings, host summary, privacy and widths'
