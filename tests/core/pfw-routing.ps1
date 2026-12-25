Assert-Core ((Get-Command pf).Definition -match 'Invoke-PFPasteFile') 'clipboard pf preserved'
Assert-Core ((Get-Command pfw).Definition -eq (Get-Command powerflow).Definition) 'shared dispatcher'
Assert-Core (@(Get-PFCommandRegistry | Where-Object Name -eq pfw).Count -eq 1) 'exactly one registry entry'
$manual=Get-CoreOutput { pwsh-help }
$search=(Get-PFHelpBrowserRows | Where-Object Name -eq pfw).Search
foreach ($prefix in 'pfw','powerflow') {
    $detail=Get-CoreOutput { & $prefix help $prefix }
    foreach ($form in Get-PFShortForms) {
        Assert-Core ($manual.Contains("$prefix $form") -and $search.Contains("$prefix $form")) "manual and search $prefix $form"
    }
    foreach ($form in 'update','-u','--update','-h','-v') {
        Assert-Core ($detail.Contains("$prefix $form") -and $detail.Contains('powerflow-update')) "detail $prefix $form"
    }
    foreach ($sample in @(@('upd','update'),@('-','-u'),@('new 5.9','5.9.1'),@('new v5.9','v5.9.1'),
        @('update --y','--yes'),@('help pf','pfw'))) {
        $query="$prefix $($sample[0])"
        Assert-Core ($sample[1] -in (TabExpansion2 $query $query.Length).CompletionMatches.CompletionText) "completion $query"
    }
    Assert-Core ((Get-CoreOutput { & $prefix }) -match 'What changed') 'local overview'
    Assert-Core ((Get-CoreOutput { & $prefix -v }) -match $script:POWERFLOW_VERSION) 'version'
    Assert-Core ((Get-CoreOutput { & $prefix find }) -eq $manual) 'non-interactive browser fallback'
    foreach ($action in 'reminders','recovery') {
        Assert-Core ((Get-CoreOutput { & $prefix $action }) -match 'interactive') "unattended $action"
    }
}
function Test-PFUpdateInteractive { $true }
function pwsh-reminders { 'preferences' }
function pwsh-recovery { 'menu' }
function Get-PowerFlowVersion { 'details' }
function Test-PFHelpBrowserAvailable { $false }
Assert-Core ((pfw reminders) -eq 'preferences' -and (powerflow recovery) -eq 'menu' -and (pfw status) -eq 'details') 'interactive delegates'
Assert-Core ((Get-CoreOutput { pfw find }) -eq $manual) 'no picker fallback'
$dispatcher=Join-Path $repo 'components/core/powerflow.ps1'
. $dispatcher
Assert-Core ($script:PFShortNames.Count -eq 2) 'own aliases survive reload'
Remove-Item Alias:pfw
function pfw { 'owned' }
. (Join-Path $repo 'components/help/registry.ps1')
. $dispatcher 6>$null
Assert-Core ((pfw) -eq 'owned' -and (Get-CoreOutput { powerflow }) -match 'powerflow new') 'existing function wins'
Assert-Core ((Get-CoreOutput { Show-PFShortNameWarning }) -match 'Use powerflow update') 'conflict guidance uses available alias'
Assert-Core ((Get-CoreOutput { powerflow new 5.9.2 }) -notmatch '\bpfw\b') 'no occupied shortcut in notices'
Set-Alias -Name powerflow -Value Get-Date -Force
. (Join-Path $repo 'components/help/registry.ps1')
. $dispatcher 6>$null
Assert-Core (!$script:PFShortNames.Count -and (Get-Command powerflow).Definition -eq 'Get-Date') 'two conflicts keep legacy commands'
Assert-Core ((Get-CoreOutput { Show-PFShortNameWarning }) -match 'Use powerflow-update') 'legacy fallback when both names are taken'
