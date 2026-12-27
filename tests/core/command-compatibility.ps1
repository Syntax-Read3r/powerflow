# Actual boot order in a new no-profile process. Do not leak aliases, imports or
# configuration into the runner. Omit optional applications and startup checks.
param([switch]$Child)
$ErrorActionPreference='Stop'
if (!$Child) {
    $lab=[IO.Directory]::CreateTempSubdirectory('pf-routes-').FullName
    try {
        $info=[Diagnostics.ProcessStartInfo]::new((Get-Process -Id $PID).Path)
        $info.WorkingDirectory=$lab
        $info.UseShellExecute=$false
        foreach ($key in 'HOME','USERPROFILE','SCOOP','LOCALAPPDATA','APPDATA','XDG_CONFIG_HOME','XDG_DATA_HOME') { $info.Environment[$key]=$lab }
        $info.Environment['CI']='true'
        foreach ($arg in '-NoProfile','-NonInteractive','-File',$PSCommandPath,'-Child') { $info.ArgumentList.Add($arg) }
        $process=[Diagnostics.Process]::Start($info)
        try {
            $process.WaitForExit()
            if ($process.ExitCode) { throw 'Command compatibility failed in isolated profile.' }
        } finally { $process.Dispose() }
    } finally {
        if ((Split-Path $lab -Leaf) -like 'pf-routes-*' -and (Split-Path $lab -Parent) -eq [IO.Path]::GetTempPath().TrimEnd('\','/')) {
            Remove-Item -LiteralPath $lab -Force -Recurse
        }
    }
    return
}

$repo=(Resolve-Path "$PSScriptRoot/../..").Path
$env:PATH=$PSHOME
$env:PSModulePath=Join-Path $PSHOME Modules
$cases=Get-Content "$PSScriptRoot/fixtures/command-compatibility.json" -Raw | ConvertFrom-Json
function Invoke-WebRequest { throw 'Unexpected web request' }
function Invoke-RestMethod { throw 'Unexpected API request' }
function git { throw 'Unexpected Git invocation' }
function gh { throw 'Unexpected GitHub invocation' }
function file { throw 'Unexpected file invocation' }
$untouched=@(Get-Command git,gh,file)
. "$PSScriptRoot/file-help.ps1"
foreach ($iteration in 1,2) {
    . "$repo/Microsoft.PowerShell_profile.ps1"
    if (!$script:PFProfileReady) { throw 'Incomplete profile' }
    if ($iteration -eq 1) {
        # Some hosts first change from the drive root to the working directory.
        $initial=(Get-Location).Path
        try {
            foreach ($attempt in 1..4) {
                $message=(back 6>&1) -join ' '
                if ($message -match 'No previous directory') { break }
            }
            if ($message -notmatch 'No previous directory') { throw 'Empty history guidance' }
        } finally { Set-Location -LiteralPath $initial }
    }
    $entries=@(Get-PFCommandRegistry)
    $browser=@(Get-PFHelpBrowserRows)
    $overview=@(Get-PFManualEntries)
    foreach ($row in $entries | Where-Object ManualParent) {
        if ($row.ManualParent -notin $overview.Name -or $row.Name -in $overview.Name) { throw "Bad parent for $($row.Name)" }
    }
    $names=@(foreach ($row in $entries) { $row.Name; $row.Aliases })
    $search=@(foreach ($row in $browser) { $row.Name; $row.Search }) -join ' '
    $manual=(pwsh-h 6>&1) -join ' '
    Assert-PFFileHelp -Manual $manual
    $query='pfw help '
    $completion=(TabExpansion2 $query $query.Length).CompletionMatches.CompletionText
    foreach ($case in $cases) {
        if ($case.behavior -eq 'generator') {
            foreach ($retired in $case.names) {
                if ($retired -in $names -or $retired -in $completion -or (Test-Path "Function:$retired")) { throw "Unexpected generator $retired" }
            }
            continue
        }
        foreach ($route in $case.names) {
            if ($case.platform -notin 'Both',$script:PowerFlowOS) {
                if ($route -in $names) { throw "Wrong platform for $route" }
                continue
            }
            if ($route -notin $names -or !(Get-Command $route -ErrorAction SilentlyContinue)) { throw "Missing $route" }
            if (!$search.Contains($route) -or $route -notin $completion) { throw "Missing search/completion for $route" }
            if (!$case.example -or !$case.behavior -or !$case.suite) { throw "Incomplete contract for $route" }
        }
    }
    if ($overview.Name -contains 'gh-l' -or $overview.Name -contains 'git-bd-force' -or
        $overview.Name -contains 'la' -or $manual -notmatch 'github org' -or $manual -match 'gh-l-org' -or $manual -notmatch 'll = -lh') { throw 'Manual grouping' }
    if (((pwsh-h git-rl 6>&1) -join ' ') -notmatch 'setup') { throw 'Lost setup warning' }
    if (((pwsh-h pf 6>&1) -join ' ') -notmatch 'f paste') { throw 'pf must still paste' }
    foreach ($external in $untouched) {
        if ((Get-Command $external.Name).Definition -cne $external.Definition) { throw "Shadowed $($external.Name)" }
    }
    Write-Host "$script:PowerFlowOS load $iteration, $($entries.Count) registrations, $($overview.Count) overview entries"
}
. "$PSScriptRoot/command-effects.ps1"
if ($IsWindows) {
    Set-Alias mv Get-Date -Force
    . "$repo/platform/windows/bindings.ps1"
    if ((Get-Alias mv).Definition -ne 'Get-Date') { throw 'Overwrote user mv' }
}
function op { 'external' }
. "$repo/components/files/clipboard.ps1"
if ((op) -ne 'external' -or 'op' -in $script:PF_CommandRegistry['open-pwd'].Aliases) { throw 'Overwrote user op function' }
Set-Alias op Get-Date
. "$repo/components/files/clipboard.ps1"
if ((Get-Alias op).Definition -ne 'Get-Date' -or 'op' -in $script:PF_CommandRegistry['open-pwd'].Aliases) { throw 'Overwrote user op alias' }
Remove-Item Alias:op,Function:op -Force
$binary=if ($IsWindows) { 'op.exe' } else { 'op' }
Copy-Item -LiteralPath (Get-Process -Id $PID).Path -Destination $binary
$env:PATH=(Get-Location).Path+[IO.Path]::PathSeparator+$env:PATH
. "$repo/components/files/clipboard.ps1"
if ((Get-Command op).CommandType -ne 'Application' -or 'op' -in $script:PF_CommandRegistry['open-pwd'].Aliases) { throw 'Shadowed native op' }

# Run shell compatibility cases only in the disposable child process.
export PF_ROUTE_DEMO=hello
if ($env:PF_ROUTE_DEMO -ne 'hello') { throw 'export' }
unset PF_ROUTE_DEMO
if (Test-Path Env:PF_ROUTE_DEMO) { throw 'unset' }
Set-Content .env 'PF_ROUTE_DEMO="two words"'
source ./.env 6>$null
if ($env:PF_ROUTE_DEMO -ne 'two words') { throw 'source' }
alias 'pfCase=Write-Output hello' 6>$null
if (((pfCase 'two words') -join '|') -ne 'hello|two words') { throw 'alias arguments' }
unalias pfCase 6>$null
if (Test-Path Function:pfCase) { throw 'alias removal claimed success without removing the function' }
function global:pfCase { 'before' }
alias 'pfCase=Write-Output other' 6>$null
unalias pfCase 6>$null
if ((pfCase) -ne 'before') { throw 'lost previous function' }
alias 'pfCase=Write-Output other' 6>$null
function global:pfCase { 'after' }
unalias pfCase 6>$null
if ((pfCase) -ne 'after') { throw 'removed a replacement function' }
function Get-Job { [pscustomobject]@{ Id=1;Command='fixture';State='Running' } }
function Receive-Job { param($Job,[switch]$Wait,[switch]$AutoRemoveJob) if ($Wait -and $AutoRemoveJob) { 'received' } }
if (((jobs 6>&1) -join ' ') -notmatch 'fixture' -or ((bg 1 6>&1) -join ' ') -notmatch 'fixture' -or (fg 1 6>$null) -ne 'received') { throw 'jobs' }
if ($IsLinux) {
    $mask=Get-Umask
    . "$repo/platform/linux/adapters/perms.ps1"
    if (!$mask -or $mask -ne (Get-Umask)) { throw 'umask changed or native type lost on reload' }
}
. "$PSScriptRoot/../shell/tab-routing.ps1"
. "$PSScriptRoot/help-actions.ps1"

# The precedence of a PowerShell alias can hide a newly added function or
# application. Check the invocation itself before PowerFlow dispatches.
function tab { 'external' }
$blocked=(tab next 6>&1) -join ' '
if ($blocked -notmatch 'Another command' -or (tab) -cne 'external' -or 'tab new' -in (Get-PFHelpBrowserRows).Name) { throw 'Late function ownership' }
$extra=New-Item -ItemType Directory -Path 'extra-bin'
$app=if ($IsWindows) { 'room.exe' } else { 'room' }
Copy-Item -LiteralPath (Get-Process -Id $PID).Path -Destination (Join-Path $extra.FullName $app)
$env:PATH=$extra.FullName+[IO.Path]::PathSeparator+$env:PATH
Update-PFTaskBindings
if ((Get-Command room).CommandType -ne 'Application' -or 'room list' -in (Get-PFHelpBrowserRows).Name) { throw 'Late native ownership' }
Set-Alias pc Get-Date -Force
if ('pc status' -in (Get-PFHelpBrowserRows).Name -or (Get-Alias pc).Definition -ne 'Get-Date') { throw 'Replaced user alias' }
