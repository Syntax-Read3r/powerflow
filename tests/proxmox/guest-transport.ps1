. (Join-Path $PSScriptRoot 'test-helpers.ps1')
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
. (Join-Path $root 'components/proxmox/shared.ps1')
. (Join-Path $root 'components/proxmox/guest-catalog.ps1')
. (Join-Path $root 'components/proxmox/guest-operations.ps1')
. (Join-Path $root 'components/proxmox/guest.ps1')
. (Join-Path $root 'platform/common/guest-ssh.ps1')
. (Join-Path $root 'platform/common/proxmox-agent.ps1')
$program=Get-PmxAgentHostnameScript -Change
$remote=@(Get-PmxAgentRemoteTokens @('qm','guest','exec','4102','--timeout','15','--','/bin/bash','--noprofile','--norc','-c',$program,'powerflow'))
Assert-PmxTest ($remote.Count -eq 13 -and $remote[11] -ceq "'$program'" -and !$program.Contains("'")) 'Remote fixed program quoting'
$testShell = Join-Path $PSHOME $(if ($IsWindows) { 'pwsh.exe' } else { 'pwsh' })
$result = Invoke-PmxGuestProcess -Executable $testShell -Arguments @('-NoProfile','-Command','[Console]::Write("fixture-output")') -TimeoutSeconds 10
Assert-PmxTest ($result.Success -and $result.Output -ceq 'fixture-output') 'Captured transport lost exact stdout.'
$result = Invoke-PmxGuestProcess -Executable $testShell -Arguments @('-NoProfile','-Command','[Console]::Error.Write("Permission denied password=SECRET_MARKER"); exit 255') -TimeoutSeconds 10
Assert-PmxTest (-not $result.Success -and $result.Kind -eq 'authentication-denied' -and (($result | ConvertTo-Json) -notmatch 'SECRET_MARKER')) 'Native transport leaked raw diagnostics.'
$result = Invoke-PmxGuestProcess -Executable $testShell -Arguments @('-NoProfile','-Command','[Console]::Write("x" * 300000)') -TimeoutSeconds 10
Assert-PmxTest (-not $result.Success -and $result.Kind -eq 'output-limit') 'Remote output exceeded the bound.'
$result = Invoke-PmxGuestProcess -Executable $testShell -Arguments @('-NoProfile','-Command','Start-Sleep -Seconds 20') -TimeoutSeconds 1
Assert-PmxTest (-not $result.Success -and $result.Kind -eq 'timeout') 'Transport timeout was ignored.'
Assert-PmxTest ((Protect-PmxGuestText 'password=SECRET_MARKER') -notmatch 'SECRET_MARKER') 'Log secret marker was exposed.'
Write-PmxTestPass 'bounded child process capture, exit classification, timeout and redaction'

$storeFixture = Join-Path ([IO.Path]::GetTempPath()) ('pf-guest-store-' + [guid]::NewGuid().ToString('N'))
function Get-PowerFlowConfigPath { $storeFixture }
try {
    Assert-PmxTest (Save-PmxGuestLinksAtomicCore -Expected '' -Content '{"fixture":1}') 'First link store write failed.'
    Assert-PmxTest (-not (Save-PmxGuestLinksAtomicCore -Expected '' -Content '{"fixture":2}')) 'Concurrent caller overwrote an existing link record.'
    Assert-PmxTest (Save-PmxGuestLinksAtomicCore -Expected '{"fixture":1}' -Content '{"fixture":3}') 'Compare-and-swap update failed.'
    $storePath = Join-Path $storeFixture 'pmx-guest-links.json'
    Assert-PmxTest ([IO.File]::ReadAllText($storePath) -ceq '{"fixture":3}') 'Link data did not survive reopen.'
    if ($IsLinux) { Assert-PmxTest ((& stat -c %a -- $storePath) -eq '600') 'Guest link file has unsafe permissions.' }
} finally { if ([IO.Directory]::Exists($storeFixture)) { [IO.Directory]::Delete($storeFixture,$true) } }
Write-PmxTestPass 'private link persistence, reopen and concurrent write refusal'

# No SSH executable is launched. The fake process checks arguments and inspects
# the transient trust file while it exists, then returns a framed fixture.
if (Get-Command ssh -CommandType Application -ErrorAction SilentlyContinue) {
    function Get-PmxGuestSshTrustCore { param($Alias) "$Alias ssh-ed25519 AAAA" }
    function Invoke-PmxGuestProcess {
        param($Executable,$Arguments,$TimeoutSeconds,[switch]$Interactive,$Environment)
        Assert-PmxTest ('StrictHostKeyChecking=yes' -in $Arguments -and 'UpdateHostKeys=no' -in $Arguments -and 'BatchMode=yes' -in $Arguments -and '-T' -in $Arguments -and '-F' -in $Arguments -and 'none' -in $Arguments) 'Guest SSH weakened strict trust or authentication options.'
        $pinOption = $Arguments | Where-Object { $_ -like 'UserKnownHostsFile=*' }
        $script:pinPath = $pinOption.Substring('UserKnownHostsFile='.Length).Trim('"')
        Assert-PmxTest ((Get-Content -LiteralPath $script:pinPath -Raw).Trim() -eq 'fixture-guest ssh-ed25519 AAAA') 'Guest SSH did not pin the reviewed key.'
        $remoteCommand = $Arguments[-1]
        $parseErrors = $null
        [Management.Automation.Language.Parser]::ParseInput($remoteCommand,[ref]$null,[ref]$parseErrors) > $null
        Assert-PmxTest (-not $parseErrors) 'Remote envelope does not parse in a PowerShell login shell.'
        if ($IsLinux) {
            & /bin/sh -n -c $remoteCommand
            Assert-PmxTest ($LASTEXITCODE -eq 0) 'Remote envelope does not parse in a POSIX login shell.'
        }
        return [pscustomobject]@{ Success=$true; Kind=''; ExitCode=0; Output="startup banner`n__PF_GUEST_BEGIN__`nStatic=fixture`n`n__PF_GUEST_END__`n" }
    }
    $server = @{ user='operator'; host='192.0.2.10'; port=22 }
    $result = Invoke-PmxGuestSshCore -Alias 'fixture-guest' -Server $server -Trust 'fixture-guest ssh-ed25519 AAAA' -Operation 'hostname'
    Assert-PmxTest ($result.Success -and $result.Output -ceq "Static=fixture`n" -and -not (Test-Path -LiteralPath $script:pinPath)) 'Pinned guest call did not isolate framed stdout or clean its temporary file.'
    $rejected = Invoke-PmxGuestSshCore -Alias 'fixture-guest' -Server $server -Trust 'fixture-guest ssh-ed25519 BBBB' -Operation 'hostname' -Lines 50
    Assert-PmxTest (-not $rejected.Success -and $rejected.Kind -eq 'host-key-unverified') 'Changed host key was accepted.'
    Write-PmxTestPass 'mocked strict pinned SSH and shell startup framing'
} else {
    Write-Host '  SKIP SSH argument fixture: native client unavailable'
}
