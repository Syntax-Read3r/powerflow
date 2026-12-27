$ErrorActionPreference='Stop'
$repo=(Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$checks=0
function Assert-Core {
    param([bool]$Condition,[string]$Message)
    if (!$Condition) { throw "FAIL $Message" }
    $script:checks++
}
function Get-CoreOutput {
    param([scriptblock]$Operation)
    (& $Operation 6>&1) -join "`n"
}

foreach ($suite in 'release-source','installation-inventory','installation-recovery','project-retirement','pfw-routing','update-confirmation','whats-new','upgrade-state','release-catalogue') {
    & {
        $script:PowerFlowRoot=$repo
        $script:PowerFlowOS=if ($IsWindows) { 'windows' } else { 'linux' }
        . (Join-Path $repo 'config/PowerFlow.settings.ps1')
        foreach ($component in 'help/registry','help/catalog','shared/terminal','shared/outcome','shared/educate','shared/flags','core/version',
            'core/whats-new','files/clipboard','help/menu') {
            . (Join-Path $repo "components/$component.ps1")
        }
        . (Join-Path $repo "platform/$script:PowerFlowOS/adapters/locations.ps1")
        . (Join-Path $repo "platform/$script:PowerFlowOS/adapters/powerflow-update.ps1")
        . (Join-Path $repo 'components/core/powerflow.ps1')
        # Any accidental lookup, launch, prompt or example is a test failure.
        $unexpected=[Collections.Generic.List[string]]::new()
        function Invoke-WebRequest { $unexpected.Add('web'); throw 'Offline' }
        function Invoke-RestMethod { $unexpected.Add('rest'); throw 'Offline' }
        function Invoke-PFUpdateInstaller { $unexpected.Add('install'); throw 'No installation allowed' }
        function Read-Host { $unexpected.Add('prompt'); throw 'Unexpected prompt' }
        function pmx { $unexpected.Add('pmx'); throw 'Example executed' }
        . (Join-Path $PSScriptRoot "$suite.ps1")
        Assert-Core (!$unexpected.Count) "$suite called $unexpected"
        Write-Host "PASS  $suite"
    }
}
& "$PSScriptRoot/system-output.ps1"
& "$PSScriptRoot/terminal-layout.ps1"
& "$PSScriptRoot/command-compatibility.ps1"
Write-Host "Core suite passed ($checks checks)."
