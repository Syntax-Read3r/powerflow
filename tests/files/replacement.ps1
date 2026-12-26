$ErrorActionPreference='Stop'
$repo=(Resolve-Path "$PSScriptRoot/../..").Path
$os=if ($IsWindows) { 'windows' } else { 'linux' }
function Register-PFCommand {}
foreach ($part in "platform/$os/adapters/file-replacement",'components/shared/outcome','components/shared/educate',
    'components/shared/flags','components/files/replacement','components/files/operations','components/files/clipboard','components/files/rename') {
    . (Join-Path $repo "$part.ps1")
}
function Check($ok,$why) { if (!$ok) { throw "FAIL $why" } }
function Get-FromClipboard { "FILE:$source" }
function Read-Host { throw 'Unexpected confirmation' }
function Put($file,$text) { [IO.File]::WriteAllText($file,$text) }
function ReadBytes($file) { [IO.File]::ReadAllText($file) }
$root=[IO.Directory]::CreateTempSubdirectory('pf-transfer-').FullName
Push-Location -LiteralPath $root
try {
    $dir=[IO.Directory]::CreateDirectory("$root/dest").FullName
    $source=Join-Path $root 'item [1].txt'
    $target=Join-Path $dir 'item [1].txt'
    foreach ($name in 'pf','paste-file','mvf','mv') {
        if ($name -eq 'mv') {
            if (!$IsWindows) { continue }
            Set-Alias mv mvf -Scope Local -Force
        }
        Put $source 'SOURCE'
        Put $target 'VICTIM'
        $copy=$name -in 'pf','paste-file'
        $out=if ($copy) { & $name --force --path $dir 6>&1 } else { & $name -f $source $dir 6>&1 }
        Check ((ReadBytes $target) -ceq 'SOURCE' -and [IO.File]::Exists($source) -eq $copy) "$name replacement $out"
        Put $source 'SOURCE'
        Put $target 'VICTIM'
        & {
            function Publish-PFFile { throw 'injected publish error' }
            $out=if ($copy) { & $name --force --path $dir 6>&1 } else { & $name -f $source $dir 6>&1 }
            Check (($out -join ' ') -match 'injected publish error' -and ($out -join ' ') -notmatch '✅') "$name failure $out"
        }
        Check ((ReadBytes $target) -ceq 'VICTIM' -and (ReadBytes $source) -ceq 'SOURCE') "$name originals"
    }
    pf --force 6>$null
    Check ((ReadBytes (Join-Path $root 'item [1] - Copy.txt')) -ceq 'SOURCE') 'auto-name'
    & {
        function Invoke-GnuMove { throw 'Unexpected move dispatch' }
        mvf --unknown $source $target 6>$null
        mvf --interactive --force $source $target 6>$null
        mvf --force --no-clobber $source $target 6>$null
    }
    foreach ($option in '--bogus','-fi','-fn','-n') {
        mvf $option $source $target 6>$null
        Check ((ReadBytes $target) -ceq 'VICTIM' -and (ReadBytes $source) -ceq 'SOURCE') "option $option"
    }
    Put (Join-Path $root '--detailed') 'literal'
    mvf -- --detailed other.txt 6>$null
    Check ((ReadBytes (Join-Path $root 'other.txt')) -ceq 'literal') 'end of flags'
    mvf -f $source $source 6>$null
    Check ((ReadBytes $source) -ceq 'SOURCE') 'same physical path'
    & {
        function Read-Host { Put $target 'CHANGE'; 'y' }
        Invoke-PFPasteFile -Path $dir 6>$null
        Check ((ReadBytes $target) -ceq 'CHANGE') 'concurrent write'
    }
    foreach ($leaf in 'occupied','../other.txt') {
        Put (Join-Path $dir 'occupied') 'KEEP'
        & {
            function Read-Host { param($Prompt) if ($Prompt -like 'Enter*') { $leaf } else { 'r' } }
            Invoke-PFPasteFile -Path $dir 6>$null
        }
        Check ((ReadBytes (Join-Path $dir 'occupied')) -ceq 'KEEP' -and (ReadBytes (Join-Path $root 'other.txt')) -ceq 'literal') 'manual collision'
    }
    & {
        function Copy-PFStage { param($Source,$Target) Put $Target 'BROKEN' }
        $out=Invoke-PFPasteFile -Path $dir -Force 6>&1
        Check (($out -join ' ') -match 'did not match' -and (ReadBytes $target) -ceq 'CHANGE') 'corrupt transfer'
    }
    foreach ($failure in 'access denied','disk full','interrupted') {
        & {
            function Copy-PFStage { param($Source,$Target) Put $Target 'S'; throw $failure }
            $out=Invoke-PFPasteFile -Path $dir -Force 6>&1
            Check (($out -join ' ') -match $failure -and (ReadBytes $target) -ceq 'CHANGE' -and (ReadBytes $source) -ceq 'SOURCE') $failure
        }
    }
    $link=Join-Path $root 'linked'
    $primary=Join-Path $root 'primary'
    Put $primary 'hard link'
    New-Item -ItemType HardLink -Path $link -Target $primary | Out-Null
    try {
        mvf -f $primary $link 6>$null
        Check ([IO.File]::Exists($link) -and [IO.File]::Exists($primary)) 'hardlink refused'
    } finally { [IO.File]::Delete($link) }
    if ($IsWindows) {
        $held=[IO.File]::Open($target,'Open','Read','None')
        try { $out=(Invoke-PFPasteFile -Path $dir -Force 6>&1) -join ' ' } finally { $held.Dispose() }
        Check ($out -notmatch '✅' -and (ReadBytes $target) -ceq 'CHANGE') 'real target lock'
    }
    if ($IsLinux -and (Test-Path /dev/shm) -and (Get-PFEntryIdentity '/dev/shm').Split(':')[0] -ne (Get-PFEntryIdentity $root).Split(':')[0]) {
        $volume=Join-Path /dev/shm ('pf-'+[guid]::NewGuid().ToString('N'))
        [void][IO.Directory]::CreateDirectory($volume)
        try {
            $second=Join-Path $volume 'across'
            Put $second 'OLD'
            $out=mvf -f $source $second 6>&1
            Check ((ReadBytes $second) -ceq 'SOURCE' -and ![IO.File]::Exists($source)) "cross-volume move $out"
            Put $source 'SOURCE'
        } finally { [IO.Directory]::Delete($volume,$true) }
    }
    [IO.File]::Delete($target)
    [void][IO.Directory]::CreateDirectory($target)
    mvf -f $source $dir 6>$null
    Check ([IO.Directory]::Exists($target) -and [IO.File]::Exists($source)) 'directory collision'
    [IO.Directory]::Delete($target)
    mvf $source 6>$null
    Push-Location $dir
    try {
        & { function Publish-PFFile { throw 'locked' }; mv-t 6>$null }
        Check ($script:MoveInHand -and [IO.File]::Exists($source)) 'held on failure'
        mv-t 6>$null
        Check (!$script:MoveInHand -and (ReadBytes $target) -ceq 'SOURCE') 'retry'
    } finally { Pop-Location }
    mvf $target 6>$null
    mv-c 6>$null
    Check (!$script:MoveInHand -and (ReadBytes $target) -ceq 'SOURCE') 'explicit cancel'
    & {
        function fzf {
            if ($args -notcontains '--print-query') { throw 'unexpected picker for direct filename' }
            $global:LASTEXITCODE=1
            $desired
        }
        $modes=[Collections.Generic.List[string]]::new()
        function Set-FileMode { param($Path,$Mode) $modes.Add("$Path|$Mode"); @{Supported=$true;Success=$true} }
        Put (Join-Path $root 'draft copy.md') 'text'
        $desired='café draft.md'
        rn 'draft copy.md' 6>$null
        Check (!$modes.Count -and (ReadBytes (Join-Path $root $desired)) -ceq 'text') 'direct positional rename'
        $desired='final.md'
        rn 'café draft.md' --chmod 600 6>$null
        Check ($modes.Count -eq 1 -and $modes[0] -ceq "$(Join-Path $root $desired)|600") 'chmod uses new path'
    }
    foreach ($exitCode in 1,130) {
        & {
            function fzf { $global:LASTEXITCODE=$exitCode }
            $out=(rn 6>&1) -join ' '
            Check ($out -match 'cancelled|No matching' -and $out -notmatch 'COMPLETED') 'picker empty or cancelled'
        }
    }
    Put (Join-Path $root 'A') 'one'
    Put (Join-Path $root 'B') 'two'
    mvf A missing/ 6>$null
    Check (Test-Path -LiteralPath A) 'trailing separator requires directory'
    mvf -v A B $dir 6>$null
    Check ((ReadBytes (Join-Path $dir 'A')) -ceq 'one' -and (ReadBytes (Join-Path $dir 'B')) -ceq 'two') 'multiple sources'
    [void][IO.Directory]::CreateDirectory("$root/directory")
    mvf directory moved 6>$null
    Check ([IO.Directory]::Exists("$root/moved")) 'non-colliding directory move'
    Put $source 'PICKED'
    Put (Join-Path $root 'item') 'OTHER'
    & {
        function fzf {
            $global:LASTEXITCODE=0
            if ($args -contains '--print-query') { 'renamed.txt' }
            else { $input | Where-Object { $_.Contains('item [1].txt') } }
        }
        $out=Invoke-PFRenameFile 6>&1
        Check ([IO.File]::Exists("$root/renamed.txt") -and (ReadBytes "$root/renamed.txt") -ceq 'PICKED' -and (ReadBytes "$root/item") -ceq 'OTHER') "picker $out"
    }
    Put $source 'SOURCE'
    Put $target 'TARGET'
    & {
        $nativeAssert=${function:Assert-PFTransferStamp}
        function Assert-PFTransferStamp {
            param($Path,$Expected,[switch]$Relocated)
            if ($Path -like '*previous') { throw 'injected readback failure' }
            & $nativeAssert $Path $Expected -Relocated:$Relocated
        }
        $out=(Invoke-PFPasteFile -Path $dir -Force 6>&1) -join ' '
        Check ($out -match 'injected readback' -and (ReadBytes $target) -ceq 'TARGET') "rollback $out"
    }
    Check (!(Get-ChildItem -LiteralPath $root -Recurse -Force -Filter '.powerflow-transfer-*')) 'no stranded staging'
    & {
        function Remove-PFTransferSource { throw 'source locked' }
        $out=(mvf -f $source $target 6>&1) -join ' '
        $record=Get-ChildItem -LiteralPath $dir -Recurse -Force -Filter recovery.json
        Check ($out -match 'Recovery files' -and $out -notmatch '✅' -and
            (ReadBytes $source) -ceq 'SOURCE' -and (ReadBytes $target) -ceq 'SOURCE' -and
            (ReadBytes (Join-Path $record.DirectoryName 'previous')) -ceq 'TARGET') "post-commit recovery $out"
    }
    & {
        $nativeAssert=${function:Assert-PFTransferStamp}
        function Assert-PFTransferStamp {
            param($Path,$Expected,[switch]$Relocated)
            if ($Path -like '*previous') { Put $target 'THIRD PARTY'; throw 'readback failed' }
            & $nativeAssert $Path $Expected -Relocated:$Relocated
        }
        $out=(Invoke-PFPasteFile -Path $dir -Force 6>&1) -join ' '
        Check ($out -match 'Automatic restoration could not be verified' -and $out -match 'Recovery files' -and
            (ReadBytes $target) -ceq 'THIRD PARTY' -and (ReadBytes $source) -ceq 'SOURCE') "blocked rollback $out"
    }
} finally {
    Pop-Location
    [IO.Directory]::Delete($root,$true)
}
Write-Host 'File replacement and picker cases passed.'
