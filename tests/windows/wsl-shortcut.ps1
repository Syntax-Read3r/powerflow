$ErrorActionPreference='Stop'
function Register-PFCommand {}
. "$PSScriptRoot/../../windows-only/wsl.ps1"
foreach ($line in 'wsl open','  wsl open "Demo Linux"',"wsl open 'Demo Linux'",'wsl open Demo') {
    $edit=Get-PFWslExpansion $line
    if (!$edit -or $line.Remove($edit.Start,$edit.Length).Insert($edit.Start,'wslo') -cne ($line -creplace 'wsl open','wslo')) {
        throw "Failed literal expansion $line"
    }
}
foreach ($line in 'wsl.exe open','wsl --status','wsl -l -v','wsl --exec open','wsl open --all','wsl open $name',
    'wsl open "$name"','wsl open $(test)','wsl open a b','wsl open | x','x | wsl open','wsl open >out',
    'wsl open; x','wsl open && x','wsl open &','wsl open @values','wsl open "','wsl open #comment',
    '& wsl open','wsl open (Get-Date)','wsl open --','wsl open ""') {
    if (Get-PFWslExpansion $line) { throw "Unexpected expansion $line" }
}
function Open-PFWslTerminal { param($ProfileName) $script:profileName=$ProfileName }
Invoke-PFWslLauncher 'Demo Linux'
if ($script:profileName -cne 'Demo Linux') { throw 'Profile binding' }
# Isolated keyboard state, no change to the terminal or actual user keys.
& {
    function Test-PFUpdateInteractive { $true }
    function Test-PFWslShortcutOwner { $true }
    function Get-Module { $true }
    $state=@{Enter='AcceptLine';Options=[pscustomobject]@{CommandValidationHandler=$null}}
    function Get-PSReadLineOption { $state.Options }
    function Get-PSReadLineKeyHandler { @{Function=$state.Enter} }
    function Set-PSReadLineOption { param($CommandValidationHandler) $state.Options.CommandValidationHandler=$CommandValidationHandler }
    function Set-PSReadLineKeyHandler { param($Chord,$Function) $state.Enter=$Function }
    $lab=[IO.Directory]::CreateTempSubdirectory('pf-wsl-').FullName
    $script:PFWslChoice=Join-Path $lab 'wsl-open.enabled'
    try {
        [IO.File]::WriteAllText($script:PFWslChoice,'user-owned')
        function Write-PFWarning {}
        function Read-Host { 'y' }
        Invoke-PFWslLauncher --shortcut on 6>$null
        Invoke-PFWslLauncher --shortcut off 6>$null
        if ([IO.File]::ReadAllText($script:PFWslChoice) -cne 'user-owned') { throw 'Unowned shortcut setting altered' }
        [IO.File]::WriteAllText($script:PFWslChoice,"enabled`n")
        Initialize-PFWslShortcut
        if (!$script:PFWslShortcutActive) { throw 'Saved choice not restored' }
        Initialize-PFWslShortcut
        if (!$script:PFWslShortcutActive) { throw 'Reload disabled the shortcut' }
        Invoke-PFWslLauncher --shortcut off 6>$null
        if (Test-Path -LiteralPath $script:PFWslChoice) { throw 'Disable left the marker' }
    } finally {
        if ([IO.File]::Exists($script:PFWslChoice)) { [IO.File]::Delete($script:PFWslChoice) }
        [IO.Directory]::Delete($lab)
    }
    Set-PFWslExpansion $true
    if (!$script:PFWslShortcutActive -or $state.Enter -ne 'ValidateAndAcceptLine') { throw 'Shortcut inactive' }
    Set-PFWslExpansion $true
    Set-PFWslExpansion $false
    if ($state.Options.CommandValidationHandler -or $state.Enter -ne 'AcceptLine') { throw 'Keyboard state not restored' }
    $custom={ throw 'user-owned' }
    Set-PFWslExpansion $true
    $state.Options.CommandValidationHandler=$custom
    $script:PFActionCache=$script:PFHelpNavigation=$script:PFFinderRows='cached'
    $status=(Invoke-PFWslLauncher --shortcut status 6>&1) -join ' '
    if ($status -notmatch 'shortcut inactive' -or $script:PFActionCache -or $script:PFHelpNavigation -or $script:PFFinderRows) {
        throw 'Shortcut still advertised after handler replacement'
    }
    Set-PFWslExpansion $false
    if ($state.Enter -ne 'ValidateAndAcceptLine') { throw 'Disabled a replacement handler' }
    Set-PFWslExpansion $true
    if ($script:PFWslShortcutActive -or ![object]::ReferenceEquals($custom,$state.Options.CommandValidationHandler)) { throw 'Overwrote user validation' }
    $state.Enter='Custom'
    $state.Options.CommandValidationHandler=$null
    Set-PFWslExpansion $true
    if ($script:PFWslShortcutActive -or $state.Enter -ne 'Custom') { throw 'Overwrote user Enter handler' }
}
Write-Host 'WSL literal expansion, handler ownership, reload and native bypass passed.'
