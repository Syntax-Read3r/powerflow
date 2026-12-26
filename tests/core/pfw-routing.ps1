Assert-Core ((Get-Command pf).Definition -match 'Invoke-PFPasteFile') 'clipboard pf preserved'
Assert-Core ((Get-Command pfw).Definition -eq (Get-Command powerflow).Definition) 'shared dispatcher'
Assert-Core (@(Get-PFCommandRegistry | Where-Object Name -eq pfw).Count -eq 1) 'exactly one registry entry'
$manual=Get-CoreOutput { pwsh-help }
$search=(Get-PFHelpBrowserRows | Where-Object Name -eq pfw).Search
$expanded=Get-CoreOutput { pfw help --all }
Assert-Core ($manual.Contains('pfw (powerflow)') -and $manual.Contains('pfw update') -and $manual.Contains('-u')) 'compact manual and shortcut'
foreach ($prefix in 'pfw','powerflow') {
    $detail=Get-CoreOutput { & $prefix help $prefix }
    foreach ($form in Get-PFShortForms) {
        Assert-Core ($expanded.Contains("$prefix $form") -and $search.Contains("$prefix $form")) "manual and search $prefix $form"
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
# Exercise preferences with inert replacements, including both login defaults.
& {
    function pwsh-keys { 'keys '+($args -join ' ') }
    function pwsh-profile { 'profile' }
    function pwsh-starship { 'starship' }
    function Set-PFPathEntry { param([string[]]$PathParts,[switch]$System) "$System $PathParts" }
    function pwsh-autologin { param($Mode='on') $Mode }
    function pwsh-font { if ($args.Count) { $args[0] } else { 'install' } }
    function start-folder { $args -join ' ' }
    function pwsh-config { "setting $args" }
    function Test-PFUpdateInteractive { $false }
    $os=$script:PowerFlowOS
    try {
        $script:PowerFlowOS='linux'
        foreach ($pair in @(
            @('keys --educate --rebind','keys --rebind --educate'),@('edit profile','profile'),@('edit starship','starship'),
            @('autostart','status'),@('autostart status','status'),@('autostart on','on'),@('autostart off','off'),
            @('font status','--status'),@('font install','install'),@('system clock','setting clock'),
            @('startup apps','list'),@('startup apps open','open'),@('startup apps add demo','add demo')
        )) {
            $tokens=$pair[0].Split(' ')
            Assert-Core ((Invoke-PowerFlowCommand @tokens) -eq $pair[1]) "preference $tokens"
        }
        Assert-Core ((pwsh-autologin) -eq 'on' -and (Invoke-PowerFlowCommand path add 'two words' --system) -eq 'True two words') 'legacy default and literal folder'
        foreach ($bad in 'font','font install extra','edit terminal','startup apps wrong','keys wrong','autostart enable','path add foo --wrong') {
            $tokens=$bad.Split(' ')
            Assert-Core ((Get-CoreOutput { Invoke-PowerFlowCommand @tokens }) -match 'Invalid') "reject $bad"
        }
    } finally { $script:PowerFlowOS=$os }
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
