$ErrorActionPreference = 'Stop'

& (Join-Path $PSScriptRoot 'timerange.ps1')
& (Join-Path $PSScriptRoot 'editing-keys.ps1')

& (Join-Path $PSScriptRoot 'command-routing.ps1')

& (Join-Path $PSScriptRoot 'session-output.ps1')

Write-Host 'Shell suite passed.'
