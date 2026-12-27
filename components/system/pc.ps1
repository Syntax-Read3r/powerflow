# Keep machine operations in their existing handlers, including all prompts.
function Invoke-PFPC {
    if (!(Test-PFTaskInvocation $MyInvocation.InvocationName)) { return }
    if (!$args.Count -or ($args.Count -eq 1 -and $args[0] -in 'help','-h','--help')) {
        Show-PFHelpMenu -Topic pc -Focused; return
    }
    foreach ($value in $args) {
        if ($value -is [array] -or !"$value".Trim() -or "$value" -match '\p{C}') { Write-PFFailure 'Invalid pc argument.'; return }
    }
    $tail=@($args | Select-Object -Skip 1)
    switch ($args[0]) {
        status { if (!$tail.Count -or ($tail.Count -eq 1 -and $tail[0] -eq '--educate')) { pc-whoami @tail; return } }
        { $_ -in 'system','ram','power','crashes','bios' } {
            $argv=@("--$_")+$tail
            pc-whoami @argv
            return
        }
        cap {
            if (!$tail.Count) { pc-cap; return }
            if ($tail.Count -eq 1 -and $tail[0] -eq 'restore') { pc-cap restore; return }
            if ($tail.Count -eq 2 -and $tail[0] -eq 'set' -and "$($tail[1])" -match '^\d{1,3}$' -and [int]$tail[1] -in 5..100) { pc-cap $tail[1]; return }
        }
        rename { if ($tail.Count -eq 1 -and $tail[0] -notmatch '^-') { pc-name @tail; return } }
        shutdown {
            if ($tail.Count -and !@($tail | Where-Object { "$_" -match '^-' }).Count) { shutdown @tail; return }
        }
        path { Invoke-PowerFlowCommand @args; return }
        settings { Invoke-PowerFlowCommand system @tail; return }
        startup {
            if (!$tail.Count -and ($MyInvocation.ExpectingInput -or $MyInvocation.PipelineLength -gt 1)) { start-folder list; return }
            Invoke-PowerFlowCommand startup apps @tail; return
        }
    }
    Write-PFFailure 'Check the command and its arguments. Use pc help.'
}
Register-PFTaskName pc Invoke-PFPC '🖥️ MACHINE HEALTH' 'Inspect the machine or manage power and startup'
