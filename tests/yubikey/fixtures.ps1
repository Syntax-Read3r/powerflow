# No subprocess is ever launched for a device, package manager or SSH test.
function Reset-Fixture {
    $script:sim = @{
        Commands = [Collections.Generic.List[object]]::new()
        Prompts = [Collections.Generic.List[string]]::new()
        Answers = [Collections.Generic.Queue[string]]::new()
        Terminal=$true; Access=$true; Installed='Ok'; Version='5.9.2'; Install='Ok'
        Model='YubiKey 5 NFC'; Firmware='5.7.2'; Serial='12345678'; Scans=0
        Pin='PIN: 8 attempt(s) remaining'; Lists=[Collections.Generic.Queue[string]]::new()
        SetupCount=0; PinResult='Ok'; ResetResult='Ok'; Proof='Ok'; Enrol='Ok'
    }
}

function Read-Host {
    param($Prompt)
    $sim.Prompts.Add($Prompt)
    if (!$sim.Answers.Count) { $sim.Unexpected = $true; throw 'Unexpected prompt' }
    $sim.Answers.Dequeue()
}

function Invoke-Scenario {
    param([scriptblock]$Action, [string[]]$Answers)
    foreach ($answer in $Answers) { $sim.Answers.Enqueue($answer) }
    $out = (& $Action *>&1 | Out-String -Width 300)
    if ($sim.Unexpected -or $sim.Error -or $sim.Answers.Count -or $out.Contains($fixture) -or $out -match 'SENSITIVE-MARKER|12345678|PRIVATE-CANARY|Operation stopped\.') {
        throw "Scenario failed at $($MyInvocation.ScriptLineNumber). Check prompts, calls and public output."
    }
    return $out
}

function Test-PFYubiTerminal { return $sim.Terminal }
function Test-PFYubiAccess {
    if (!$sim.Access) { Write-Host 'Access denied. Check administrator rights.' }
    return $sim.Access
}
function Get-PFYubiHome { return $fixture }
function Resolve-PFYubiExecutable {
    $sim.ResolveCount++
    New-PFYubiResult $sim.Installed -Path (Join-Path $fixture 'fake-ykman')
}
function Get-PFYubiPackage {
    if (!$sim.Unavailable) { [pscustomobject]@{Manager='fake';Package='fake-cli';Description='Verified fake source'} }
}
function Install-PFYubiPackage {
    $sim.SetupCount++
    if ($sim.Install -eq 'Ok') { $sim.Installed = 'Ok' }
    New-PFYubiResult $sim.Install
}
function Get-PFYubiSshDistribution {
    if ($sim.SshError) { return New-PFYubiResult $sim.SshError }
    [pscustomobject]@{Success=$true;Ssh='fake-ssh';Keygen='fake-keygen';Minimum=[version]'8.4';NativeWindows=$false}
}

function New-FakePublic {
    param($Type='sk-ssh-ed25519@openssh.com',[byte]$Value=88)
    $bytes = [byte[]](@(0,0,0,$Type.Length) + [Text.Encoding]::ASCII.GetBytes($Type) + @($Value,9,9))
    "$Type $([Convert]::ToBase64String($bytes))"
}

function Invoke-PFYubiProcess {
    param($File,[string[]]$Arguments,$Mode='Read',[byte[]]$Bytes,[switch]$OpenSsh)
    $line = $Arguments -join ' '
    $sim.Commands.Add([pscustomobject]@{File=$File;Args=$Arguments;Line=$line;Mode=$Mode;Local=$OpenSsh.IsPresent})
    if ($OpenSsh) {
        switch -CaseSensitive ($Arguments[0]) {
            '-V' { return New-PFYubiResult Ok 'OpenSSH_9.8p1' }
            '-Q' { return New-PFYubiResult Ok "sk-ssh-ed25519@openssh.com`nsk-ecdsa-sha2-nistp256@openssh.com`nssh-rsa" }
            '-lf' {
                $public = ConvertFrom-PFYubiPublic ([IO.File]::ReadAllText($Arguments[1]))
                if (!$public -or $sim.InvalidPublic) { return New-PFYubiResult Failed }
                return New-PFYubiResult Ok "256 $($public.Fingerprint) SENSITIVE-MARKER (ED25519-SK)"
            }
            '-y' {
                if ($sim.Mismatch) { return New-PFYubiResult Ok (New-FakePublic -Value 33) }
                $line = [IO.File]::ReadAllText("$($Arguments[2]).pub").Split(' ')
                return New-PFYubiResult Ok "$($line[0]) $($line[1]) other-comment"
            }
            '-t' {
                $path = $Arguments[7]
                $type = if ($Arguments[1] -eq 'ecdsa-sk') { 'sk-ecdsa-sha2-nistp256@openssh.com' } else { 'sk-ssh-ed25519@openssh.com' }
                [IO.File]::WriteAllText($path,'PRIVATE-CANARY')
                if ($sim.Enrol -eq 'Ok') { [IO.File]::WriteAllText("$path.pub","$(New-FakePublic $type) SENSITIVE-MARKER") }
                if ($sim.Race) { [IO.File]::WriteAllText($sim.Race,'pre-existing') }
                return New-PFYubiResult $sim.Enrol
            }
            '-Y' {
                if ($Arguments[1] -eq 'sign') {
                    if ($sim.Proof -in 'Cancelled','Unsupported') { return New-PFYubiResult $sim.Proof }
                    $path = $Arguments[-1]
                    $sim.Challenge = [IO.File]::ReadAllBytes($path)
                    [IO.File]::WriteAllText("$path.sig",'fake-signature')
                    if ($sim.Proof -eq 'WrongChallenge') { $sim.Challenge[0] = $sim.Challenge[0] -bxor 1 }
                    return New-PFYubiResult Ok
                }
                if ($Arguments[1] -eq 'verify') {
                    $sim.Allowed = [IO.File]::ReadAllText($Arguments[3])
                    $sim.Verified = $Mode -eq 'Verify' -and $Bytes.Length -eq 64 -and
                        [Linq.Enumerable]::SequenceEqual([byte[]]$Bytes,[byte[]]$sim.Challenge) -and
                        $sim.Allowed -ceq "powerflow-local $(New-FakePublic)`n" -and
                        [IO.File]::ReadAllText($Arguments[-1]) -eq 'fake-signature'
                    if (!$sim.Verified) { return New-PFYubiResult Failed }
                    return New-PFYubiResult $sim.Proof
                }
            }
        }
    }
    switch -Regex ($line) {
        '^-v$' { return New-PFYubiResult Ok "YubiKey Manager (ykman) version: $($sim.Version)" }
        '^list$' {
            $sim.Scans++
            if ($sim.Lists.Count) { return New-PFYubiResult Ok $sim.Lists.Dequeue() }
            if ($sim.SwapAt -and $sim.Scans -ge $sim.SwapAt) { $sim.Serial = '88884444' }
            return New-PFYubiResult Ok "$($sim.Model) ($($sim.Firmware)) [OTP+FIDO+CCID] Serial: $($sim.Serial)"
        }
        '^--device \d+ info$' {
            return New-PFYubiResult Ok "Device type: $($sim.Model)`nSerial number: $($sim.Serial)`nFirmware version: $($sim.Firmware)`n$($sim.Info)"
        }
        '^--device \d+ fido info$' {
            if ($sim.StatusError) { return New-PFYubiResult $sim.StatusError }
            if ($sim.ChangeAt -eq $sim.Scans) { $sim.Pin = 'PIN: Set' }
            return New-PFYubiResult Ok $sim.Pin
        }
        '^--device \d+ fido access change-pin$' {
            if ($sim.PinResult -eq 'Ok') { $sim.Pin = 'PIN: Set' }
            return New-PFYubiResult $sim.PinResult 'SENSITIVE-MARKER'
        }
        '^--device \d+ fido reset$' {
            if ($sim.ResetResult -eq 'Ok') { $sim.Pin = 'PIN: Not set' }
            return New-PFYubiResult $sim.ResetResult 'SENSITIVE-MARKER'
        }
    }
    $sim.Error = $true
    throw 'Unexpected native command'
}

function Count-Calls([string]$Pattern) {
    @($sim.Commands | Where-Object { $_.Line -cmatch $Pattern }).Count
}
