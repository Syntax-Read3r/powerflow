$ErrorActionPreference = 'Stop'

Write-Host 'PMX regression suite'
foreach ($test in @('parser-routing.ps1', 'help-surface.ps1', 'config-transport.ps1', 'adapter-contract.ps1', 'connection-privacy.ps1', 'vm-model.ps1', 'network-contracts.ps1', 'output-contracts.ps1', 'resource-readings.ps1', 'physical-disk-safety-model.ps1')) {
    & (Join-Path $PSScriptRoot $test)
}
# Run as top-level scripts so mutation closures can resolve fixture commands.
foreach ($test in @('mutation-safety.ps1', 'clone-revalidation.ps1', 'lifecycle-storage.ps1', 'guest-management.ps1', 'guest-transport.ps1', 'guest-packaging.ps1')) {
    & (Join-Path $PSHOME 'pwsh') -NoProfile -File (Join-Path $PSScriptRoot $test)
    if ($LASTEXITCODE -ne 0) { throw "PMX regression failed: $test" }
}

& (Join-Path $PSScriptRoot 'native-display-contract.ps1')
& (Join-Path $PSScriptRoot 'dispatch-boundary.ps1')
& (Join-Path $PSScriptRoot 'parse-diagnostics.ps1')
& (Join-Path $PSScriptRoot 'status-sources.ps1')
& (Join-Path $PSScriptRoot 'payload-integrity.ps1')
& (Join-Path $PSScriptRoot 'resolution-invariance.ps1')
& (Join-Path $PSScriptRoot 'agent-states.ps1')
& (Join-Path $PSScriptRoot 'response-boundary.ps1')
& (Join-Path $PSScriptRoot 'vm-config-route.ps1')
& (Join-Path $PSScriptRoot 'convenience-routes.ps1')
& (Join-Path $PSScriptRoot 'picker-cancellation.ps1')
& (Join-Path $PSScriptRoot 'route-suggestions.ps1')
& (Join-Path $PSScriptRoot 'fleet-network-status.ps1')

& (Join-Path $PSScriptRoot 'autostart-adapter.ps1')
& (Join-Path $PSScriptRoot 'vm-autostart.ps1')
foreach ($test in 'resource-pool-routing','resource-pool-adapter','resource-pool-model','resource-pool-existing','resource-pool-changes',
    'resource-pool-tree','resource-metrics','id-register','id-live','zfs-model','zfs-safety','zfs-adapter','clone-configure','clone-pool','guest-agent','clone-start',
    'console-routing','console-inventory','console-terminal') {
    & (Join-Path $PSHOME 'pwsh') -NoProfile -NonInteractive -File (Join-Path $PSScriptRoot "$test.ps1")
    if ($LASTEXITCODE -ne 0) { throw "PMX regression failed: $test" }
}
Write-Host 'PMX regression suite passed.'
