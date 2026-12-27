# ==============================================================================
# PowerFlow — File Rename
# ==============================================================================
# Domain   : Files
# File     : components/files/rename.ps1
# Purpose  : Interactive fuzzy-search file rename with a beautiful fzf interface
# Functions: rn
# Depends  : none
# ==============================================================================

<#
.SYNOPSIS
    Enhanced file renaming with beautiful FZF interface
.DESCRIPTION
    Interactive file renaming using fuzzy search to select file and beautiful
    interface for entering new name. Includes smart search capabilities.
.PARAMETER fileName
    Optional filename to rename directly (skips file picker)
.EXAMPLE
    rn                  # Opens file picker, then rename interface
    rn myfile.txt       # Renames myfile.txt directly with interface
#>
function Invoke-PFRenameFile {
    # Only an explicit --chmod may set permissions. All positional words form the filename.
    [CmdletBinding(PositionalBinding=$false)]
    param(
        [string]$Chmod,
        [Parameter(ValueFromRemainingArguments)]
        [string[]]$fileNameParts
    )

    if (!(Get-Command fzf -ErrorAction SilentlyContinue)) {
        Write-Host 'Interactive rename requires fzf. No files changed.' -ForegroundColor Yellow
        return
    }
    # Join all arguments to handle filenames with spaces
    $fileName = if ($fileNameParts) { $fileNameParts -join ' ' } else { $null }

    $currentPath = $PWD.Path
    $targetFile = $null

    # If no filename provided, use fzf to pick a file
    if ([string]::IsNullOrWhiteSpace($fileName)) {
        $allItems = @(Get-ChildItem -LiteralPath $currentPath -Force -File)
        if (!$allItems.Count) { Write-Host 'No files found in current directory'; return }
        $rows = for ($i=0; $i -lt $allItems.Count; $i++) {
            $item = $allItems[$i]
            $label = $item.Name -replace '[\p{C}\r\n\t]', '?'
            "$i`t📄 $label  ·  $($item.Length) B  ·  $($item.LastWriteTime.ToString('yyyy-MM-dd HH:mm'))"
        }
        $selected = @($rows | fzf --delimiter='\t' --with-nth=2.. --reverse --height=60% --border --prompt='Select file to rename: ')
        $fzfExit = $LASTEXITCODE
        if ($fzfExit -eq 130) { Write-Host '↩ Rename cancelled'; return }
        if ($fzfExit -eq 1) { Write-Host 'No matching file'; return }
        if ($fzfExit -ne 0 -or $selected.Count -ne 1 -or $selected[0] -notmatch '^(\d{1,9})\t' -or
            [int]$Matches[1] -ge $allItems.Count) { Write-Host 'Could not identify the selection.' -ForegroundColor Red; return }
        $targetFile = $allItems[[int]$Matches[1]]
        $check = Get-Item -LiteralPath $targetFile.FullName -Force -ErrorAction SilentlyContinue
        if (!$check -or $check.LastWriteTimeUtc -ne $targetFile.LastWriteTimeUtc -or $check.Length -ne $targetFile.Length) {
            Write-Host 'Selection changed. Pick the file again.' -ForegroundColor Yellow
            return
        }
    } elseif (Test-Path -LiteralPath $fileName) {
        $targetFile = Get-Item -LiteralPath $fileName -Force
    } else {
        # Smart search logic
        $allItems = Get-ChildItem -LiteralPath $currentPath -Force

        # Exact match first
        $exactMatch = $allItems | Where-Object { $_.Name -eq $fileName -and -not $_.PSIsContainer }
        if ($exactMatch) {
            $targetFile = $exactMatch
        } else {
            # Fuzzy match
            $fuzzyMatches = $allItems | Where-Object { $_.Name.Contains($fileName,[StringComparison]::OrdinalIgnoreCase) -and -not $_.PSIsContainer }
            if ($fuzzyMatches.Count -eq 1) {
                $targetFile = $fuzzyMatches[0]
                Write-Host "🎯 Found similar file: $($targetFile.Name)" -ForegroundColor Green
                Write-Host "💡 Searched for: $fileName" -ForegroundColor DarkGray
            } elseif ($fuzzyMatches.Count -gt 1) {
                Write-Host "🔍 Multiple similar files found:" -ForegroundColor Yellow
                for ($i = 0; $i -lt $fuzzyMatches.Count; $i++) {
                    Write-Host "  [$($i+1)] $($fuzzyMatches[$i].Name)" -ForegroundColor Cyan
                }
                $choice = Read-Host "Enter number to rename (or 'q' to quit)"
                if ($choice -eq 'q') { return }
                if ([int]::TryParse($choice, [ref]$null) -and $choice -ge 1 -and $choice -le $fuzzyMatches.Count) {
                    $targetFile = $fuzzyMatches[$choice - 1]
                } else {
                    Write-Host "❌ Invalid selection" -ForegroundColor Red
                    return
                }
            }
        }
    }

    if (-not $targetFile) {
        Write-Host "❌ File not found: $fileName" -ForegroundColor Red
        return
    }

    # Get file info for display
    $fileInfo = $targetFile
    $currentPath = Split-Path $fileInfo.FullName -Parent
    try { $original = Get-PFTransferStamp $fileInfo.FullName }
    catch { Write-Host $_.Exception.Message -ForegroundColor Red; return }
    $currentName = $fileInfo.Name
    $fileSize = if ($fileInfo.Length -lt 1KB) { "$($fileInfo.Length) B" }
                elseif ($fileInfo.Length -lt 1MB) { "$([math]::Round($fileInfo.Length / 1KB, 1)) KB" }
                else { "$([math]::Round($fileInfo.Length / 1MB, 1)) MB" }

    # Beautiful rename interface using fzf
    $formLines = @(
        "",
        "🔄 File Rename Operation",
        "════════════════════════",
        "",
        "📄 Current name: $currentName",
        "📊 File size: $fileSize",
        "📁 Location: $currentPath",
        "📅 Modified: $($fileInfo.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'))",
        "",
        "💡 Type the new filename above and press Enter",
        "💡 Press Ctrl+C or Esc to cancel",
        "",
        "⚠️  Note: Include file extension if changing it"
    )

    # Launch fzf with --print-query to get typed input
    $fzfOutput = $formLines | fzf `
        --ansi `
        --reverse `
        --border=rounded `
        --height=80% `
        --prompt="🔄 New filename: " `
        --header="📝 File Rename Interface" `
        --header-first `
        --color="header:bold:cyan,prompt:bold:green,border:yellow,spinner:yellow" `
        --margin=1 `
        --padding=1 `
        --print-query `
        --expect=enter
    # fzf: 0 selected, 1 nothing matched, 130 Escape. Captured on the next line because
    # anything else that runs replaces it.
    $fzfExit = $LASTEXITCODE

    # Extract the new filename from fzf output
    if ($fzfExit -eq 130) { Write-Host '↩ Rename cancelled'; return }
    if ($fzfExit -notin 0,1) { Write-Host 'Rename input failed.' -ForegroundColor Red; return }
    $newFileName = ""
    if ($fzfOutput) {
        $lines = @($fzfOutput)
        if ($lines.Count -gt 0) {
            $newFileName = $lines[0]
        }
    }

    # Validate new filename
    if ([string]::IsNullOrWhiteSpace($newFileName)) {
        Write-Host "↩ Rename cancelled - no filename provided" -ForegroundColor DarkGray
        return
    }

    if ($newFileName -ceq $currentName) {
        Write-Host "❌ New filename is the same as current filename" -ForegroundColor Yellow
        return
    }

    # Check if new filename already exists
    try {
        $newPath = Join-PFTransferLeaf $currentPath $newFileName
        $destination = Get-PFTransferStamp $newPath -Optional
        if ($destination.Exists -and (Read-Host "Overwrite '$newPath'? (y/N)") -ne 'y') {
            Write-Host '↩ Cancelled.' -ForegroundColor DarkGray
            return
        }
        Invoke-PFFileTransfer $fileInfo.FullName $newPath $original $destination -Move -Overwrite

        # Success message
        Write-Host ""
        Write-Host "╭─ ✅ RENAME COMPLETED ──────────────────────────────────────────────╮" -ForegroundColor Green
        Write-Host "│                                                                     │" -ForegroundColor Green
        Write-Host "│  📄 Old name: $currentName".PadRight(68) + "│" -ForegroundColor Green
        Write-Host "│  📄 New name: $newFileName".PadRight(68) + "│" -ForegroundColor Green
        Write-Host "│  📁 Location: $currentPath".PadRight(68) + "│" -ForegroundColor Green
        Write-Host "│                                                                     │" -ForegroundColor Green
        Write-Host "╰─────────────────────────────────────────────────────────────────────╯" -ForegroundColor Green
        Write-Host ""

        # ── PF-FEAT-001: the permission half ─────────────────────────────────
        # Applied to the NEW path. Using the old one would chmod a file that no longer
        # exists — silently, since chmod on a missing path is an error nobody reads.
        if ($Chmod) {
            $newPath = Join-Path $currentPath $newFileName
            try { $result = Set-FileMode -Path $newPath -Mode $Chmod }
            catch { Write-Host 'Renamed, but permissions could not be changed. Check the new file.' -ForegroundColor Yellow; return }

            if ($result.Success) {
                Write-Host "✅ Permissions" -ForegroundColor Green
                Write-Host "   $($result.Numeric)  $($result.Symbolic)" -ForegroundColor White
                Write-Host ""
            }
            elseif (-not $result.Supported) {
                # The rename SUCCEEDED. Say that first: reporting only the failure would
                # read as though nothing had happened at all.
                Write-Host "⚠️  Renamed, but permissions were not changed." -ForegroundColor Yellow
                Write-Host "   $($result.Error)" -ForegroundColor DarkGray
                Write-Host ""
            }
            else {
                # DO NOT roll the rename back. It is what the user asked for and it worked;
                # undoing it to "clean up" would destroy a completed action because a second
                # one failed. Report the partial success and hand over the exact command.
                Write-Host "❌ Renamed, but could not set permissions to $Chmod" -ForegroundColor Red
                Write-Host "   $($result.Error)" -ForegroundColor DarkGray
                Write-Host ""
                Write-Host "   Run:" -ForegroundColor Yellow
                Write-Host "     chmod $Chmod '$newPath'" -ForegroundColor Cyan
                Write-Host ""
            }
        }

    } catch {
        Write-Host ""
        Write-Host "╭─ ❌ RENAME FAILED ─────────────────────────────────────────────────╮" -ForegroundColor Red
        Write-Host "│                                                                     │" -ForegroundColor Red
        Write-Host "│  📄 File: $currentName".PadRight(68) + "│" -ForegroundColor Red
        Write-Host "│  ❌ Error: $($_.Exception.Message)".PadRight(68) + "│" -ForegroundColor Red
        Write-Host "│                                                                     │" -ForegroundColor Red
        Write-Host "╰─────────────────────────────────────────────────────────────────────╯" -ForegroundColor Red
        Write-Host ""
    }
}

# `rn` is a shim so `--chmod` binds: a param() block cannot bind a double-dash flag, and
# worse, misbinds it into the next value parameter — here that is the filename, so
# `rn --chmod 600` would have tried to rename a file called "--chmod".
function rn { Invoke-PFParamCommand -Target 'Invoke-PFRenameFile' -Command 'rn' -Argv $args }

# ── pwsh-h registration ───────────────────────────────────────────────────────
Register-PFCommand -Name 'rn' -Section '📂 ENHANCED FILE OPERATIONS' `
    -Synopsis 'interactive rename with fzf picker; --chmod sets the mode after (Linux)' `
    -Example 'rn draft.md · rn wg.conf --chmod 600'
