$script:PowerFlowOS='linux'
$script:POWERFLOW_VERSION='5.9.2'
function Test-PFNoticeColor { $false }
function Get-PFNoticeWidth { 90 }
$one=Get-CoreOutput { pfw new v5.9.1 }
Assert-Core ($one -match 'pmx console lab-web' -and $one -match 'root' -and $one -match 'Ctrl\+O' -and
    $one -match 'does not verify' -and $one -notmatch 'pmx id') 'one feature, verified examples and safety'
Assert-Core ($one -notmatch '\x1b' -and $one -ceq (Get-CoreOutput { powerflow new 5.9.1 })) 'plain repeatable historical replay'
$skipped=Get-CoreOutput { Show-PFUpgradeSummary -From 5.8.0 -To 5.9.1 -Automatic }
Assert-Core ($skipped.IndexOf('pmx console') -lt $skipped.IndexOf('pmx id') -and
    $skipped -match '1 more example .*all 7' -and $skipped -notmatch 'pmx tree' -and
    $skipped -match 'do not reserve') 'cap after filtering, safety retained'
$full=Get-CoreOutput { Show-PFUpgradeSummary -From 5.7.0 -To 5.9.2 }
Assert-Core ($full -match 'pmx tree --explain' -and $full -match 'incomplete' -and $full -match '/releases/tag/v5.9.2') 'gaps retain useful history'
Assert-Core ((Get-CoreOutput { pfw new 5.9.2 }) -match 'pfw recovery') 'uncapped manual replay'
Assert-Core ((Get-CoreOutput { pfw new }) -match 'loaded release') 'first install fallback'
Assert-Core ((Get-CoreOutput { pfw new 1.2.3 }) -match '/releases/tag/v1.2.3') 'unknown release'
Assert-Core ((Get-CoreOutput { pfw new v5.9.1beta }) -match 'Use a release') 'malformed version'
$script:PowerFlowOS='windows'
$win=Get-CoreOutput { Show-PFUpgradeSummary -From 5.8.0 -To 5.9.1 -Automatic }
Assert-Core ($win -notmatch 'pmx console|more examples|Fixes and' -and $win -match 'pmx help' -and
    $win -match 'Linux.*root' -and $win -match 'pmx id' -and $win -match '(?m)^  pmx help$') 'Windows host guidance without local sessions'
function Get-PFNoticeWidth { 18 }
Assert-Core ((Get-CoreOutput { pfw new 5.9.0 }) -match "pmx tree --explain`n    Inspect") 'intact command on narrow terminal'
function Get-PFNoticeWidth { 90 }
$script:POWERFLOW_VERSION='dev'
Assert-Core ((Get-CoreOutput { pfw new }) -match 'no release history') 'development build'

$newHelp=Get-CoreOutput { pfw new 5.9.6 }
Assert-Core ($newHelp -match 'pmx -tsmc' -and $newHelp -match 'pfw help pmx console' -and $newHelp -match 'Demo --dry-run') 'new features are available offline'
$direct=Get-CoreOutput { Show-PFUpgradeSummary -From 5.9.91 -To 5.10.1 -Automatic }
Assert-Core ($direct -match 'create-next' -and $direct -match 'create-n' -and $direct -notmatch 'incomplete|5\.10\.0') 'direct upgrade discloses retirement'
Assert-Core ((Get-CoreOutput { pfw new 5.10.1 }) -match 'storage d SteamLibrary') 'offline replay includes folder syntax'
$focused=Get-CoreOutput { pfw new 5.9.91 }
Assert-Core ($focused -match 'pfw help git branches' -and $focused -match 'pfw help lesson files' -and $focused -notmatch 'history is incomplete') 'focused guides replay offline'
$summary=Get-CoreOutput { Show-PFUpgradeSummary -From 5.9.6 -To 5.9.91 -Automatic }
Assert-Core ($summary -match '25 more examples .*all 31' -and $summary -notmatch 'pfw help lesson files') 'focused guides respect the startup limit'
$data=Get-Content -Raw -LiteralPath (Join-Path $repo 'components/core/releases.json') | ConvertFrom-Json
Assert-Core ((Get-CoreOutput { pfw new 5.10.3 }) -match 'Fixes and improvements') 'machine health patch is available offline'
Assert-Core ((Get-CoreOutput { pfw new 5.10.2 }) -match 'Fixes and improvements') 'tab navigation patch is available offline'
Assert-Core ((Get-CoreOutput { pfw new 5.9.5 }) -match 'Fixes and improvements') 'current patch is available offline'
$feature=($data.releases | Where-Object version -eq '5.9.2').features[0]
Assert-Core ((Get-CoreOutput { pfw new 5.9.3 }) -match 'Fixes and improvements') 'maintenance release remains available offline'
$feature.commands[0].description="`e[31mred`e[0m`n`u{202e}text"
$feature.commands[0].example='$(pmx console) ; pmx'
$feature.commands[1].syntax='pfw    update'
$data.retired=@('powerflow.recovery')
$data.releases+=@{version='5.11.80';previous='5.10.3';title='Maintenance';fixesOnly=$true;features=@()}
$source=@{json=($data | ConvertTo-Json -Depth 10)}
function Get-Content { $source.json }
$unsafe=Get-CoreOutput { pfw new 5.9.2 }
Assert-Core ($unsafe.Contains('$(pmx console) ; pmx') -and $unsafe -notmatch '[\x1b\u202e]|31m|pfw recovery|pfw check') 'inert text, no controls, duplicates or retired commands'
$fix=Get-CoreOutput { Show-PFUpgradeSummary -From 5.10.1 -To 5.11.80 -Automatic }
Assert-Core ($fix -match 'Fixes and improvements' -and $fix -notmatch '\n') 'one-line explicit fixes'
Assert-Core ((Get-CoreOutput { Show-PFUpgradeSummary -From 5.9.1 -To 5.11.80 }) -match 'pfw new') 'numeric ordering across minor versions'
$feature.commands[0].PSObject.Properties.Remove('description')
$source.json=$data | ConvertTo-Json -Depth 10
$partial=Get-CoreOutput { Show-PFUpgradeSummary -From 5.8.0 -To 5.9.2 }
Assert-Core ($partial -match 'incomplete' -and $partial -match 'pmx id' -and $partial -notmatch 'pfw update') 'malformed release leaves other history readable'
foreach ($broken in '','{','{"schema":1,"releases":[]}', '{"schema":2}') {
    $source.json=$broken
    $missing=Get-CoreOutput { pfw new 5.9.2 }
    Assert-Core ($missing -match 'unavailable' -and $missing -match '/releases/tag/v5.9.2' -and $missing -notmatch 'Fixes') 'missing catalogue fallback'
}
