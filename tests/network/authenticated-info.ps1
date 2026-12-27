. (Join-Path $PSScriptRoot 'test-helpers.ps1')

$root = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$testHome = Join-Path ([IO.Path]::GetTempPath()) "powerflow-srv-test-$([guid]::NewGuid().ToString('N'))"
try {
    New-Item -ItemType Directory -Path $testHome -Force | Out-Null
    function Get-HomePath { return $testHome }
    function Register-PFCommand {}
    . (Join-Path $root 'components/network/server-privacy.ps1')
    . (Join-Path $root 'components/network/servers.ps1')

    $servers = @{
        lab = [pscustomobject]@{ host='endpoint.example.invalid'; user='fixture-admin'; port=22445; addedAt='2026-01-01T00:00:00Z'; lastSeen=$null }
    }
    Save-PFServers $servers
    function Test-ServerOnline { return 'online' }
    function Test-PFServerInteractiveAuth { return $true }

    $script:sshExit = 255
    $script:sshCalls = @()
    $script:sshResult = $null
    function Invoke-PFPrivateSshSession {
        param([string]$Name, $Server, [switch]$AuthenticationOnly)
        $script:sshCalls += [pscustomobject]@{ Name = $Name; Server = $Server; AuthenticationOnly = [bool]$AuthenticationOnly }
        $script:sshResult = [pscustomobject]@{
            Success = ($script:sshExit -eq 0)
            FailureKind = if ($script:sshExit -eq 0) { '' } else { 'connection-failed' }
            ExitCode = $script:sshExit
        }
    }
    function Get-PFPrivateSshSessionResult { return $script:sshResult }

    $failedText = ConvertTo-TestText @(& { srv lab info } 6>&1)
    Assert-PrivateEndpointAbsent $failedText
    Assert-True ($failedText -match 'details remain hidden') 'failed authentication says details remain hidden'
    Assert-True ($script:sshCalls[0].Name -eq 'lab' -and $script:sshCalls[0].AuthenticationOnly -and
        $script:sshCalls[0].Server.user -eq 'fixture-admin') 'authentication probe crosses the private adapter boundary'

    $script:sshExit = 0
    $successText = ConvertTo-TestText @(& { srv lab info } 6>&1)
    Assert-True ($successText -match 'authenticated connection info') 'success labels authenticated view'
    Assert-True ($successText -match 'fixture-admin@endpoint\.example\.invalid:22445') 'success reveals saved SSH endpoint'
    Assert-True ($successText -match 'Status\s+:.*online') 'success retains live state'

    function Test-PFServerInteractiveAuth { return $false }
    $redirectedText = ConvertTo-TestText @(& { srv lab info } 6>&1)
    Assert-PrivateEndpointAbsent $redirectedText
    Assert-True ($redirectedText -match 'requires interactive SSH authentication') 'non-interactive info fails closed'
    Assert-True ($script:sshCalls.Count -eq 2) 'non-interactive refusal never invokes SSH'
    & {
        function Test-PFServerInteractiveAuth { $true }
        $old=Get-PFServers
        $changed=Get-PFServers
        $changed.lab.port=22000
        function Get-PFServers { $changed }
        function Save-PFServers { throw 'Replaced entry must not be saved' }
        $text=ConvertTo-TestText @(& { Show-PFServerAuthenticatedInfo -Name lab -Server $old.lab -State online } 6>&1)
        Assert-PrivateEndpointAbsent $text
        Assert-True ($text -match 'remain hidden' -and $text -notmatch '22000') 'changed alias during authentication'
    }
    & {
        $script:sshExit=255
        function Get-PFServers { throw 'Failed session must not update last seen' }
        Connect-PFServer lab $servers.lab 6>$null
    }
}
finally {
    Remove-TestRoot $testHome
}

Write-Host 'OK - srv info reveals endpoints only after successful SSH authentication.'
