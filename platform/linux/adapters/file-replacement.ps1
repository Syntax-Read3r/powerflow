# Require regular files, reject hard links, and compare device/inode at handoff.
function Get-PFEntryIdentity {
    param([string]$Path)
    $stat = (Get-Command stat -CommandType Application -ErrorAction Stop)[0].Source
    $id = & $stat -c '%d:%i:%h:%f:%u:%g' -- $Path 2>$null
    if ($LASTEXITCODE -ne 0 -or $id -notmatch '^(\d+):(\d+):(\d+):([0-9a-f]+):\d+:\d+$') { throw 'Cannot verify file identity.' }
    $kind = [Convert]::ToInt32($Matches[4],16) -band 0xf000
    if ($kind -eq 0x4000) { return "$($Matches[1]):$($Matches[2])" }
    if ($kind -ne 0x8000 -or $Matches[3] -ne '1') { throw 'Only regular, single-link files are supported.' }
    return $id
}

function Publish-PFFile {
    param([string]$Candidate,[string]$Target,[string]$Backup)
    if (!('PowerFlow.NativeRename' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
namespace PowerFlow {
    public static class NativeRename {
        [DllImport("libc",SetLastError=true)]
        public static extern int renameat2(int oldfd,string oldpath,int newfd,string newpath,uint flags);
    }
}
'@ -ErrorAction Stop
    }
    # RENAME_EXCHANGE keeps the exact displaced file. RENAME_NOREPLACE refuses a late arrival.
    $flags = if ($Backup) { 2 } else { 1 }
    if ([PowerFlow.NativeRename]::renameat2(-100,$Candidate,-100,$Target,$flags) -ne 0) {
        throw 'The filesystem could not safely publish this file. Check access and retry.'
    }
    if ($Backup) { [IO.File]::Move($Candidate,$Backup) }
}

function Copy-PFStage {
    param([string]$Source,[string]$Target)
    $cp = (Get-Command cp -CommandType Application -ErrorAction Stop)[0].Source
    & $cp -a -- $Source $Target
    if ($LASTEXITCODE -ne 0) { throw 'Could not stage the file with its permissions.' }
    $before = (Get-PFEntryIdentity $Source).Split(':')[3..5] -join ':'
    $after = (Get-PFEntryIdentity $Target).Split(':')[3..5] -join ':'
    if ($before -cne $after) { throw 'File permissions or ownership could not be preserved.' }
}
function New-PFTransferDirectory {
    param([string]$Path)
    $mkdir = (Get-Command mkdir -CommandType Application -ErrorAction Stop)[0].Source
    & $mkdir -m 700 -- $Path
    if ($LASTEXITCODE -ne 0) { throw 'Cannot create a private transfer folder.' }
}
