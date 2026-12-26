. (Join-Path $PSScriptRoot 'test-helpers.ps1')
foreach ($component in @('shared', 'host', 'vm-read', 'vm-change')) {
    . (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' "$component.ps1")
}

function Get-PmxManagementSession {
    [pscustomobject]@{ Success = $true; Node = 'test-node'; Connection = @{ Label = 'test'; }; Config = @{ Output = 'table' } }
}

function Invoke-ProxmoxManagementQuery {
    param($Operation, $Connection, $Parameters)
    $data = switch ($Operation) {
        'storage-list' {
            [pscustomobject]@{ storage = 'fixture-reported'; total = 4TB; used = 1TB; avail = 2TB }
            [pscustomobject]@{ storage = 'fixture-fallback'; maxdisk = 5TB; disk = 1TB }
        }
        'vm-list' {
            $script:inventoryReads++
            [pscustomobject]@{ type = 'qemu'; vmid = 250; name = 'fixture-guest'; node = 'test-node'; status = $script:initialState }
        }
        'vm-status' {
            Assert-PmxTest ($Parameters.Vmid -eq 250 -and $Parameters.Node -ceq 'test-node') 'Runtime read targeted the wrong guest.'
            $state = $script:runtimeStates[$script:runtimeReads++]
            if ($null -eq $state) { return @{ Success = $false; Error = 'fixture query unavailable' } }
            [pscustomobject]@{ status = $state }
        }
        default { throw "Unexpected fixture query: $Operation" }
    }
    @{ Success = $true; Data = $data }
}

$storage = (Show-PmxManagedStorage 6>&1) -join "`n"
Assert-PmxTest ($storage -match 'fixture-reported\s+Unknown\s+Unknown\s+1.00 TiB\s+2.00 TiB\s+4.00 TiB' -and
    $storage -match 'fixture-fallback\s+Unknown\s+Unknown\s+Unknown\s+Unknown\s+Unknown' -and
    $storage -notmatch '5.00 TiB') 'Respect reported capacity above Int32 and reject fields belonging to a different API.'

function Confirm-PmxAmberPlan { return $true }

function Invoke-ProxmoxManagementChange {
    param($Operation, $Connection, $Parameters, [switch]$Preview)
    Assert-PmxTest ($Operation -eq "vm-$($script:action)" -and $Parameters.Vmid -eq 250) 'Unexpected fixture mutation.'
    if (-not $Preview) { $script:writes++ }
    @{ Success = $true }
}

function Write-PmxAuditRecord {
    param($Operation, $Target, $Outcome, $Message, $VmId, [switch]$DryRun, $Config)
    $script:auditOutcome = $Outcome
}

function Start-Sleep { param($Seconds) }

foreach ($case in @(
    @{ Action = 'start'; Before = 'stopped'; Runtime = @('running'); Outcome = 'verified'; Message = 'is running' },
    @{ Action = 'start'; Before = 'stopped'; Runtime = @('stopped', $null, 'running'); Outcome = 'verified'; Message = 'is running' },
    @{ Action = 'start'; Before = 'stopped'; Runtime = @('stopped','stopped','stopped'); Outcome = 'unverified'; Message = 'pmx vm status 250' },
    @{ Action = 'shutdown'; Before = 'running'; Runtime = @('running', 'stopped'); Outcome = 'verified'; Message = 'is stopped' },
    @{ Action = 'shutdown'; Before = 'running'; Runtime = @('running', 'running', 'running'); Outcome = 'unverified'; Message = "last reported state was 'running'" },
    @{ Action = 'start'; Before = 'stopped'; Runtime = @($null, $null, $null); Outcome = 'unverified'; Message = 'current state could not be read' }
)) {
    $script:action = $case.Action
    $script:initialState = $case.Before
    $script:runtimeStates = $case.Runtime
    $script:runtimeReads = $script:inventoryReads = $script:writes = 0
    $script:auditOutcome = ''
    $outputText = (Invoke-PmxVmLifecycleChange -Arguments @('250') -Action $case.Action 6>&1) -join "`n"
    Assert-PmxTest ($script:auditOutcome -eq $case.Outcome -and $outputText -match $case.Message) "Unexpected lifecycle result: $outputText"
    Assert-PmxTest ($script:writes -eq 1 -and $script:inventoryReads -eq 2 -and $script:runtimeReads -eq $case.Runtime.Count) `
        'Verification must use bounded runtime reads without repeating the mutation or consulting stale inventory.'
}

Write-PmxTestPass '64-bit storage capacity and node-local lifecycle verification'
