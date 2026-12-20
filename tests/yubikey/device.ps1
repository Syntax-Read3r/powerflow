$writes = 'fido (reset|access)'
$first = 'YubiKey 5 NFC (5.7.2) [OTP+FIDO+CCID] Serial: 12345678'
$second = 'YubiKey 5 NFC (5.7.2) [OTP+FIDO+CCID]'
Reset-Fixture
$sim.Installed='Missing'
Assert-Yubi ((Invoke-Scenario {yubi status}) -match 'yubi setup' -and !$sim.SetupCount) 'Y03 no implicit install'
$sim.Installed='Ok'
$sim.Access=$false
Assert-Yubi ((Invoke-Scenario {yubi setup}) -match 'denied' -and !(Count-Calls 'fido')) 'Y03 permissions'
Reset-Fixture
$sim.Lists.Enqueue("$first`n$second`nYubiKey [FIDO] <access denied>")
$out = Invoke-Scenario {yubi list}
Assert-Yubi ($out -match '…5678' -and $out -match 'serial unavailable' -and $out -match 'access denied') 'Y04 complete list'
foreach ($line in "$first`n$second",$second,'YubiKey [FIDO] <access denied>','') {
    Reset-Fixture
    $sim.Lists.Enqueue($line)
    $null = Invoke-Scenario {yubi pin}
    Assert-Yubi (!(Count-Calls $writes)) 'Y04 ambiguous key'
}
foreach ($state in 'PIN: Not set','PIN: Set',"NOTE: The FIDO PIN is disabled and must be changed`nPIN: 3 attempt(s) remaining") {
    Reset-Fixture
    $sim.Pin = $state
    $out = Invoke-Scenario {yubikey pin}
    Assert-Yubi ($out -match 'FIDO PIN updated' -and (Count-Calls '^--device 12345678 fido access change-pin$') -eq 1 -and
        (Count-Calls $writes) -eq 1 -and $sim.Scans -eq 3) 'Y05 guarded PIN operation'
}
foreach ($failure in 'Cancelled','Failed','Denied') {
    Reset-Fixture
    $sim.PinResult = $failure
    $out = Invoke-Scenario {yubi pin}
    Assert-Yubi ($out -notmatch 'PIN updated' -and (Count-Calls $writes) -eq 1) 'Y06 no retry'
}
foreach ($preview in @({yubi reset --dry-run},{yubikey reset --dry-run})) {
    Reset-Fixture
    $out = (Invoke-Scenario $preview) -replace '\s+',' '
    Assert-Yubi ($out -match 'permanently erases' -and $out -match 'hardware-backed SSH keys' -and
        $out -match 'FIDO2 and U2F' -and !(Count-Calls $writes) -and !$sim.Prompts.Count) 'Y07 passive preview'
}
Reset-Fixture
$out = Invoke-Scenario {yubi reset} @('')
Assert-Yubi ($out -match 'Cancelled' -and !(Count-Calls $writes)) 'Y07 decline'
foreach ($reset in @({yubi reset},{yubikey reset})) {
    Reset-Fixture
    $out = Invoke-Scenario $reset @('y','y')
    Assert-Yubi ($out -match 'FIDO reset complete. New PIN set' -and $out -match 'permanently erases' -and
        (Count-Calls '^--device 12345678 fido reset$') -eq 1 -and (Count-Calls 'change-pin') -eq 1 -and
        $sim.Commands.Where({$_.Mode -eq 'Terminal'}).Count -eq 2 -and $sim.Scans -eq 5) 'Y08 reset followed by verified PIN'
}
Reset-Fixture
$out = Invoke-Scenario {yubi reset} @('y','')
Assert-Yubi ($out -match 'No new PIN was set' -and (Count-Calls $writes) -eq 1) 'Y09 optional PIN'
Reset-Fixture
$sim.PinResult = 'Failed'
$out = Invoke-Scenario {yubi reset} @('y','y')
Assert-Yubi ($out -match 'FIDO reset complete. New PIN unverified' -and $out -match 'yubi pin') 'Y09 separate results'
foreach ($failure in 'Timeout','Cancelled','Failed','Blocked') {
    Reset-Fixture
    $sim.ResetResult = $failure
    $out = Invoke-Scenario {yubi reset} @('y')
    Assert-Yubi ($out -match 'result unknown' -and (Count-Calls $writes) -eq 1) 'Y10 uncertain reset'
}
foreach ($field in 'Version','Model','Info','Pin') {
    Reset-Fixture
    $sim[$field] = @{Version='5.9.1';Model='YubiKey Bio';Info='FIDO reset blocked';Pin='PIN: unexpected'}[$field]
    $null = Invoke-Scenario {yubi reset}
    Assert-Yubi (!(Count-Calls $writes)) "Y11 restricted $field"
}
Reset-Fixture
$sim.Model = 'YubiKey 5 FIPS'
$null = Invoke-Scenario {yubi pin}
Assert-Yubi (!(Count-Calls $writes)) 'Y11 FIPS'
Reset-Fixture
$sim.SwapAt=3
$out = Invoke-Scenario {yubi reset} @('y')
Assert-Yubi ($out -match 'result unknown' -and (Count-Calls $writes) -eq 1) 'Y10 lost key after reset'
Reset-Fixture
$sim.SwapAt=2
$out = Invoke-Scenario {yubi reset} @('y')
Assert-Yubi ($out -match 'same USB key' -and !(Count-Calls $writes)) 'Y04 swap before reset'
foreach ($errorKind in 'Denied','Disabled','Unsupported','MissingKey','Failed') {
    Reset-Fixture
    $sim.StatusError=$errorKind
    $out = Invoke-Scenario {yubi setup}
    Assert-Yubi ($out -notmatch '4/4|No FIDO PIN' -and !(Count-Calls $writes)) "Y18 $errorKind"
}
Reset-Fixture
$sim.Installed='Missing'
$sim.Pin='PIN: Not set'
$sim.Lists.Enqueue('')
$sim.Lists.Enqueue("$first`n$second")
$out = Invoke-Scenario {yubikey setup} @('y','','','y')
Assert-Yubi ($sim.SetupCount -eq 1 -and (Count-Calls $writes) -eq 1 -and $out -match '4/4' -and $out -match 'Several keys') 'Y13/Y16 first setup'
$null = Invoke-Scenario {yubi setup}
Assert-Yubi ($sim.SetupCount -eq 1 -and (Count-Calls $writes) -eq 1 -and $sim.Prompts.Count -eq 4) 'Y17 rerun'
foreach ($kind in 'Conflict','Untrusted','Failed') {
    Reset-Fixture
    $sim.Installed = $kind
    $null = Invoke-Scenario {yubi setup}
    Assert-Yubi (!$sim.SetupCount -and !$sim.Scans) 'Y14 no replacement'
}
foreach ($kind in 'Decline','Unavailable','Offline','Denied','Broken') {
    Reset-Fixture
    $sim.Installed='Missing'
    if ($kind -eq 'Unavailable') { $sim.Unavailable=$true; $out = Invoke-Scenario {yubi setup} }
    elseif ($kind -eq 'Decline') { $out = Invoke-Scenario {yubi setup} @('') }
    else {
        if ($kind -eq 'Broken') { $sim.Version='unknown' } else { $sim.Install=$kind }
        $out = Invoke-Scenario {yubi setup} @('y')
    }
    Assert-Yubi (!$sim.Scans -and $sim.SetupCount -eq [int]($kind -notin 'Decline','Unavailable') -and $out -notmatch '4/4') "Y15 $kind"
}
Reset-Fixture
$sim.Lists.Enqueue('')
$out = Invoke-Scenario {yubi setup} @('q')
Assert-Yubi ($out -match 'Resume' -and !(Count-Calls $writes)) 'Y16 quit'
foreach ($field in 'SwapAt','ChangeAt') {
    Reset-Fixture
    $sim.Pin='PIN: Not set'
    $sim[$field]=2
    $null = Invoke-Scenario {yubi setup} @('y')
    Assert-Yubi (!(Count-Calls $writes)) 'Y16 revalidation'
}
foreach ($state in 'PIN: Blocked','PIN: Not set','PIN: unknown','PIN is temporarily blocked',
    "PIN: Not set`nPIN: Set",'PIN: Disabled','PIN change required') {
    Reset-Fixture
    $sim.Pin=$state
    $answers = @()
    if ($state -eq 'PIN: Not set') { $answers=@('n') }
    $out = Invoke-Scenario {yubi setup} $answers
    Assert-Yubi (!(Count-Calls $writes) -and $out -notmatch '4/4|reset') 'Y18 leave state alone'
}
Reset-Fixture
$sim.SwapAt=3
$sim.Pin='PIN: Not set'
$out = Invoke-Scenario {yubi setup} @('y')
Assert-Yubi ($out -match 'Verification incomplete' -and (Count-Calls $writes) -eq 1) 'Y18 partial outcome'
Write-Host 'Help, setup, PIN and reset scenarios passed.'
