# Read only the result of the current private session. No endpoint or transcript.

function Get-PFPrivateSshSessionResult {
    if ($script:PFPrivateSshLastResult) { return $script:PFPrivateSshLastResult }
    return [pscustomobject]@{ Success = $false; FailureKind = 'not-run'; ExitCode = $null }
}
