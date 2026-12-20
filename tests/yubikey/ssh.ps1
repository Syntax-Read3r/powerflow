$folder = Join-Path $fixture '.ssh'
foreach ($kind in 'Conflict','Missing','Provider','Version') {
    Reset-Fixture
    $sim.SshError=$kind
    $out = Invoke-Scenario {yubikey ssh}
    Assert-Yubi (!$sim.Scans -and !$sim.Commands.Count -and $out -match 'OpenSSH') "Y19 $kind"
}
Reset-Fixture
$sim.Pin='PIN: Not set'
Assert-Yubi ((Invoke-Scenario {yubi ssh}) -match 'yubi pin' -and !(Test-Path -LiteralPath $folder)) 'Y19 setup missing'
Reset-Fixture
$out = Invoke-Scenario {yubi ssh} @('q')
Assert-Yubi (!(Test-Path -LiteralPath $folder)) 'Y19 cancel no files'
Reset-Fixture
$out = Invoke-Scenario {yubikey ssh} @('c','y','work','','','y','y','')
$handle = Join-Path $folder 'work-sk'
Assert-Yubi ($out -match 'SSH key verified on this computer' -and $sim.Verified -and
    $out -match 'Public key to share' -and $out -match 'Private file to keep' -and $out -match 'SHA256:' -and
    $out -notmatch 'sk-ssh-ed25519@openssh.com ' -and (Count-Calls '^-t ed25519-sk -O verify-required -C work -f ') -eq 1 -and
    !(Count-Calls 'resident|--force|--pin|check-novalidate| -K|reset|change-pin')) 'Y21 computer-bound creation and proof'
Assert-Yubi ((Count-Calls '^-Y sign -f .*work-sk -n powerflow-yubi-ssh ') -eq 1 -and
    (Count-Calls '^-Y verify -f .* -I powerflow-local -n powerflow-yubi-ssh -s ') -eq 1 -and
    !$sim.Commands.Where({$_.Local -and $_.File -notin 'fake-ssh','fake-keygen'}).Count) 'Y24 fixed operation list'
if ($IsWindows) {
    $acl = Get-Acl -LiteralPath $handle
    Assert-Yubi ($acl.AreAccessRulesProtected -and $acl.Access.Count -eq 1) 'Y24 private ACL'
} else {
    Assert-Yubi ([int][IO.File]::GetUnixFileMode($handle) -eq 384) 'Y24 private mode'
}
$custom = Join-Path $folder 'custom pair'
[IO.File]::Move($handle,$custom)
[IO.File]::Move("$handle.pub","$custom.pub")
[IO.File]::WriteAllText((Join-Path $folder 'unrelated.pub'),'ssh-ed25519 unrelated')
Reset-Fixture
$sim.Pin="PIN: Set`nCredential storage remaining: 0"
$out = Invoke-Scenario {yubi ssh} @('t','y','y','y')
Assert-Yubi ($out -match 'custom pair.pub' -and $out -notmatch 'unrelated' -and
    $out.Contains((New-FakePublic)) -and $sim.Verified -and !(Count-Calls '^-t|reset')) 'Y20 existing custom key'
Reset-Fixture
$out = Invoke-Scenario {yubi ssh} @('s','custom pair.pub','y','n','n')
Assert-Yubi ($out -match 'Signing not verified' -and !(Count-Calls '^-Y')) 'Y20 manual choice'
foreach ($failure in 'Failed','WrongChallenge','Cancelled','Unsupported') {
    Reset-Fixture
    $sim.Proof = $failure
    $out = Invoke-Scenario {yubikey ssh} @('t','y','y','n')
    Assert-Yubi ($out -match 'Signing not verified' -and $out -notmatch 'SSH key verified' -and
        [IO.File]::ReadAllText($custom) -ceq 'PRIVATE-CANARY' -and
        ![IO.Directory]::GetDirectories($folder,'.powerflow-*').Count) "Y23 $failure"
}
Reset-Fixture
$sim.Mismatch=$true
$out = Invoke-Scenario {yubi ssh} @('t','y')
Assert-Yubi ($out -match 'Could not match' -and !(Count-Calls '^-Y')) 'Y23 mismatch'
Reset-Fixture
$sim.InvalidPublic=$true
$out = Invoke-Scenario {yubi ssh} @('q')
Assert-Yubi ($out -match 'No complete') 'Y23 invalid public file'
foreach ($label in 'CON','aux','../unsafe','bad/path','-f','.','abc.','a b','lpt1','this-name-is-too-long-to-be-safe-as-a-file-label') {
    Assert-Yubi (!(Get-PFYubiHandlePath $folder $label)) "Y22 unsafe label"
}
$partial = Join-Path $folder 'partial-sk.pub'
[IO.File]::WriteAllText($partial,(New-FakePublic))
Reset-Fixture
$out = Invoke-Scenario {yubi ssh} @('c','y','partial')
Assert-Yubi ($out -match 'no safe matching handle' -and $out -match 'Unsafe label' -and !(Count-Calls '^-t')) 'Y22 incomplete pair'
Reset-Fixture
$sim.SwapAt=2
$null = Invoke-Scenario {yubi ssh} @('c','y','swapped','','','y')
Assert-Yubi (!(Count-Calls '^-t')) 'Y22 device swap'
Reset-Fixture
$out = Invoke-Scenario {yubi ssh} @('c','y','decline','','y','')
Assert-Yubi (!(Count-Calls '^-t')) 'Y21 default decline'
$ids = foreach ($label in 'carry','carry2') {
    Reset-Fixture
    $out = Invoke-Scenario {yubikey ssh} @('c','y',$label,'','y','y','n','n')
    $enrol = $sim.Commands.Where({$_.Line -match '^-t '})
    Assert-Yubi ($enrol.Count -eq 1 -and $enrol[0].Line -match 'verify-required .* -O resident -O application=ssh:powerflow-[a-f0-9]{32}$' -and
        $out -match 'Key files created. Signing not verified' -and !(Count-Calls '^-Y')) 'Y21 resident storage'
    $enrol[0].Args[-1]
}
Assert-Yubi ($ids.Count -eq 2 -and $ids[0] -cne $ids[1]) 'Y21 fresh application'
Reset-Fixture
$sim.Firmware='5.1.0'
$out = Invoke-Scenario {yubi ssh} @('c','y','older','y','n','n')
Assert-Yubi ($out -match 'Resident storage unavailable' -and (Count-Calls '^-t ecdsa-sk') -eq 1 -and
    !(Count-Calls ' -O resident')) 'Y21 explicit compatible fallback'
if ($IsLinux) {
    $null = [IO.File]::CreateSymbolicLink((Join-Path $folder 'link-sk'),$custom)
    $null = [IO.File]::CreateSymbolicLink((Join-Path $folder 'link-sk.pub'),"$custom.pub")
    Assert-Yubi (!(Get-PFYubiHandlePath $folder 'link') -and !(Get-PFYubiNamedHandle $folder 'link-sk')) 'Y22 symlinks'
}
Reset-Fixture
$sim.Race=Join-Path $folder 'race-sk.pub'
$out = Invoke-Scenario {yubi ssh} @('c','y','race','','','y')
Assert-Yubi ([IO.File]::ReadAllText($sim.Race) -ceq 'pre-existing' -and $out -match 'partial files' -and
    (Count-Calls '^-t') -eq 1 -and $out -notmatch 'SSH key verified') 'Y22 no overwrite on race'
Reset-Fixture
$sim.Enrol='Cancelled'
$out = Invoke-Scenario {yubi ssh} @('c','y','stopped','','y','y')
Assert-Yubi ($out -match 'credential may already exist' -and $out -match 'partial files' -and
    (Count-Calls '^-t') -eq 1 -and !(Count-Calls '^-Y|reset') -and
    [IO.Directory]::GetDirectories($folder,'.powerflow-*').Count -eq 2) 'Y22 preserve partial work'
