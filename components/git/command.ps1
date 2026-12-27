# Native Git and the explicit PowerFlow UI. Never evaluate command strings.
$script:PFGitShortcuts=[ordered]@{
    st='status'; lg='log'; br='branch'; df='diff'; sho='show'; sw='switch'; co='checkout'
    ad='add'; ci='commit'; fe='fetch'; pl='pull'; ps='push'; cl='clone'; mg='merge'
    rbs='rebase'; rs='restore'; re='remote'; tg='tag'; ss='stash'; bl='blame'; wt='worktree'; chp='cherry-pick'
}
$script:PFGitUI=[ordered]@{
    publish='git-a'; branches='git-b'; main='git-cm'; 'branch delete'='git-bd'; 'branch force-delete'='git-bd-force'
    switch='git-c.sb'; 'rollback create'='git-rb'; 'rollback push'='git-rba'; log='git-l'; status='git-s'
    'copy hash'='git-p'; stash='git-stash'; remote='git-r'; cleanup='git-f'
}
$script:PFGitUIShort=@{pub='publish';br='branches';sw='switch';lg='log';st='status'}

function Invoke-PFGitUI {
    param([object[]]$Argv)
    if (!$Argv.Count -or ($Argv.Count -eq 1 -and $Argv[0] -in 'help','-h','--help')) {
        Show-PFHelpMenu -Topic git -Focused; return
    }
    $verb="$($Argv[0])"
    if ($script:PFGitUIShort[$verb]) { $verb=$script:PFGitUIShort[$verb] }
    $skip=1
    if ($verb -in 'branch','rollback','copy') { $verb+=" $($Argv[1])"; $skip=2 }
    $tail=@($Argv | Select-Object -Skip $skip)
    $target=$script:PFGitUI[$verb]
    $valid=switch ($verb) {
        'switch' { $tail.Count -le 2 }
        'branch delete' { $tail.Count -eq 1 }
        'branch force-delete' { $tail.Count -eq 1 }
        'rollback create' { $tail.Count -eq 1 -or ($tail.Count -eq 2 -and $tail[1] -ceq '--force') }
        'cleanup' { !@($tail | Where-Object { $_ -cnotin '--include-ignored','--include-lockfiles' }).Count }
        default { !$tail.Count }
    }
    if (!$target -or !$valid -or ($tail.Count -and $verb -ne 'cleanup' -and "$($tail[0])" -match '^-') -or
        @($tail | Where-Object { $_ -is [array] -or !"$($_)".Trim() -or "$_" -match '\p{C}' }).Count) {
        Write-PFFailure 'Invalid Git UI action or arguments. Read pfw help git.'; return
    }
    & $target @tail
}

function Resolve-PFGitVerb {
    param($Application,[string]$First)
    if ($First -cnotin $script:PFGitShortcuts.Keys -and $First -cne 'ui') { return $First }
    # The current directory and effective Git configuration can change on
    # every invocation. A failed probe is never a reason to rewrite a verb.
    $owned=@(& $Application --list-cmds=main,others,alias 2>$null)
    if ($LASTEXITCODE -ne 0 -or !$owned.Count -or $First -in $owned -or
        $ExecutionContext.SessionState.InvokeCommand.GetCommand("git-$First",'Application')) { return $First }
    if ($First -ceq 'ui') { return '--ui' }
    $script:PFGitShortcuts[$First]
}

function Test-PFGitByteStream {
    param([object[]]$Argv,[bool]$Streamed)
    # Examine the subcommand and its options, never a pathspec or a
    # configuration value. Preserve the original argument vector for Git.
    $command=$null
    for ($i=0; $i -lt $Argv.Count; $i++) {
        $word=[string]$Argv[$i]
        if (!$command) {
            if ($word -cin '-C','-c','--git-dir','--work-tree','--namespace','--super-prefix','--config-env') { $i++; continue }
            if ($word.StartsWith('-')) { continue }
            $command=$word
            if ($command -cin 'cat-file','archive','fast-export','fast-import') { return $true }
            if ($Streamed -and $command -cin 'diff','show','hash-object','bundle') { return $true }
            continue
        }
        if ($word -ceq '--') { break }
        if ($word -cmatch '^-[a-zA-Z]*z[a-zA-Z]*$' -or $word -cin '--binary','--null') { return $true }
    }
    return $false
}

function Invoke-PFGit {
    param([object[]]$Argv,$Caller)
    $first=[string]$Argv[0]
    if ($first -ceq '--ui' -or ($first -ceq 'ui' -and $Argv.Count -eq 2 -and $Argv[1] -ceq 'help')) {
        Invoke-PFGitUI -Argv @($Argv | Select-Object -Skip 1); return
    }
    $app=$ExecutionContext.SessionState.InvokeCommand.GetCommand('git','Application')
    if (!$app) { Write-PFFailure 'Git is unavailable. Check the Git installation and PATH.'; $global:LASTEXITCODE=127; return }
    # A PowerShell function can decode native bytes when PowerShell owns the
    # output stream. Decline unsafe transfers before invoking even a write command.
    $streamed=$Caller.PipelineLength -gt $Caller.PipelinePosition -or $Caller.ExpectingInput
    $redirect=$false
    if ($Caller.Statement -match '>') {
        $tree=[Management.Automation.Language.Parser]::ParseInput($Caller.Statement,[ref]$null,[ref]$null)
        $redirect=[bool]$tree.Find({param($n) $n -is [Management.Automation.Language.FileRedirectionAst] -and $n.FromStream -in 'Output','All'},$true)
    }
    $verb=Resolve-PFGitVerb $app.Source $first
    if ($verb -ceq '--ui') { Invoke-PFGitUI -Argv @($Argv | Select-Object -Skip 1); return }
    if ($verb -cne $first) { $Argv[0]=$verb }
    if ($redirect -or (Test-PFGitByteStream $Argv $streamed)) {
        Write-PFFailure 'Use git directly for redirected or binary streams to keep the original bytes.'
        $global:LASTEXITCODE=2
        return
    }
    if ($Caller.ExpectingInput) { $input | & $app.Source @Argv }
    else { & $app.Source @Argv }
}

function Invoke-PFGitShortcut {
    if (!(Test-PFTaskInvocation $MyInvocation.InvocationName)) { return }
    try { $argv=Get-PFTaskArguments $MyInvocation $args }
    catch { Write-PFFailure $_.Exception.Message; return }
    if ($MyInvocation.ExpectingInput) { $input | Invoke-PFGit -Argv $argv -Caller $MyInvocation }
    else { Invoke-PFGit -Argv $argv -Caller $MyInvocation }
}
Register-PFTaskName pgit Invoke-PFGitShortcut '🎯 ENHANCED GIT WORKFLOW' 'Run native Git or open a PowerFlow Git tool'
