# Real local reads in a synthetic, unborn repository. All UI handlers are spies.
$ErrorActionPreference='Stop'
$repo=(Resolve-Path "$PSScriptRoot/../..").Path
. "$repo/components/help/registry.ps1"
. "$repo/components/git/command.ps1"
. "$repo/components/core/powerflow.ps1"
function Write-PFFailure { param($Message) $script:rejections.Add($Message) }
function Show-PFHelpMenu { 'manual' }
function git { throw 'PowerFlow must invoke the application, never this function' }
$rejections=[Collections.Generic.List[string]]::new()
$binary=(Get-Command git -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
$lab=[IO.Directory]::CreateTempSubdirectory('pf-native-').FullName
$saved=@{}
Push-Location -LiteralPath $lab
try {
    foreach ($entry in Get-ChildItem Env: | Where-Object Name -like 'GIT_*') {
        $saved[$entry.Name]=$entry.Value
        [Environment]::SetEnvironmentVariable($entry.Name,$null)
    }
    $env:GIT_CONFIG_NOSYSTEM='1'
    $env:GIT_CONFIG_GLOBAL="$lab/empty"
    $env:GIT_OPTIONAL_LOCKS='0'
    foreach ($sub in 'objects','refs/heads') { [void][IO.Directory]::CreateDirectory("$lab/.git/$sub") }
    [IO.File]::WriteAllText("$lab/.git/HEAD","ref: refs/heads/demo`n")
    [IO.File]::WriteAllText("$lab/test 文.txt",'test')
    $expected=& $binary status --porcelain=v1 -- 'test 文.txt'
    if (!$expected -or $LASTEXITCODE) { throw 'Invalid Git fixture' }
    foreach ($result in @((pgit st --porcelain=v1 -- 'test 文.txt'),(pfw git status --porcelain=v1 -- 'test 文.txt'),(powerflow git -C $lab status --porcelain=v1 -- 'test 文.txt'))) {
        if ($result -cne $expected -or $LASTEXITCODE) { throw "Git arguments changed: $result" }
    }
    if ((pgit --version) -cne (& $binary --version) -or (pfw git -c 'demo.test=two words' config demo.test) -cne 'two words') { throw 'Native global options' }
    $null=pgit rev-parse --verify refs/heads/nothing 2>$null
    if ($LASTEXITCODE -ne 128 -or $rejections.Count) { throw 'Git error status lost' }
    $short='st:status lg:log br:branch df:diff sho:show sw:switch co:checkout ad:add ci:commit fe:fetch pl:pull ps:push cl:clone mg:merge rbs:rebase rs:restore re:remote tg:tag ss:stash bl:blame wt:worktree chp:cherry-pick'
    foreach ($entry in $short.Split(' ')) {
        $word,$full=$entry.Split(':')
        if ((Resolve-PFGitVerb $binary $word) -cne $full) { throw "Git shortcut $word" }
    }
    if ((Resolve-PFGitVerb $binary ST) -cne 'ST') { throw 'Case changed' }
    [IO.File]::WriteAllText("$lab/.git/config","[alias]`n st = rev-parse --is-inside-work-tree`n ui = rev-parse --is-inside-work-tree`n")
    if ((pgit st) -cne 'true' -or (pfw git ui) -cne 'true') { throw 'Local alias lost' }
    if ((pgit ui help) -cne 'manual') { throw 'PowerFlow help not passive' }
    foreach ($path in 'archive','cat-file','diff','-z','--binary') {
        [IO.File]::WriteAllText((Join-Path $lab $path),'text')
        $native=& $binary status --short -- $path
        $result=pgit status --short -- $path | Out-String
        if (!$native -or $native -cne $result.TrimEnd() -or $LASTEXITCODE -ne 0) { throw "Git pathspec mistaken for stream: $path" }
    }
    if ((pfw git -C $lab status --short -- archive) -cne '?? archive') { throw 'Git global options and literal path' }
    $null=pgit -C $lab status --porcelain=v2 -z -- archive
    $null=pgit status -z
    $null=pgit cat-file blob HEAD:path
    pgit status > result.txt
    if ($rejections.Count -ne 4 -or $LASTEXITCODE -ne 2 -or (Get-Item result.txt).Length) { throw "Stream checks $($rejections.Count) refusals, status $LASTEXITCODE, $((Get-Item result.txt).Length) bytes" }
    $calls=[Collections.Generic.List[string]]::new()
    foreach ($spec in @(
        'publish:git-a','branches:git-b','main:git-cm','branch delete demo:git-bd:demo',
        'branch force-delete demo:git-bd-force:demo','switch demo:git-c.sb:demo',
        'rollback create abc --force:git-rb:abc --force','rollback push:git-rba',
        'log:git-l','status:git-s','copy hash:git-p','stash:git-stash','remote:git-r',
        'cleanup --include-ignored:git-f:--include-ignored')) {
        $words,$handler,$tail=$spec.Split(':')
        Set-Item -LiteralPath "Function:$handler" -Value { $calls.Add("$($MyInvocation.MyCommand.Name) $args") }
        $tokens=$words.Split(' ')
        $prior=$calls.Count
        pgit --ui @tokens
        if ($calls.Count -ne $prior+1 -or $calls[-1] -cne "$handler $tail") { throw "UI dispatch $spec" }
    }
    pgit --ui branch DELETE demo
    if ($calls[-1] -cne 'git-bd demo') { throw 'Case inferred force' }
    pgit --ui branch delete demo --force
    pgit --ui rollback push abc
    pgit --ui cleanup --force
    if ($calls.Count -ne 15 -or $rejections.Count -ne 7) { throw 'Invalid UI operation ran' }
    Write-Host 'Verified 22 Git shortcuts, local alias ownership, native status, stream refusal and 14 UI actions.'
} finally {
    Pop-Location
    foreach ($name in 'GIT_CONFIG_NOSYSTEM','GIT_CONFIG_GLOBAL','GIT_OPTIONAL_LOCKS') { [Environment]::SetEnvironmentVariable($name,$null) }
    foreach ($key in $saved.Keys) { [Environment]::SetEnvironmentVariable($key,$saved[$key]) }
    if ((Split-Path $lab -Leaf) -like 'pf-native-*' -and (Split-Path $lab -Parent) -eq [IO.Path]::GetTempPath().TrimEnd('\','/')) {
        Remove-Item -LiteralPath $lab -Recurse -Force
    }
}
