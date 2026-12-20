. (Join-Path $PSScriptRoot 'test-helpers.ps1')
. (Join-Path $PSScriptRoot '..' '..' 'components' 'help' 'registry.ps1')
foreach ($component in @('shared', 'disk-model', 'vm-read', 'clone-plan', 'vm-change', 'command')) {
    . (Join-Path $PSScriptRoot '..' '..' 'components' 'proxmox' "$component.ps1")
}

function Get-PmxManagementSession {
    [pscustomobject]@{ Success = $true; Node = 'pve'; Connection = @{ Label = 'fixture' }; Config = @{} }
}

function Invoke-ProxmoxManagementQuery {
    param($Operation, $Connection, $Parameters)
    $data = switch ($Operation) {
        'vm-list' {
            [pscustomobject]@{ type = 'qemu'; vmid = 850; name = 'fixture-template'; node = 'pve'; template = 1; status = 'stopped' }
            if ($script:executed) { [pscustomobject]@{ type = 'qemu'; vmid = $script:preview.NewVmid; name = 'fixture-clone'; node = 'pve' } }
        }
        'vm-config' { [pscustomobject]@{ digest = $script:digest; scsi0 = "fixture-pool:base-850-disk-0,size=$($script:diskSize)G" } }
        'vm-status' { [pscustomobject]@{ status = 'stopped' } }
        'storage-list' { [pscustomobject]@{ storage = 'fixture-pool'; enabled = 1; active = 1; avail = $script:available } }
        'next-id' {
            if ($Parameters.Vmid -and $script:occupied) { return @{ Success = $false; Error = 'ID already in use' } }
            if ($Parameters.Vmid) { $Parameters.Vmid } else { 101 }
        }
        default { throw "Unexpected query: $Operation" }
    }
    @{ Success = $true; Data = $data }
}

function Invoke-ProxmoxManagementChange {
    param($Operation, $Connection, $Parameters, [switch]$Preview)
    Assert-PmxTest ($Operation -ceq 'vm-clone') 'Unexpected mutation in clone fixture.'
    if ($Preview) {
        $script:preview = $Parameters
        return @{ Success = $true; NativeCommand = "qm clone 850 $($Parameters.NewVmid) --name fixture-clone --full 1" }
    }
    $script:executed++
    return @{ Success = $true }
}

function Confirm-PmxAmberPlan {
    param($Title, $Fields, $NativeCommand, $Warnings, [switch]$DryRun)
    $script:confirmation = @{ Fields = $Fields; Native = $NativeCommand; Warnings = $Warnings; DryRun = $DryRun }
    switch ($script:scenario) {
        'less space' { $script:available = 32GB }
        'small fluctuation' { $script:available -= 4KB }
        'more space' { $script:available = 100GB }
        'insufficient' { $script:available = 32GB - 1 }
        'config changed' { $script:digest = 'b' * 40 }
        'disk changed' { $script:diskSize = 33 }
        'VMID occupied' { $script:occupied = $true }
        'declined' { return $false }
    }
    return $true
}

function Write-PmxAuditRecord {
    param($Operation, $Target, $Outcome, $Message, $VmId, [switch]$DryRun, $Config)
    $script:audit = @{ Outcome = $Outcome; Message = $Message }
}

function Invoke-CloneFixture {
    param([string]$Scenario, [object[]]$CloneArguments)
    $script:scenario = $Scenario
    $script:available = 64GB
    $script:digest = 'a' * 40
    $script:diskSize = 32
    $script:occupied = $false
    $script:executed = 0
    $script:preview = $script:confirmation = $script:audit = $null
    $script:rendered = (pmx vm clone @CloneArguments 6>&1) -join "`n"
}

foreach ($case in @(
    @{ Arguments = @('fixture-template', 'fixture-clone'); Id = 101 },
    @{ Arguments = @(850, 'fixture-clone'); Id = 101 },
    @{ Arguments = @(850, 110, 'fixture-clone'); Id = 110 },
    @{ Arguments = @('--source-vmid', 850, '--name', 'fixture-clone', '--new-vmid', 111); Id = 111 },
    @{ Arguments = @(850, 'fixture-clone', '--vmid', 112); Id = 112 }
)) {
    Invoke-CloneFixture 'preview' ($case.Arguments + @('--dry-run', '--explain', '--show-native'))
    Assert-PmxTest ($script:preview.SourceVmid -eq 850 -and $script:preview.NewVmid -eq $case.Id -and
        $script:preview.Name -ceq 'fixture-clone' -and $script:preview.Full -and -not $script:preview.ContainsKey('Storage')) `
        "Clone arguments did not produce the expected full same-storage clone: $($case.Arguments -join ' ')`n$script:rendered"
    Assert-PmxTest ($script:confirmation.DryRun -and $script:confirmation.Fields['New VMID'] -eq $case.Id -and
        $script:confirmation.Native -match '--full 1' -and ($script:confirmation.Warnings -match 'same-as-source') -and
        $script:audit.Outcome -eq 'dry-run' -and $script:executed -eq 0) 'Clone dry run did not preview safely.'
}

foreach ($scenario in @('less space', 'more space')) {
    Invoke-CloneFixture $scenario @('fixture-template', 'fixture-clone')
    Assert-PmxTest ($script:executed -eq 1 -and $script:audit.Outcome -eq 'verified') `
        "Sufficient capacity should allow exactly one simulated clone: $scenario"
}

foreach ($case in @(
    @{ Scenario = 'insufficient'; Message = 'full clone needs at least' },
    @{ Scenario = 'config changed'; Message = 'template configuration changed' },
    @{ Scenario = 'disk changed'; Message = 'disk placement or size changed' },
    @{ Scenario = 'VMID occupied'; Message = 'VMID became unavailable' }
)) {
    Invoke-CloneFixture $case.Scenario @(850, 'fixture-clone')
    Assert-PmxTest ($script:executed -eq 0 -and $script:audit.Outcome -eq 'refused' -and
        $script:audit.Message -match $case.Message) "Revalidation did not refuse safely: $($case.Scenario)"
}

Invoke-CloneFixture 'small fluctuation' @(850, 'fixture-clone')
Assert-PmxTest ($script:executed -eq 1 -and $script:audit.Outcome -eq 'verified') 'Small capacity fluctuations must be harmless'
Invoke-CloneFixture 'declined' @(850, 'fixture-clone')
Assert-PmxTest ($script:executed -eq 0 -and $script:audit.Outcome -eq 'cancelled') 'Declined clone reached execution.'
Invoke-CloneFixture 'conflicting' @(850, 110, 'fixture-clone', '--vmid', 111, '--start')
Assert-PmxTest (!$script:confirmation -and !$script:executed) 'Positional ID overrode named ID'
Write-PmxTestPass 'clone shorthand, explicit VMIDs, preview flags, and capacity revalidation'
