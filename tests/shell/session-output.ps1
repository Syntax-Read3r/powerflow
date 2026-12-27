$ErrorActionPreference='Stop'
$repo=(Resolve-Path "$PSScriptRoot/../..").Path
function Register-PFCommand {}
function Set-PSReadLineKeyHandler {}
function Get-PFTerminalCapabilities { @{Width=40;Color=$false;Unicode=$false} }
foreach ($part in 'shared/terminal','shell/bash-compat','shell/history','shell/teach') { . "$repo/components/$part.ps1" }
$done=[pscustomobject]@{Id=9;State='Completed';Command='sample job'}
$payload=[pscustomobject]@{Id=3;Name='demo'}
function Get-Job { param($Id,$ErrorAction) if (!$Id -or $Id -eq 9) { $done } }
function Receive-Job {
    param($Job,[switch]$Wait,[switch]$AutoRemoveJob)
    if (!$Wait -or !$AutoRemoveJob -or $Job.Id -ne 9) { throw 'Changed Receive-Job contract' }
    $payload
}
if (((bg 9 6>&1) -join ' ') -notmatch 'Completed') { throw 'Finished job reported running' }
if (((jobs 6>&1) -join ' ') -notmatch 'sample job') { throw 'Job table' }
if (((fg 12 6>&1) -join ' ') -notmatch 'no such job') { throw 'Missing job' }
if (![object]::ReferenceEquals((fg 9 6>$null),$payload)) { throw 'Lost foreground job object' }
function Get-History { [pscustomobject]@{Id=8;CommandLine='example argument'} }
$line=history 1
if ($line -isnot [string] -or $line -cne '    8  example argument') { throw 'History pipeline changed' }
$lab=[IO.Directory]::CreateTempSubdirectory('pf-lesson-').FullName
try {
    $script:PowerFlowRoot=$lab
    $null=New-Item -ItemType Directory -Path "$lab/config"
    $settings="$lab/config/PowerFlow.settings.ps1"
    Set-Content $settings '# preserved'
    foreach ($mode in 'full','hint','off') {
        linux-lessons $mode 6>$null
        $script:LINUX_LESSON_MODE=$null
        . $settings
        if ((Get-LessonMode) -cne $mode -or (Get-Content $settings)[0] -cne '# preserved') { throw "Lost $mode" }
    }
} finally { Remove-Item -LiteralPath $lab -Recurse -Force }
Write-Host 'Verified job output, history and disposable lesson settings.'
