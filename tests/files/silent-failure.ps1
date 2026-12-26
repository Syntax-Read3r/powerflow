$ErrorActionPreference = 'Stop'

function Assert-True([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw "FAIL: $Message" }
}

# ==============================================================================
# A file operation that fails must not report success.
#
# Three sites printed a green banner over an operation that had not happened. All three had
# the same root cause and one of them had a second, worse one.
#
#   files/rename.ps1     asked the user to approve an overwrite, then called a cmdlet that
#                        CANNOT overwrite -- so the approved path failed 100% of the time,
#                        printed "RENAME COMPLETED", and with -Chmod then applied the
#                        permissions to the file it had failed to replace.
#   files/operations.ps1 printed "MOVE COMPLETED" and then CLEARED the held cut, so the user
#                        lost the file they were holding as well as the move. The catch's own
#                        advice -- "The file is still held" -- was true only when it could
#                        not print.
#   files/clipboard.ps1  printed "Pasted", then stat'd the PRE-EXISTING destination and
#                        printed its size. A false success that shows a plausible number
#                        beside it is far harder to disbelieve than a bare one.
#
# THE PLATFORM FACTS ARE EXECUTED, NOT ASSERTED ABOUT. If a future PowerShell made Move-Item
# terminating by default, or let Rename-Item overwrite, these tests would say so instead of
# quietly continuing to guard a hazard that no longer exists.
# ==============================================================================

$repo = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
$sandbox = Join-Path ([IO.Path]::GetTempPath()) ('pf-silent-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $sandbox -Force | Out-Null

try {
    # Exercise the real handlers in a child scope with two distinct equal-length originals.
    $failed = @(& {
        function Register-PFCommand {}
        $os = if ($IsWindows) { 'windows' } else { 'linux' }
        . (Join-Path $repo "platform/$os/adapters/file-replacement.ps1")
        foreach ($name in 'replacement','clipboard','operations') { . (Join-Path $repo "components/files/$name.ps1") }
        function Get-FromClipboard { "FILE:$source" }
        function Remove-Item {
            param([Alias('Path')][string]$LiteralPath,[switch]$Force,[switch]$Recurse,$ErrorAction)
            if ($LiteralPath -cne $target) { throw 'Unexpected removal' }
            [IO.File]::Delete($target)
        }
        function Copy-Item { throw 'injected transfer error' }
        function Move-Item { throw 'injected transfer error' }
        function Publish-PFFile { throw 'injected transfer error' }
        foreach ($case in 'paste','move') {
            $root = Join-Path $sandbox $case
            $folder = [IO.Directory]::CreateDirectory((Join-Path $root 'dest')).FullName
            $source = Join-Path $root 'sample.txt'
            $target = Join-Path $folder 'sample.txt'
            [IO.File]::WriteAllText($source,'SOURCE')
            [IO.File]::WriteAllText($target,'VICTIM')
            $output = if ($case -eq 'paste') {
                Invoke-PFPasteFile -Path $folder -Force 6>&1
            } else {
                Invoke-GnuMove -Paths @($source,$target) -Force 6>&1
            }
            $sourceOK = [IO.File]::Exists($source) -and [IO.File]::ReadAllText($source) -ceq 'SOURCE'
            $targetOK = [IO.File]::Exists($target) -and [IO.File]::ReadAllText($target) -ceq 'VICTIM'
            $message = $output -join ' '
            Write-Host "$case injected=$($message -match 'injected transfer') source=$sourceOK originalDestination=$targetOK"
            if (!$sourceOK -or !$targetOK -or $message -notmatch 'injected transfer' -or $message -match '✅|COMPLETED') { $case }
        }
    })
    Assert-True (!$failed.Count) "failed replacement must preserve both originals ($failed)"

    # ---- FACT 1: Rename-Item cannot overwrite, even with -Force --------------
    Set-Content -LiteralPath (Join-Path $sandbox 'a.txt') -Value 'SOURCE'
    Set-Content -LiteralPath (Join-Path $sandbox 'b.txt') -Value 'VICTIM'
    $renameThrew = $false
    try { Rename-Item -LiteralPath (Join-Path $sandbox 'a.txt') -NewName 'b.txt' -Force -ErrorAction Stop }
    catch { $renameThrew = $true }
    Assert-True $renameThrew 'Rename-Item -Force still cannot overwrite an existing file'
    Assert-True ((Get-Content -LiteralPath (Join-Path $sandbox 'b.txt')) -eq 'VICTIM') 'and it leaves the target untouched'

    # ---- FACT 2: Move-Item -Force CAN, which is why the fix swaps the cmdlet -
    Move-Item -LiteralPath (Join-Path $sandbox 'a.txt') -Destination (Join-Path $sandbox 'b.txt') -Force -ErrorAction Stop
    Assert-True ((Get-Content -LiteralPath (Join-Path $sandbox 'b.txt')) -eq 'SOURCE') 'Move-Item -Force overwrites'
    Assert-True (-not (Test-Path -LiteralPath (Join-Path $sandbox 'a.txt'))) 'and consumes the source'

    # ---- FACT 3: without -ErrorAction Stop, a failed move never reaches catch
    # This is the fault all three sites shared, and the reason a green banner printed.
    Set-Content -LiteralPath (Join-Path $sandbox 'x.txt') -Value 'X'
    Set-Content -LiteralPath (Join-Path $sandbox 'y.txt') -Value 'Y'
    $reachedCatch = $false
    try { Move-Item -LiteralPath (Join-Path $sandbox 'x.txt') -Destination (Join-Path $sandbox 'y.txt') -ErrorAction SilentlyContinue }
    catch { $reachedCatch = $true }
    Assert-True (-not $reachedCatch) 'a failing Move-Item is NON-terminating: try/catch does not fire without -ErrorAction Stop'
    Assert-True (Test-Path -LiteralPath (Join-Path $sandbox 'x.txt')) 'and the file has demonstrably not moved'

    # Handler-level success, cancellation and verification cases live in replacement.ps1.
}
finally {
    Remove-Item -LiteralPath $sandbox -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host 'OK - failed file operations stop, verify, and never print a green banner.'
