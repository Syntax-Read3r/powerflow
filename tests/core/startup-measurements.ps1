# Opt-in PS 7 benchmark. Use trusted checkouts only. Each sample has a new pwsh.
[CmdletBinding()]
param(
    [string]$Baseline,
    [ValidateRange(1,100)][int]$Samples=10,
    [ValidateSet('baseline','eager','proxmox','lessons','templates','team')][string[]]$Trials=@('baseline','eager','proxmox','lessons','templates','team'),
    [string]$ChildRoot,
    [string]$Deferred
)
$ErrorActionPreference='Stop'
if ($ChildRoot) {
    $env:PATH=$PSHOME
    $env:PSModulePath=Join-Path $PSHOME Modules
    $PROFILE=Join-Path $ChildRoot 'Microsoft.PowerShell_profile.ps1'
    function Invoke-WebRequest { throw 'No network' }
    function Invoke-RestMethod { throw 'No network' }
    $watch=[Diagnostics.Stopwatch]::StartNew()
    . $PROFILE *> $null
    if (!$script:PFProfileReady -or $CHECK_PROFILE_UPDATES -or $CHECK_DEPENDENCIES -or $CHECK_UPDATES) { throw 'Unexpected profile state' }
    $promptMs=$watch.Elapsed.TotalMilliseconds
    # First use pays all omitted imports, even in optimistic trials without wrapper costs.
    $watch.Restart()
    if ($Deferred) { . $Deferred }
    foreach ($pass in 'First','Repeat') {
        $null=Get-PmxCommandInventory
        $null=Get-LessonTopics
        $null=Get-PFProjectTemplates demo
        $null=Format-TeamRoomAge '2020-01-01'
        if ($pass -eq 'First') { $firstMs=$watch.Elapsed.TotalMilliseconds; $watch.Restart() }
        else { $repeatMs=$watch.Elapsed.TotalMilliseconds }
    }
    [pscustomobject]@{Prompt=$promptMs;First=$firstMs;Repeat=$repeatMs;Rows=@(Get-PFCommandRegistry).Count} | ConvertTo-Json -Compress
    return
}
$repo=(Resolve-Path "$PSScriptRoot/../..").Path
if ('baseline' -in $Trials -and !$Baseline) { throw 'Supply -Baseline with the previous working tree.' }
$lab=[IO.Directory]::CreateTempSubdirectory('pf-timing-').FullName
try {
    foreach ($trial in $Trials) {
        $source=if ($trial -eq 'baseline') { (Resolve-Path -LiteralPath $Baseline).Path } else { $repo }
        $root=(New-Item -ItemType Directory -Path "$lab/$trial").FullName
        foreach ($item in 'components','platform','config','windows-only','Microsoft.PowerShell_profile.ps1') {
            Copy-Item -LiteralPath "$source/$item" -Destination $root -Recurse
        }
        $settings="$root/config/PowerFlow.settings.ps1"
        Add-Content -LiteralPath $settings -Value '`n$script:CHECK_DEPENDENCIES=$script:CHECK_UPDATES=$script:CHECK_PROFILE_UPDATES=$false'.Replace('`n',[Environment]::NewLine)
        if ($trial -in 'eager','baseline') { continue }
        # Move implementation into a temporary script. Leave registration and completion
        # in place. This tests an upper bound, not a proposed production loader.
        $parts=switch ($trial) {
            proxmox { Get-ChildItem "$root/components/proxmox/*.ps1" | Where-Object BaseName -notin 'command','help','shared','guest-catalog','id-catalog','resource-pool-catalog' }
            lessons { Get-Item "$root/components/shell/lessons.ps1" }
            templates { Get-Item "$root/components/projects/create-next.ps1" }
            team { Get-Item "$root/components/system/team-room.ps1" }
        }
        foreach ($part in $parts) {
            $ast=[Management.Automation.Language.Parser]::ParseFile($part.FullName,[ref]$null,[ref]$null)
            $move=@($ast.EndBlock.Statements | Where-Object {
                if ($trial -eq 'lessons') { $_ -is [Management.Automation.Language.AssignmentStatementAst] -and $_.Left.Extent.Text -eq '$script:PF_Lessons' }
                elseif ($_ -is [Management.Automation.Language.FunctionDefinitionAst]) {
                    $trial -eq 'proxmox' -or ($trial -eq 'team' -and $_.Name -ne 'team-room') -or $_.Name -eq 'Get-PFProjectTemplates'
                }
            })
            if (!$move.Count) { continue }
            $content=$ast.Extent.Text
            foreach ($node in $move) { Add-Content -LiteralPath "$root/deferred.ps1" -Value $node.Extent.Text }
            foreach ($node in ($move | Sort-Object { $_.Extent.StartOffset } -Descending)) {
                $content=$content.Remove($node.Extent.StartOffset,$node.Extent.Text.Length)
            }
            [IO.File]::WriteAllText($part.FullName,$content)
        }
    }
    foreach ($iteration in 0..$Samples) {
        $order=@($Trials)
        if ($iteration % 2) { [array]::Reverse($order) }
        foreach ($trial in $order) {
            $root="$lab/$trial"
            foreach ($state in 'warm','fresh') {
                if (!$iteration -and $state -eq 'fresh') { continue }
                $privateRoot=if ($state -eq 'warm') { "$root/warm" } else { "$root/fresh-$iteration" }
                [void][IO.Directory]::CreateDirectory($privateRoot)
                $info=[Diagnostics.ProcessStartInfo]::new((Get-Process -Id $PID).Path)
                $info.WorkingDirectory=$privateRoot
                $info.UseShellExecute=$false
                $info.RedirectStandardOutput=$true
                foreach ($key in 'HOME','USERPROFILE','SCOOP','LOCALAPPDATA','APPDATA','XDG_CONFIG_HOME','XDG_DATA_HOME','XDG_CACHE_HOME') { $info.Environment[$key]=$privateRoot }
                foreach ($arg in '-NoProfile','-NonInteractive','-File',$PSCommandPath,'-ChildRoot',$root) { $info.ArgumentList.Add($arg) }
                if ($trial -notin 'baseline','eager') { $info.ArgumentList.Add('-Deferred'); $info.ArgumentList.Add("$root/deferred.ps1") }
                $clock=[Diagnostics.Stopwatch]::StartNew()
                $process=[Diagnostics.Process]::Start($info)
                try {
                    $output=$process.StandardOutput.ReadToEnd()
                    $process.WaitForExit()
                    $wall=$clock.Elapsed.TotalMilliseconds
                    if ($process.ExitCode) { throw "Failed $trial $state $iteration" }
                } finally { $process.Dispose() }
                if (!$iteration) { continue }
                $sample=$output | ConvertFrom-Json
                [pscustomobject]@{Version="$($PSVersionTable.PSVersion)";Trial=$trial;State=$state;Sample=$iteration;Rows=$sample.Rows
                    Prompt=$sample.Prompt;First=$sample.First;Repeat=$sample.Repeat;Overhead=$wall-$sample.Prompt-$sample.First-$sample.Repeat}
            }
        }
    }
} finally {
    if ((Split-Path $lab -Leaf) -like 'pf-timing-*' -and (Split-Path $lab -Parent) -eq [IO.Path]::GetTempPath().TrimEnd('\','/')) {
        Remove-Item -LiteralPath $lab -Recurse -Force
    }
}
