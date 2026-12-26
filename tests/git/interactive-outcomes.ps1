$ErrorActionPreference='Stop'
$repo=(Resolve-Path "$PSScriptRoot/../..").Path
function Register-PFCommand {}
. "$repo/components/git/interactive.ps1"
. "$repo/components/git/branches.ps1"
# Keep simulated native failures inside this script. Actions reads the
# caller's final native exit code even when every assertion succeeded.
$log=[Collections.Generic.List[string]]::new()
$expected='b'*40
function git {
    $log.Add("$args")
    $script:LASTEXITCODE=0
    switch ($args[0]) {
        'log' { "* | `u{1f}$expected`u{1f}bbbbbbb misleading deadbeef" }
        'branch' { $branches }
        'checkout' { if ($failCheckout) { $script:LASTEXITCODE=1 } }
        default { throw 'Unexpected Git action' }
    }
}
function fzf { $script:LASTEXITCODE=$pickerCode; if (!$pickerCode) { $input } }
function Copy-ToClipboard { param($Value) $log.Add("copy:$Value") }
$pickerCode=0
git-p 6>$null
if (!$log.Contains("copy:$expected") -or $log.Count -ne 2) { throw 'Expected only trusted hash copy' }
$pickerCode=130
git-pick 6>$null
if ($log.Count -ne 3) { throw 'Cancelled picker copied a hash' }
& {
    function Copy-ToClipboard { throw 'unavailable' }
    $pickerCode=0
    if (((git-pick 6>&1) -join ' ') -match 'Copied commit') { throw 'False clipboard success' }
}
foreach ($branches in @('main','master',@('main','master'),@())) {
    $out=(git-cm 6>&1) -join ' '
    if (($out -match 'Switched to') -ne ($branches.Count -eq 1)) { throw "Unexpected branch result $out" }
}
$branches='master'
$failCheckout=$true
if (((git-cm 6>&1) -join ' ') -match 'Switched to') { throw 'False checkout success' }
Write-Host 'Git selection, clipboard and branch outcomes passed.'
