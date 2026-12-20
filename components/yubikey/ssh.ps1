# All paths are local. The operating system and OpenSSH own every private prompt.
function Select-PFYubiPair {
    param($Tools,$Folder)
    $pairs = @(
        foreach ($pub in Get-PFYubiPublicFiles $Folder) {
            $pair = Get-PFYubiPair $Tools ($pub -creplace '\.pub$','')
            if (!$pair) { continue }
            if (!$pair.Complete) { Write-Host "$($pair.Name) has no safe matching handle. Review the pair."; continue }
            $pair
        }
    )
    if ($pairs.Count) {
        Write-Host 'I found an SSH security key on this computer. Test it, create another, or cancel?'
        for ($i=0; $i -lt $pairs.Count; $i++) {
            $p = $pairs[$i]
            Write-Host "  $($i+1)  $($p.Name)  $($p.Key.Type)  $($p.Key.Fingerprint)"
        }
        $choice = Read-Host '[T] Test existing, [C] Create another, [S] Select by name, [Q] Cancel'
        if ($choice -eq 't') {
            $number = if ($pairs.Count -gt 1) { Read-Host 'Key number' } else { '1' }
            if ($number -match '^[1-9]\d{0,4}$' -and [int]$number -le $pairs.Count) { return $pairs[([int]$number - 1)] }
            Write-Host 'No matching key selected.'
            return
        }
    } else {
        Write-Host "No complete SSH security-key pair found in this account’s .ssh folder."
        $choice = Read-Host '[S] Select a local pair by name, [C] Create a key, [Q] Cancel'
    }
    if ($choice -eq 'c') { return 'Create' }
    if ($choice -eq 's') {
        $file = Read-Host 'Existing filename relative to .ssh (subfolders allowed)'
        $path = Get-PFYubiNamedHandle $Folder $file
        if ($path) { return Get-PFYubiPair $Tools $path }
        Write-Host 'Choose a complete, plain security-key pair within .ssh.'
    }
}

function Request-PFYubiPair {
    param($Tools,$Folder,$Key)
    $modern = [version]$Key.Firmware -ge [version]'5.2.3'
    $ed = $modern -and 'sk-ssh-ed25519@openssh.com' -cin $Tools.Types
    $ec = 'sk-ecdsa-sha2-nistp256@openssh.com' -cin $Tools.Types
    if (!$ed -and !$ec) { Write-Host 'No compatible hardware-backed SSH algorithm. Check OpenSSH and the key firmware.'; return }
    $label = Read-Host 'What is this key for? Enter a short label [work-laptop]'
    if ($label -eq '') { $label = 'work-laptop' }
    $handle = Get-PFYubiHandlePath $Folder $label
    if (!$handle) {
        Write-Host 'Unsafe label or a file already exists. Use a new short name with letters, digits, underscores or hyphens.'
        return
    }
    $algorithm = if ($ed) { 'ed25519-sk' } else { 'ecdsa-sk' }
    if ($ed -and $ec) {
        $choice = Read-Host 'Algorithm [Enter] ed25519-sk, [E] ecdsa-sk, [Q] Cancel'
        if ($choice -eq 'e') { $algorithm = 'ecdsa-sk' }
        elseif ($choice -ne '') { return }
    }
    Write-Host 'This computer and my YubiKey (default). Both the private handle and the key are needed.'
    Write-Host 'Keep a protected backup of the handle. An empty stored-passkey list is normal.'
    $resident = $false
    if ($modern -and !$Key.NoSlots) {
        Write-Host 'Carry it on my YubiKey. A resident key uses a storage slot and a FIDO PIN.'
        Write-Host 'Another compatible computer can retrieve its handle later.'
        $choice = Read-Host 'Use it on another computer without copying a file? [y/N] or Q to cancel'
        if ($choice -notin '','y','yes','n','no') { return }
        $resident = $choice -in 'y','yes'
    } else {
        Write-Host 'Resident storage unavailable. It requires compatible firmware (5.2.3+) and a free slot.'
    }
    $mode = if ($resident) { 'resident' } else { 'non-resident' }
    Show-PFYubiDevice $Key
    Write-Host "  $algorithm · $mode · verification and touch required"
    Write-Host "  Public file      $(Format-PFYubiPath $handle).pub"
    Write-Host "  Private handle   $(Format-PFYubiPath $handle)"
    Write-Host 'The label grants no access. An optional file passphrase is separate from the YubiKey PIN.'
    if (!(Confirm-PFYubi 'Create this SSH key now?')) { return }
    if (!(Confirm-PFYubiIdentity $Key)) { return }
    Write-Host 'Choose the external security key. Enter its PIN and touch it when asked.'
    Write-Host 'Decline any request to overwrite an existing file or credential.'
    New-PFYubiPair $Tools $Folder $label $handle $algorithm $resident
}

function Invoke-PFYubiSsh {
    Write-Host "Your YubiKey will approve SSH sign-ins. We’ll check this computer first. No server will be changed."
    Write-Host 'Checking OpenSSH and your YubiKey…'
    $tools = Get-PFYubiSshTools
    if (!$tools.Success) {
        switch ($tools.Kind) {
            Conflict { Write-Host 'Conflicting SSH clients. Use one native OpenSSH distribution. Check Git, WSL and PATH.' }
            Provider { Write-Host 'OpenSSH security-key support unavailable. Check the FIDO helper, provider and supported key types.' }
            Version  { Write-Host 'Use native Windows OpenSSH 8.9+ or Linux OpenSSH 8.4+ with FIDO support.' }
            default  { Write-Host 'Check the installation and publisher of ssh and ssh-keygen from one trusted OpenSSH distribution.' }
        }
        return
    }
    $folder = Get-PFYubiSshFolder
    if (!$folder) { Write-Host 'Check your account and .ssh folder. Avoid sudo, linked directories and other user profiles.'; return }
    Write-Host "Current account’s SSH folder     $(Format-PFYubiPath $folder)"
    $key = Get-PFYubiStatus
    if (!(Test-PFYubiChange $key)) { return }
    if ($key.Pin -ne 'Set') {
        if ($key.Pin -eq 'Unset') { Write-Host 'Set a FIDO PIN with yubi pin first.' }
        return
    }
    Write-Host 'Disconnect other authenticators. OpenSSH cannot select a key by its YubiKey serial.'
    if ($tools.NativeWindows) { Write-Host 'Choose the external USB security key in Windows, not Windows Hello.' }
    $selection = Select-PFYubiPair $tools $folder
    if (!$selection) { Write-Host 'No key selected. Nothing created.'; return }
    if (!(Confirm-PFYubi 'Is this your account with only the intended USB key connected?')) { return }
    $new = $selection -eq 'Create'
    if ($new) {
        $pair = Request-PFYubiPair $tools $folder $key
        if (!$pair) { return }
        Write-Host 'Key files created.'
    } else {
        if ($selection.Key.Type -cnotin $tools.Types) { Write-Host 'This OpenSSH client cannot test the selected key type.'; return }
        Write-Host 'OpenSSH may ask for the local file passphrase to check this pair.'
        $pair = Get-PFYubiPair $tools $selection.Handle -Derive
        if (!$pair -or $pair.Key.Line -cne $selection.Key.Line) {
            Write-Host 'Could not match the handle to the selected public key. Signing not verified.'
            return
        }
    }
    Write-Host "Fingerprint           $($pair.Key.Fingerprint)"
    Write-Host "Public key to share   $(Format-PFYubiPath $pair.Public)"
    Write-Host "Private file to keep  $(Format-PFYubiPath $pair.Handle)"
    Write-Host 'Server access         Unchanged and untested.'
    $verified = $false
    if ((Confirm-PFYubi 'Test this key here? You may need to touch it again.') -and (Confirm-PFYubiIdentity $key)) {
        $verified = Test-PFYubiSignature $tools $pair
    }
    if ($verified) {
        Write-Host 'SSH key verified on this computer.'
        Write-Host 'Register the public key with the server or service if needed.'
    } elseif ($new) {
        Write-Host 'Key files created. Signing not verified. Run yubi ssh and choose Test existing.'
    } else {
        Write-Host 'Signing not verified. Files preserved. Run yubi ssh to test again.'
    }
    if (Confirm-PFYubi 'Show the public key line?') { Write-Host $pair.Key.Line }
}
