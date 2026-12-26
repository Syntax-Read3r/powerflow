$ErrorActionPreference='Stop'
$repo=(Resolve-Path "$PSScriptRoot/../..").Path
function Register-PFCommand {}
. "$repo/components/git/reset.ps1"
function Check($ok,$why) { if (!$ok) { throw "FAIL $why" } }
$root=[IO.Directory]::CreateTempSubdirectory('pf-git-').FullName
Push-Location -LiteralPath $root
try {
    $calls=[Collections.Generic.List[string]]::new()
    function Confirm-PFCleanup { param($Action) $calls.Add($Action); $true }
    function npm { $calls.Add("npm $args"); $global:LASTEXITCODE=0 }
    Set-Content package.json '{}'
    Set-Content package-lock.json 'original'
    [void][IO.Directory]::CreateDirectory("$root/.next")
    & {
        function Remove-Item { throw 'cache locked' }
        $out=(git-next 6>&1) -join ' '
        Check ($out -match 'cache locked' -and !($calls -match 'npm') -and (Test-Path .next)) "stop before install $out"
    }
    & {
        function npm { $global:LASTEXITCODE=2 }
        $out=(git-next 6>&1) -join ' '
        Check ($out -match 'npm ci failed' -and $out -notmatch '✅') 'failed install'
    }
    $out=(git-next 6>&1) -join ' '
    Check ($calls.Contains('npm ci') -and (Get-Content package-lock.json) -eq 'original') "lockfile preservation $out"
    [void][IO.Directory]::CreateDirectory("$root/.next/deep/.git")
    $out=(git-next 6>&1) -join ' '
    Check ($out -match 'Nested repository' -and (Test-Path "$root/.next/deep/.git")) 'nested build repository protected'
    [IO.Directory]::Delete("$root/.next",$true)
    if (!(Get-Command git -CommandType Application -ErrorAction Ignore)) {
        Write-Host 'SKIP real repository fixture (Git unavailable)'
        return
    }
    git init --quiet --initial-branch=main
    if ($LASTEXITCODE -ne 0) { throw 'Could not create a test repository' }
    Set-Content tracked.txt 'original'
    Set-Content .gitignore '*.ignored'
    git add -- tracked.txt package-lock.json .gitignore package.json
    git -c user.email=test@example.invalid -c user.name=Fixture -c commit.gpgsign=false -c core.hooksPath=/dev/null commit -qm baseline
    if ($LASTEXITCODE -ne 0 -or (git remote)) { throw 'Expected a disposable repository with no remotes' }
    Set-Content tracked.txt 'staged'
    git add -- tracked.txt
    Set-Content tracked.txt 'work'
    Set-Content package-lock.json 'edited'
    Set-Content -LiteralPath 'file [1].txt' 'scratch'
    Set-Content keep.ignored 'private'
    & {
        function Confirm-PFCleanup { $false }
        git-f 6>$null
        Check ((Get-Content tracked.txt) -eq 'work') 'cancellation'
    }
    & {
        function Confirm-PFCleanup { Set-Content tracked.txt 'changed after approval'; $true }
        $out=(git-f 6>&1) -join ' '
        Check ($out -match 'changed after preview' -and (Test-Path -LiteralPath 'file [1].txt')) "changed preview $out"
    }
    $out=(git-f 6>&1) -join ' '
    Check ($out -match 'cleanup completed' -and !(Test-Path -LiteralPath 'file [1].txt') -and (Get-Content tracked.txt) -eq 'original') "scoped cleanup $out"
    Check ((Get-Content package-lock.json) -eq 'edited' -and (Get-Content keep.ignored) -eq 'private') 'protected defaults'
    git-f --include-ignored --include-lockfiles 6>$null
    Check ($calls.Contains('include lockfiles') -and $calls.Contains('delete ignored files') -and
        !(Test-Path keep.ignored) -and (Get-Content package-lock.json) -eq 'original') 'exceptional scope requires separate consent'
    git init --quiet nested
    Set-Content nested/local.txt 'user file'
    $out=(git-f 6>&1) -join ' '
    Check ((Test-Path nested/local.txt) -and $out -notmatch '✅') 'nested repository retained'
} finally {
    Pop-Location
    Remove-Item -LiteralPath $root -Recurse -Force
}
Write-Host 'Git cleanup safeguards passed.'
