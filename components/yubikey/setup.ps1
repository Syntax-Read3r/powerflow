# Keep the public messages independent of native diagnostics and hardware identifiers.
function Write-PFYubiProblem {
    param($Kind)
    $message = switch ($Kind) {
        'Missing'      { 'YubiKey Manager CLI is missing. Run yubi setup.' }
        'Conflict'     { 'Conflicting ykman paths. Keep one trusted CLI installation and rerun yubi setup.' }
        'Untrusted'    { 'Could not verify the Yubico publisher, package or launcher. Check the official installation before using yubi setup.' }
        'Version'      { 'Cannot verify a compatible ykman version. Repair the existing CLI, then run yubi setup.' }
        'MissingKey'   { 'No accessible YubiKey found. Connect one USB key and try again.' }
        'Identity'     { 'Cannot verify the same USB key. Leave only the intended key connected and run yubi status.' }
        'Denied'       { 'Access denied. Check device permissions or administrator rights, then retry.' }
        'StandardUser' { 'Run yubi setup as a standard user for this installation.' }
        'Disabled'     { 'FIDO is disabled. Check the enabled interfaces in YubiKey Manager.' }
        'Unsupported'  { 'This key or CLI does not support the requested FIDO operation.' }
        'Blocked'      { 'FIDO PIN blocked. Stop entering PINs and review account recovery options.' }
        'Temporary'    { 'FIDO PIN temporarily blocked. Remove and reinsert the key, then check yubi status.' }
        'Required'     { 'The PIN must change. If you know the current PIN, run yubi pin.' }
        'Cancelled'    { 'Operation cancelled. Check the current state before continuing.' }
        'Timeout'      { 'Operation timed out. Check the current state before continuing.' }
        'Offline'      { 'Package source offline. Check connectivity, then run yubi setup.' }
        'Redirected'   { 'Run in an interactive terminal without redirection.' }
        'Unknown'      { 'FIDO PIN state is unclear. Check the key with yubi status.' }
        default        { 'Could not complete the operation. Check access and run yubi status.' }
    }
    Write-Host $message -ForegroundColor Yellow
}

function Confirm-PFYubi {
    param([string]$Question)
    return (Read-Host "$Question [y/N]") -in 'y','yes'
}

function Get-PFYubiTool {
    param([switch]$OfferInstall)
    if ($PSVersionTable.PSVersion -lt [version]'7.4') { Write-Host 'Use PowerShell 7.4 or newer for YubiKey operations.'; return }
    $tool = Resolve-PFYubiExecutable
    if ($tool.Kind -eq 'Missing' -and $OfferInstall) {
        if (!(Test-PFYubiTerminal)) { Write-PFYubiProblem Redirected; return }
        Write-Host 'YubiKey Manager CLI is missing.'
        $plan = Get-PFYubiPackage
        if (!$plan) {
            Write-Host 'No verified package available. Check the repository connection or install the standalone CLI, then run yubi setup.'
            Write-Host 'https://docs.yubico.com/software/yubikey/tools/ykman/Install_ykman.html'
            return
        }
        Write-Host $plan.Description
        if (!(Confirm-PFYubi 'Install YubiKey Manager CLI now?')) { Write-Host 'Installation skipped. Resume with yubi setup.'; return }
        if ((Resolve-PFYubiExecutable).Kind -ne 'Missing') {
            Write-Host 'The installation changed. Run yubi setup again to check it.'
            return
        }
        $installed = Install-PFYubiPackage $plan
        if (!$installed.Success) {
            Write-PFYubiProblem $installed.Kind
            Write-Host 'Installation unverified. Run yubi setup to check before another attempt.'
            return
        }
        Save-PFYubiOwnership $plan
        $tool = Resolve-PFYubiExecutable
        if (!$tool.Success) { Write-Host 'Installer finished. CLI verification failed. Check the installation before retrying.' }
    }
    if (!$tool.Success) { Write-PFYubiProblem $tool.Kind; return }
    $probe = Invoke-PFYubiProcess $tool.Path @('-v')
    if (!$probe.Success -or $probe.Text -notmatch '(?im)^YubiKey Manager \(ykman\) version:\s*([45]\.\d+\.\d+)\s*$') {
        Write-PFYubiProblem Version
        return
    }
    if ($OfferInstall) { Write-Host "YubiKey Manager CLI $($Matches[1]) verified." }
    [pscustomobject]@{ Path=$tool.Path; Version=$Matches[1] }
}

function Get-PFYubiInventory {
    param($Tool)
    $result = Invoke-PFYubiDevice $Tool List
    if (!$result.Success) { Write-PFYubiProblem $result.Kind; return }
    $devices = foreach ($line in $result.Text -split '\r?\n') {
        if (!$line.Trim()) { continue }
        # Count even an inaccessible device, unrecognised line or key without a serial.
        if ($line -match '^([A-Za-z][A-Za-z0-9 +.-]{1,55}) \((\d+\.\d+\.\d+)\) \[([A-Z0-9+]+)\](?: Serial: ([1-9]\d{0,9}))?\s*$') {
            [pscustomobject]@{ Model=$Matches[1]; Firmware=$Matches[2]; Interfaces=$Matches[3]; Serial=$Matches[4]; Denied=$false }
        } else {
            [pscustomobject]@{ Model='Unidentified key'; Firmware=''; Interfaces=''; Serial=''; Denied=($line -match 'denied|permission') }
        }
    }
    [pscustomobject]@{ Devices=@($devices) }
}

function Show-PFYubiDevice {
    param($Device)
    $id = if ($Device.Denied) { 'access denied' }
          elseif (!$Device.Serial) { 'serial unavailable' }
          elseif ($Device.Serial.Length -gt 4) { 'serial …' + $Device.Serial.Substring($Device.Serial.Length-4) }
          else { 'serial hidden' }
    Write-Host "$($Device.Model)  $($Device.Firmware)  ($id)"
}

function Show-PFYubiList {
    $tool = Get-PFYubiTool
    if (!$tool) { return }
    $inventory = Get-PFYubiInventory $tool
    if (!$inventory) { return }
    if (!$inventory.Devices.Count) { Write-PFYubiProblem MissingKey }
    foreach ($device in $inventory.Devices) { Show-PFYubiDevice $device }
}

function Get-PFYubiPinState {
    param([string]$Text)
    if ($Text -match 'temporarily blocked') { return 'Temporary' }
    if ($Text -match '(?im)^\s*PIN:\s*(blocked|0 attempts? remaining)') { return 'Blocked' }
    if ($Text -match 'must be changed|change required|force PIN change:\s*(yes|true)') { return 'Required' }
    if ($Text -match '(?im)^\s*(FIDO2?|PIN):\s*disabled') { return 'Disabled' }
    $fields = @($Text -split '\r?\n' | Where-Object { $_ -match '^\s*(?:FIDO2? )?PIN:' })
    if ($fields.Count -ne 1) { return 'Unknown' }
    switch -Regex (($fields[0] -split ':',2)[1].Trim()) {
        '^Not set$' { 'Unset' }
        '^(Set|[1-9]\d* attempt(\(s\)|s)? remaining)$' { 'Set' }
        default { 'Unknown' }
    }
}

function Get-PFYubiStatus {
    param($Tool, $Expected, [switch]$Rescan, [switch]$Quiet)
    if (!$Tool) { $Tool = Get-PFYubiTool }
    if (!$Tool) { return }
    if ($Expected -and ($Expected.Tool.Path -cne $Tool.Path -or $Expected.Tool.Version -ne $Tool.Version)) {
        Write-PFYubiProblem Identity
        return
    }
    while ($true) {
        $inventory = Get-PFYubiInventory $Tool
        if (!$inventory) { return }
        $keys = $inventory.Devices
        if ($keys.Denied -contains $true) { Write-PFYubiProblem Denied; return }
        if ($keys.Count -eq 1) { break }
        if ($keys.Count -gt 1) { Write-Host 'Several keys detected. Unplug all but the intended USB key.' }
        elseif (!$Rescan) { Write-PFYubiProblem MissingKey }
        if (!$Rescan) { return }
        $answer = Read-Host 'Plug in the YubiKey you want to set up. Press Enter to check again, or Q to quit'
        if ($null -eq $answer -or $answer -ne '') { Write-Host 'Stopped. Resume with yubi setup.'; return }
    }
    $key = $keys[0]
    if (!$Quiet) { Show-PFYubiDevice $key }
    if (!$key.Serial -or ($Expected -and ($key.Serial -cne $Expected.Serial -or $key.Model -cne $Expected.Model -or
        $key.Firmware -cne $Expected.Firmware -or $key.Interfaces -cne $Expected.Interfaces))) {
        Write-PFYubiProblem Identity
        return
    }
    $info = Invoke-PFYubiDevice $Tool Info $key.Serial
    if (!$info.Success) { Write-PFYubiProblem $info.Kind; return }
    foreach ($field in @('Device type','Serial number','Firmware version')) {
        $value = @($info.Text -split '\r?\n' | Where-Object { $_ -match "^$field\:" })
        $expectedField = switch ($field) {
            'Device type' { $key.Model }
            'Serial number' { $key.Serial }
            'Firmware version' { $key.Firmware }
        }
        if ($value.Count -ne 1 -or ($value[0] -split ':',2)[1].Trim() -cne $expectedField) {
            Write-PFYubiProblem Identity
            return
        }
    }
    if ($Rescan) { Write-Host '3/4  Checking your FIDO PIN…' }
    if ($key.Interfaces -notmatch '(^|\+)FIDO(\+|$)') { Write-PFYubiProblem Disabled; return }
    if (!(Test-PFYubiAccess -Quiet:$Quiet)) { return }
    $fido = Invoke-PFYubiDevice $Tool Fido $key.Serial
    if (!$fido.Success) { Write-PFYubiProblem $fido.Kind; return }
    $state = Get-PFYubiPinState $fido.Text
    if (!$Quiet) {
        switch ($state) {
            Set { Write-Host 'Your key already has a FIDO PIN.' }
            Unset { Write-Host 'No FIDO PIN is set.' }
            default { Write-PFYubiProblem $state }
        }
    }
    $details = $info.Text + "`n" + $fido.Text
    $ordinary = $key.Model -match '^(YubiKey 5(C|Ci)?( NFC| Nano)?|Security Key( C)?( NFC)?( by Yubico)?)$' -and
        $key.Firmware -match '^5\.' -and $details -notmatch 'FIPS|shared PIN|PIN is shared|fingerprints:|Bio Series'
    $key | Add-Member -NotePropertyMembers @{
        Tool=$Tool; Pin=$state; Ordinary=$ordinary
        ResetBlocked=($details -match '(?im)reset (is )?(blocked|disabled)|cannot perform FIDO reset|blocked reset|reset.*PIV')
        NoSlots=($fido.Text -match '(?im)^Credential storage remaining:\s*0\s*$')
    }
    return $key
}

function Test-PFYubiChange {
    param($Key)
    if (!$Key) { return $false }
    if (!$Key.Ordinary) {
        Write-Host 'Unsupported or special model. A PIN or reset may affect PIV or FIPS attestation. Check the model-specific Yubico instructions.'
        return $false
    }
    return $true
}

function Confirm-PFYubiIdentity {
    param($Key,[switch]$Reset)
    $current = Get-PFYubiStatus -Expected $Key -Quiet
    if (!(Test-PFYubiChange $current)) { return $false }
    if ($current.Pin -ne $Key.Pin -or ($Reset -and $current.ResetBlocked) -or $current.NoSlots -ne $Key.NoSlots) {
        Write-Host 'Device state changed. Check yubi status before continuing.'
        return $false
    }
    return $true
}

function Invoke-PFYubiPin {
    param($Key)
    if (!$Key) { $Key = Get-PFYubiStatus }
    if (!(Test-PFYubiChange $Key) -or $Key.Pin -notin 'Set','Unset','Required') { return $false }
    if (!(Confirm-PFYubiIdentity $Key)) { return $false }
    Write-Host 'Follow the secure prompts from YubiKey Manager. Use your current PIN if asked.'
    $result = Invoke-PFYubiDevice $Key.Tool Pin $Key.Serial
    if (!$result.Success) {
        Write-PFYubiProblem $result.Kind
        Write-Host 'PIN update unverified. No retry. Check yubi status.'
        return $false
    }
    $after = Get-PFYubiStatus -Expected $Key -Quiet
    if (!$after -or $after.Pin -ne 'Set') {
        Write-Host 'YubiKey Manager finished the PIN operation. Verification incomplete. Check yubi status.'
        return $false
    }
    Write-Host 'FIDO PIN updated.'
    return $true
}

function Invoke-PFYubiSetup {
    Write-Host '1/4  Checking for YubiKey Manager…'
    $tool = Get-PFYubiTool -OfferInstall
    if (!$tool) { return }
    Write-Host '2/4  Checking connected keys…'
    $key = Get-PFYubiStatus -Tool $tool -Rescan
    if (!$key -or $key.Pin -notin 'Set','Unset') { return }
    if ($key.Pin -eq 'Unset') {
        if (!(Test-PFYubiChange $key)) { return }
        if (!(Confirm-PFYubi 'Create a FIDO PIN now?')) {
            Write-Host "Your key is connected. Run yubi pin when you’re ready."
            return
        }
        if (!(Invoke-PFYubiPin $key)) { return }
    } else {
        $checked = Get-PFYubiStatus -Expected $key -Quiet
        if (!$checked -or $checked.Pin -ne 'Set') { Write-Host 'Setup incomplete. Check yubi status.'; return }
    }
    Write-Host '4/4  YubiKey detected. FIDO PIN set. You can now register this key with a service.'
    Write-Host 'Each service needs its own registration.'
}
