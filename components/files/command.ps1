# Exact verbs. Keep the ambiguous one-operand move rule on mvf alone.
$script:PFFileVerbs=@{cp='copy';st='status';mv='move';rn='rename';del='delete'}
function Invoke-PFFile {
    if (!(Test-PFTaskInvocation $MyInvocation.InvocationName)) { return }
    if (!$args.Count -or ($args.Count -eq 1 -and $args[0] -in 'help','-h','--help')) {
        Show-PFHelpMenu -Topic file -Focused; return
    }
    foreach ($arg in $args) {
        if ($arg -is [array] -or !"$arg".Trim() -or "$arg" -match '\p{C}') { Write-PFFailure 'Invalid file argument.'; return }
    }
    $self=if (Test-PFTaskName file) { 'file' } else { 'f' }
    $verb="$($args[0])"
    if ($MyInvocation.InvocationName -eq 'f' -and $script:PFFileVerbs[$verb]) { $verb=$script:PFFileVerbs[$verb] }
    try { $tokens=Get-PFTaskArguments $MyInvocation $args }
    catch { Write-PFFailure $_.Exception.Message; return }
    $tail=@($tokens | Select-Object -Skip 1)
    switch ($verb) {
        copy   { if ($tail.Count -eq 1) { copy-file -filePath $tail[0]; return } }
        paste  { paste-file @tail; return }
        rename { rn @tail; return }
        status { if (!$tail.Count) { mvf; return } }
        put    { if (!$tail.Count) { mv-t; return } }
        cancel { if (!$tail.Count) { mv-c; return } }
        cut {
            if ($tail.Count -eq 2 -and $tail[0] -eq '--') { mvf '--' $tail[1]; return }
            if ($tail.Count -eq 1 -and $tail[0] -notmatch '^-') { mvf '--' $tail[0]; return }
        }
        move {
            $parsed=Split-GnuArgs -Argv $tail -LongMap @{force='f';'no-clobber'='n';verbose='v';interactive='i'}
            if (!$parsed.Unknown.Count -and $parsed.Paths.Count -ge 2) {
                $flags=$parsed.Flags
                if (@('i','n','f' | Where-Object { $flags.ContainsKey($_) }).Count -gt 1) {
                    Write-PFFailure 'Choose only one of --interactive, --no-clobber and --force.'; return
                }
                Invoke-GnuMove -Paths $parsed.Paths -Self "$self move" -Force:($flags.ContainsKey('f')) -NoClobber:($flags.ContainsKey('n')) -ShowVerbose:($flags.ContainsKey('v'))
                return
            }
            Write-PFFailure "Nothing moved or held. Use $self move <source> <destination> or $self cut <source>."
            return
        }
        delete {
            $parsed=Split-GnuArgs -Argv $tail -LongMap @{recursive='r';force='f';verbose='v';interactive='i';dir='d'}
            if (!$parsed.Unknown.Count -and $parsed.Paths.Count) { del @tail; return }
        }
    }
    Write-PFFailure "No file action taken. Check the verb and required paths with $self help."
}
foreach ($name in 'file','f') {
    Register-PFTaskName $name Invoke-PFFile '📂 ENHANCED FILE OPERATIONS' 'Manage files and held moves'
}
