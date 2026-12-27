$script:POWERFLOW_VERSION='5.9.1'
$state=@{ Interactive=$true; Reads=0; Lookups=0; Installs=0; Days=0; Off=0; Target='5.9.2'; Mode='ok' }
function Test-PFUpdateInteractive { param([switch]$Piped) $state.Interactive -and !$Piped }
function Get-LatestPowerFlowVersion {
    $state.Lookups++
    if ($state.Target -in '403','offline') { throw $state.Target }
    @{version=$state.Target}
}
function Read-Host { $state.Reads++; if ($state.Answers.Count) { $state.Answers.Dequeue() } }
function Set-UpdateSnooze { param($Days) $state.Days=$Days }
function Set-PFReminderPreference { param($Enabled) if (!$Enabled) { $state.Off++ } }
function Get-PFInstalledManifest {
    if ($state.Completed) { $state.Completed }
    else { @{version=$script:POWERFLOW_VERSION; installId='a'*32} }
}
function Test-PFUpdateFiles { $state.Mode -ne 'partial' }
function Get-PFVerifiedRelease { param($Version) @{Version=$Version;AssetId=123} }
function Invoke-PFUpdateInstaller {
    param($ExpectedVersion,$Selection)
    Assert-Core ($Selection.AssetId -eq 123 -and $Selection.Version -ceq $ExpectedVersion) 'pinned selection reused'
    $state.Installs++
    switch ($state.Mode) {
        'fail'      { return 3 }
        'network'   { throw 'simulated download failure' }
        'unchanged' { return 0 }
        'mismatch'  { $ExpectedVersion='5.9.3' }
    }
    $state.Completed=@{version=$ExpectedVersion; installId='b'*32}
    return 0
}
function Reset-UpdateTest {
    $state.Completed=$null
    $state.Answers=[Collections.Queue]::new([object[]]$args)
    $state.Reads=$state.Lookups=$state.Installs=$state.Days=$state.Off=0
}
foreach ($prefix in 'pfw','powerflow','powerflow-update') {
    $verbs=if ($prefix -eq 'powerflow-update') { '' } else { 'update','-u','--update' }
    foreach ($verb in $verbs) {
        $params=@($verb | Where-Object { $_ })
        Reset-UpdateTest 'typo' ' YES '
        $text=Get-CoreOutput { & $prefix @params }
        Assert-Core ($state.Lookups -eq 1 -and $state.Reads -eq 2 -and $state.Installs -eq 1 -and
            $text -match 'Open a new PowerShell' -and $text -match 'Short commands') "single lookup and approval $prefix $verb"
        foreach ($approval in '--yes','-Yes','--yes=true') {
            Reset-UpdateTest
            & $prefix @params $approval 6>$null
            Assert-Core (!$state.Reads -and $state.Installs -eq 1) "$prefix $verb $approval"
        }
        foreach ($negative in 'n','No','',' NO ') {
            Reset-UpdateTest $negative
            & $prefix @params 6>$null
            Assert-Core ($state.Reads -eq 1 -and !$state.Days -and !$state.Installs) "decline $prefix $verb"
        }
    }
}
foreach ($command in @({pfw -u -Yes:$false},{powerflow --update --yes=false},{powerflow-update -Yes:$false},
    {powerflow-update --yes=false},{pfw update -Yes:$false --educate})) {
    Reset-UpdateTest 'no'
    & $command 6>$null
    Assert-Core ($state.Reads -eq 1 -and !$state.Installs) "explicit false $command"
}
foreach ($bad in @({pfw --yes},{pfw -u check},{pfw update update},{pfw update --yes --yes},
    {pfw check --yes},{pfw new 5.9.1 extra},{powerflow --updat},{pfw -u --ye},{powerflow-update -y},
    {powerflow-update -Yes $false},{powerflow-update --yes=no},{pfw update --yes trailing},
    {pfw -u --yes $null},{pfw update @('--yes')},{pfw update --yes=false --yes},{powerflow --update -u},
    {powerflow-update --yes -Yes},{pfw -u -Yes:0},{pfw update --yes=},{pfw update -Yes:'false'})) {
    Reset-UpdateTest
    $text=Get-CoreOutput $bad
    Assert-Core (!$state.Lookups -and !$state.Reads -and !$state.Installs -and $text) "reject before side effects $bad"
}
foreach ($answer in '1','y','YeS','','2','3','4') {
    Reset-UpdateTest 'typo' $answer
    $text=Get-CoreOutput { Invoke-PFUpdateFlow -Mode Startup }
    Assert-Core ($state.Lookups -eq 1 -and $state.Reads -eq 2 -and $text -match 'default') "startup retry $answer"
    Assert-Core ($state.Installs -eq [int]($answer -in '1','y','yes') -and $state.Off -eq [int]($answer -eq '4') -and
        $state.Days -eq (@{'2'=1;''=1;'3'=7}[$answer] + 0)) "startup result $answer"
}
Reset-UpdateTest
Invoke-PFUpdateFlow -Mode Startup 6>$null
Assert-Core (!$state.Days -and !$state.Installs -and !$state.Off) 'EOF cancels'
$state.Interactive=$false
Reset-UpdateTest
Invoke-PFUpdateFlow -Mode Startup
Assert-Core (!$state.Lookups) 'automated startup silent'
pfw update 6>$null
Assert-Core (!$state.Reads -and !$state.Installs) 'no unattended prompt'
pfw -u -Yes:$true 6>$null
Assert-Core ($state.Installs -eq 1) 'unattended approval'
foreach ($mode in 'unchanged','partial','mismatch','fail','network') {
    Reset-UpdateTest
    $state.Mode=$mode
    $text=Get-CoreOutput { powerflow update --yes }
    Assert-Core ($text -match 'pwsh-recovery' -and $text -notmatch 'Open a new PowerShell') "honest failure $mode"
    if ($mode -eq 'mismatch') { Assert-Core ($text -match '5.9.3') 'actual version shown' }
}
foreach ($case in @(@('offline','could not be verified'),@('403','rate limit'),@('5.9.1','up to date'),
    @('5.9.0','development'),@('5.9.2','5.9.1 → v5.9.2'))) {
    Reset-UpdateTest
    $state.Target=$case[0]
    $text=Get-CoreOutput { pfw check }
    if ($case[0] -eq '5.9.2') { Assert-Core ($text -match 'No update was installed') 'Read-only check outcome' }
    Assert-Core ($text -match $case[1] -and $state.Lookups -eq 1 -and !$state.Reads -and !$state.Installs -and !$state.Days -and !$state.Off) "read-only $case"
}
$state.Completed=@{version='5.9.2'}
Assert-Core ((Get-CoreOutput { pfw update --yes }) -match 'new shell' -and !$state.Installs) 'stale shell'
