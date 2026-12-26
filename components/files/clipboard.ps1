# ==============================================================================
# PowerFlow — File Clipboard
# ==============================================================================
# Domain   : Files
# File     : components/files/clipboard.ps1
# Purpose  : Copy and paste files via clipboard, open current directory in Explorer
# Functions: open-pwd, op, paste-file, copy-file, cf, pf
# Depends  : none
# ==============================================================================

<#
.SYNOPSIS
    Open current directory in Windows File Explorer
.DESCRIPTION
    Opens the current working directory in Windows File Explorer.
    Simple and fast function for quick file system access.
.EXAMPLE
    open-pwd     # Opens current directory in File Explorer
    op           # Shorthand alias
#>
function open-pwd {
    try {
        $currentPath = (Get-Location).Path

        # Check if the path exists
        if (-not (Test-Path -LiteralPath $currentPath)) {
            Write-Host "❌ Current directory does not exist: $currentPath" -ForegroundColor Red
            return
        }

        # Open in File Explorer
        $ErrorActionPreference = 'Stop'
        Open-Path $currentPath

        Write-Host "📁 Requested file manager for $currentPath" -ForegroundColor Green

    } catch {
        Write-Host "❌ Failed to open folder: $($_.Exception.Message)" -ForegroundColor Red
    }
}

# Keep the 1Password CLI and user-defined commands reachable across reloads.
$opCommand = Get-Command op -ErrorAction SilentlyContinue
$opAvailable = !$opCommand -or ($opCommand.CommandType -eq 'Function' -and $opCommand.ScriptBlock.File -eq $PSCommandPath)
if ($opAvailable) {
    function op { open-pwd }
}

function Invoke-PFPasteFile {
    param(
        [switch]$Force,
        [string]$Path = (Get-Location).Path
    )

    try {
        $ErrorActionPreference = 'Stop'
        $value = Get-FromClipboard
        if ($value -isnot [string] -or $value -cnotmatch '\AFILE:([^\r\n\x00]+)(?:\r?\n)?\z' -or
            ![IO.Path]::IsPathFullyQualified($Matches[1])) {
            throw 'Clipboard does not contain one file path. Use cf <filename> first.'
        }
        $sourceFile = Get-PFTransferPath $Matches[1]
        $original = Get-PFTransferStamp $sourceFile
        $folder = Get-PFTransferPath $Path
        $fileName = Split-Path $sourceFile -Leaf
        $destinationPath = Join-PFTransferLeaf $folder $fileName
        $destination = Get-PFTransferStamp $destinationPath -Optional
        $overwrite = $false
        if ($destination.Exists) {
            $same = $destination.Id -ceq $original.Id
            $choice = if ($Force) { 'y' }
                      elseif ($same) { Read-Host 'Same file. Make a copy? (y/N/r=rename manually)' }
                      else { Read-Host "Overwrite '$destinationPath'? (y/N/r=rename new file)" }
            if ($choice -eq 'r') {
                $fileName = Read-Host 'Enter a new filename'
                if (!$fileName) { Write-Host '↩ Paste cancelled'; return }
                $destinationPath = Join-PFTransferLeaf $folder $fileName
                $destination = Get-PFTransferStamp $destinationPath -Optional
            } elseif ($choice -ne 'y') { Write-Host '↩ Paste cancelled'; return }
            elseif ($same) {
                $stem = [IO.Path]::GetFileNameWithoutExtension($fileName)
                $extension = [IO.Path]::GetExtension($fileName)
                $n = 1
                do {
                    $fileName = "$stem - Copy$(if ($n -gt 1) { " ($n)" })$extension"
                    $destinationPath = Join-PFTransferLeaf $folder $fileName
                    $destination = Get-PFTransferStamp $destinationPath -Optional
                    $n++
                } while ($destination.Exists)
            } else { $overwrite = $true }
        }
        Invoke-PFFileTransfer $sourceFile $destinationPath $original $destination -Overwrite:$overwrite
        $copiedFile = Get-Item -LiteralPath $destinationPath -Force -ErrorAction Stop
        Write-Host "✅ Pasted: $fileName" -ForegroundColor Green
        Write-Host "   📍 Location: $destinationPath" -ForegroundColor Cyan
        Write-Host "   📊 Size: $([math]::Round($copiedFile.Length / 1KB, 2)) KB" -ForegroundColor Cyan

    } catch {
        Write-Host "❌ Error pasting file: $($_.Exception.Message)" -ForegroundColor Red
    }
}

# ── paste-file ──────────────────────────────────────────────────────────
# The user-facing name is a shim so that --long flags bind at all: a param() block
# cannot bind them, and worse, misbinds them into the next value parameter. The shim
# must not declare param() of its own, or $args would not hold the whole line.
# See docs/plan/ethos/ETHOS.md.
function paste-file { Invoke-PFParamCommand -Target 'Invoke-PFPasteFile' -Command 'paste-file' -Argv $args }

<#
.SYNOPSIS
    Enhanced copy-file function with better clipboard handling
.DESCRIPTION
    Updated version that works better with the paste-file function
#>
function copy-file {
    param(
        [Parameter(Mandatory = $true)]
        [string]$filePath
    )

    try {
        $fileInfo = Get-Item -LiteralPath $filePath -Force -ErrorAction Stop
        if ($fileInfo.PSProvider.Name -ne 'FileSystem' -or $fileInfo.PSIsContainer -or $fileInfo.FullName -match '[\r\n]') {
            throw 'Choose a single file.'
        }
        Copy-ToClipboard "FILE:$($fileInfo.FullName)"
        Write-Host "📋 Copied file to clipboard: $($fileInfo.Name)" -ForegroundColor Green
        Write-Host "💡 Use 'pf' to paste, 'pf -Force' to overwrite without asking" -ForegroundColor DarkGray

    } catch {
        Write-Host "❌ Error copying file: $($_.Exception.Message)" -ForegroundColor Red
    }
}

# Short aliases
function cf {
    param([string]$filePath)
    copy-file $filePath
}

# `pf` is the short name for the same command, so it shims onto the same implementation
# rather than forwarding through `paste-file`. Forwarding would have gone through the shim
# and reported `-Force` as a legacy spelling the user never typed. The Path/no-Path branch
# is gone too: an absent value parameter simply is not passed, which is what the branch was
# emulating.
function pf { Invoke-PFParamCommand -Target 'Invoke-PFPasteFile' -Command 'pf' -Argv $args }

# ── pwsh-h registration ───────────────────────────────────────────────────────
Register-PFCommand -Name 'open-pwd'   -Aliases $(if ($opAvailable) { 'op' }) -Section '📂 ENHANCED FILE OPERATIONS' -Synopsis 'open the current folder in the file manager'
Register-PFCommand -Name 'copy-file'  -Aliases @('cf') -Section '📂 ENHANCED FILE OPERATIONS' -Synopsis 'copy a file path for pf' -Example 'cf "one file.txt"'
Register-PFCommand -Name 'paste-file' -Aliases @('pf') -Section '📂 ENHANCED FILE OPERATIONS' -Synopsis 'paste a copied file here or into a destination' -Example 'pf · pf ./backup'
