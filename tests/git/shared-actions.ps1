$ErrorActionPreference='Stop'
function Register-PFCommand {}
. "$PSScriptRoot/../../components/shared/outcome.ps1"
foreach ($part in 'commit','rollback','branches') { . "$PSScriptRoot/../../components/git/$part.ps1" }
$log=[Collections.Generic.List[string]]::new()
function git {
    $log.Add($args -join '|')
    $script:LASTEXITCODE=0
    if ($args[0] -eq $fail) { $script:LASTEXITCODE=1; return }
    switch ($args[0]) {
        rev-parse { if ($args[1] -eq '--git-dir') { '.git' } else { 'main' } }
        status { ' M path with spaces [abc]' }
        branch { if ($args[1] -eq '--show-current') { $active } }
        remote { 'fixture' }
        log { 'recent' }
        push { $script:LASTEXITCODE=1; 'rejected' }
    }
}
function fzf { $script:LASTEXITCODE=$picker; 'typed message' }
function Read-Host { $answers.Dequeue() }
function Assert-Action([bool]$Okay,$Why) { if (!$Okay) { throw "$Why ($log)" } }
$answers=[Collections.Generic.Queue[string]]::new()
$active='rollback-test'
foreach ($command in 'git-a','git-rba') {
    foreach ($fail in 'status','picker','--literal-pathspecs','commit','push') {
        $log.Clear()
        $picker=if ($fail -eq 'picker') { 130 } else { 0 }
        $result=(& $command 6>&1) -join ' '
        $steps=@($log | Where-Object { $_ -match '^(--literal-pathspecs|commit|push)\b' })
        $count=switch ($fail) { 'push' {3} 'commit' {2} '--literal-pathspecs' {1} default {0} }
        Assert-Action ($steps.Count -eq $count) "failure order $command $fail"
        if ($count) { Assert-Action ($steps[0] -ceq '--literal-pathspecs|add|--|.') 'literal subtree only' }
        if ($count -ge 2) {
            $prefix=if ($command -eq 'git-a') { 'commit - ' } else { '' }
            Assert-Action ($steps[1] -ceq "commit|-m|$($prefix)typed message") 'message binding'
        }
        if ($fail -eq 'push') { Assert-Action ($result -match 'commit.*local') 'local progress on failed push' }
        Assert-Action ($result -notmatch 'Successfully pushed|completed!') 'failed push cannot be green'
    }
}
$fail=''
foreach ($name in '-D',$active) {
    $log.Clear()
    git-bd $name 6>$null
    git-bd-force $name 6>$null
    Assert-Action (!($log -match '^branch\|-d')) 'invalid or current branch must survive'
}
$log.Clear()
git-bd topic 6>$null
git-bd-force topic 6>$null
Assert-Action ($log -ccontains 'branch|-d|topic' -and $log -ccontains 'branch|-D|topic') 'safe and force remain distinct'
foreach ($reply in 'no','REMOTE') {
    $log.Clear()
    $answers.Enqueue('DELETE')
    $answers.Enqueue($reply)
    Invoke-DeleteBranch topic both main 6>$null
    Assert-Action (($reply -eq 'REMOTE') -eq ($log -contains 'push|origin|--delete|refs/heads/topic')) 'remote requires separate consent'
    Assert-Action (($reply -eq 'REMOTE') -eq ($log -ccontains 'branch|-d|topic')) 'decline before either change'
}
Write-Host 'Git commit, push and deletion boundaries passed.'
