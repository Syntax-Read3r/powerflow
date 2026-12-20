# Private local files and synthetic native replies only. Never resolve the user's paths.
. (Join-Path $PSScriptRoot 'resource-pool-fixture.ps1')
. (Join-Path $root 'platform/common/proxmox-register.ps1')
foreach ($part in 'guest-connection','id-model','id-change','id-live','id-read') {
    . (Join-Path $root "components/proxmox/$part.ps1")
}
$script:sandbox=[IO.Directory]::CreateTempSubdirectory('pf-id-').FullName
function Get-PowerFlowDataPath { $script:sandbox }
function Get-PmxConfig { $script:config }
function Test-PmxRegisterTerminal { return $true }
function Read-Host {
    param($Prompt)
    if (!$script:answers.Count) { throw "Unexpected prompt $Prompt" }
    $answer=$script:answers.Dequeue()
    Write-Host "$Prompt  $answer"
    return $answer
}
function Invoke-IdDialog {
    param([scriptblock]$Action,[string[]]$Replies,[string]$Expected='Saved ')
    $script:answers=[Collections.Generic.Queue[string]]::new($Replies)
    $text=Get-PoolText $Action
    Assert-PmxTest (!$answers.Count -and $text -match $Expected) "Unexpected dialog ($($answers.Count) remaining, expected $Expected)`n$text"
    if ($script:EvidencePath) { Add-Content (Join-Path $script:EvidencePath 'register.txt') ($text -replace '(?m) +(?=\r?$)','') }
}
function Assert-IdFailure {
    param([scriptblock]$Action)
    $refused=$false
    try { $null=& $Action } catch { $refused=$true }
    Assert-PmxTest $refused "Unsafe operation accepted $Action"
}
function Save-IdCapture {
    param($Title,$Text)
    if ($script:EvidencePath) { Add-Content (Join-Path $script:EvidencePath 'register.txt') ("`n$Title`n$Text" -replace '(?m) +(?=\r?$)','') }
}
function Remove-IdFixture {
    $full=[IO.Path]::GetFullPath($script:sandbox)
    if ([IO.Path]::GetDirectoryName($full) -eq [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetTempPath()) -and
        [IO.Path]::GetFileName($full) -match '^pf-id-[a-zA-Z0-9]+$') {
        Remove-Item -LiteralPath $full -Recurse -Force
    }
}
