# The main manual teaches the explicit modes. Older names still resolve
# to the correct action on an exact lookup, even when /usr/bin/file wins.
function Assert-PFFileHelp {
    param([string]$Manual)
    foreach ($verb in 'delete','status','cut','move') {
        if ($Manual -notmatch "\b(?:f|file)\s+$verb\b") { throw "Missing file action in the manual: $verb" }
    }

    $prior=@{del='delete';mvf='status'}
    foreach ($name in $prior.Keys) {
        if ((Get-Command $name -ErrorAction Stop).CommandType -ne 'Function') { throw "Missing file function: $name" }
        $detail=(pwsh-h $name 6>&1) -join ' '
        $verb=$prior[$name]
        if ($detail -notmatch "\b(?:f|file)\s+$verb\b" -or $detail -notmatch "Previous name\s+$name\b") {
            throw "Expected exact help for $name to identify its current action: $verb"
        }
    }
}
