$ErrorActionPreference='Stop'
$repo=(Resolve-Path "$PSScriptRoot/../..").Path
function Register-PFCommand {}
. "$repo/components/files/clipboard.ps1"
. "$repo/components/navigation/directory.ps1"
& {
    function Copy-ToClipboard { throw 'injected write failure' }
    $result=(copy-file "$repo/README.md" 6>&1) -join ' '
    if ($result -notmatch 'injected write failure' -or $result -match 'Copied file') { throw 'False clipboard success' }
    if (((copy-pwd 6>&1) -join ' ') -match 'Copied path') { throw 'False path copy' }
    foreach ($entry in '', 'FILE:relative', "FILE:$repo/README.md`nsecond",@('FILE:foo','bar')) {
        function Get-FromClipboard { $entry }
        if (((Invoke-PFPasteFile 6>&1) -join ' ') -notmatch 'one file path') { throw 'Malformed payload accepted' }
    }
}
& {
    if ($IsWindows) {
        . "$repo/platform/windows/adapters/clipboard.ps1"
        function Set-Clipboard { [CmdletBinding()]param($Value) Write-Error 'injected failure' }
        function Get-Clipboard { [CmdletBinding()]param([switch]$Raw) Write-Error 'injected failure' }
    } else {
        . "$repo/platform/linux/adapters/clipboard.ps1"
        function Get-ClipboardBackend { 'none' }
        function xclip { $global:LASTEXITCODE=1 }
    }
    foreach ($backend in 'none','xclip') {
        if ($IsLinux) { function Get-ClipboardBackend { $backend } }
        foreach ($try in { Copy-ToClipboard 'sample' },{ Get-FromClipboard }) {
            $failed=$false
            try { & $try } catch { $failed=$true }
            if (!$failed) { throw 'Failed backend appeared successful.' }
        }
    }
}
& {
    $captured=[Collections.Generic.List[string]]::new()
    if ($IsWindows) {
        . "$repo/platform/windows/adapters/clipboard.ps1"
        function Set-Clipboard { [CmdletBinding()]param($Value) $captured.Add($Value) }
        function Get-Clipboard { [CmdletBinding()]param([switch]$Raw) $captured[0] }
    } else {
        . "$repo/platform/linux/adapters/clipboard.ps1"
        function Get-ClipboardBackend { 'xclip' }
        function xclip {
            $global:LASTEXITCODE=0
            if ($args -contains '-o') { $captured[0] } else { foreach ($value in $input) { $captured.Add($value) } }
        }
    }
    if (@(Copy-ToClipboard 'hello').Count -or (Get-FromClipboard) -cne 'hello') { throw 'Clipboard stream changed' }
    if ($IsWindows) {
        . "$repo/platform/windows/adapters/terminal.ps1"
        . "$repo/windows-only/wsl.ps1"
        function Get-TerminalSettingsPath { "$repo/README.md" }
        function ConvertFrom-Json { @{ profiles=@{list=@(@{name='Ubuntu'})} } }
        function wt { $global:LASTEXITCODE=0 }
        function Start-Process {}
        function Copy-ToClipboard { throw 'denied' }
        foreach ($launcher in 'open-ubuntu','open-wsl-simple') {
            $out=(& $launcher 6>&1) -join ' '
            if ($out -notmatch 'Clipboard copy failed' -or $out -match 'Command copied') { throw 'False WSL copy success' }
        }
    }
}
Write-Host 'Clipboard outcome cases passed.'
