$ErrorActionPreference = 'Stop'

& (Join-Path $PSScriptRoot 'native-command.ps1')
& (Join-Path $PSScriptRoot 'release-setup.ps1')
& (Join-Path $PSScriptRoot 'release-command.ps1')

& (Join-Path $PSScriptRoot 'cleanup-safety.ps1')
& (Join-Path $PSScriptRoot 'interactive-outcomes.ps1')

& (Join-Path $PSScriptRoot 'shared-actions.ps1')

& (Join-Path $PSScriptRoot 'release-outcomes.ps1')

Write-Host 'Git suite passed.'
