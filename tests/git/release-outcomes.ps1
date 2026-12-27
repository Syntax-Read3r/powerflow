# All Git, project, prompt and picker boundaries are fake, including pushes.
$ErrorActionPreference='Stop'
function Register-PFCommand {}
. "$PSScriptRoot/../../components/git/release.ps1"
function Get-ProjectVersion { @{Version='1.2.3';Sources=@();From='tag'} }
function Test-VersionDrift { $false }
function Update-ProjectVersion { throw 'Unexpected file change' }
function Read-Host { throw 'Unexpected question' }
function fzf {
    $script:LASTEXITCODE=0
    if ($args -contains '--print-query') { 'example change' } else { 'patch' }
}
$log=[Collections.Generic.List[string]]::new()
function git {
    $log.Add("$args")
    $script:LASTEXITCODE=0
    if ("$args" -eq $failure) { $script:LASTEXITCODE=1; return }
    if ($args[0] -eq 'rev-parse') { 'fixture' }
}
foreach ($failure in 'push','tag v1.2.4','push origin v1.2.4') {
    $log.Clear()
    $result=(Invoke-PFRelease 6>&1) -join ' '
    if ($failure -like 'tag *' -and $log[-1] -ne $failure) { throw "Unexpected tag form $log" }
    if ($log[-1] -ne $failure -or $result -match 'Release tag .* pushed') { throw "Unexpected release progress $log" }
    if ($failure -eq 'push') {
        if ($result -notmatch 'commit exists locally') { throw 'Lost local commit' }
    } elseif ($result -notmatch 'Publication is incomplete') { throw 'Missing incomplete publication warning' }
}
Write-Host 'Verified simulated release failures at commit push, tag and tag push.'
