# Domain: Proxmox | File: resource-pool-search.ps1
# Purpose: Resolve visible pool IDs without mutating the inventory or normalising stored keys.
# Functions: Find-PmxPoolPath, Select-PmxPoolPath, Test-PmxPoolInteractive
# Depends: resource-pool-model.ps1, nav.ps1, shared.ps1

function Test-PmxPoolInteractive {
    param($Options)
    return (!$Options.Piped -and !$Options.DryRun -and !$Options.Json -and
        ![Console]::IsInputRedirected -and ![Console]::IsOutputRedirected -and
        !([Environment]::GetCommandLineArgs() -match '^-(?:noni|noninteractive)$'))
}

function Select-PmxPoolPath {
    param([string[]]$Paths,[string]$Query,[bool]$Suggest)
    $rows=@(for ($i=0;$i -lt $Paths.Count;$i++) {
        # A search column keeps typo and separator-insensitive matches selectable.
        "$($i+1)`t$($Paths[$i])`t$Query"
    })
    if (Test-PmxCanPick) {
        try {
            $selected=@($rows | fzf --no-multi --no-sort --no-extended --reverse --delimiter "`t" --with-nth 2,3 --query $Query --prompt 'Pool > ' --header 'Choose a full path for review. Esc cancels.')
            $exitCode=$LASTEXITCODE
        } catch { return @{Error='Pool picker failed.'} }
        if ($exitCode -eq 130) { return @{Error='Cancelled.'} }
        if ($exitCode -eq 1) { return @{Error='No pool selected. Try the full path.'} }
        $index=if ($selected.Count -eq 1) { [array]::IndexOf($rows,$selected[0]) } else { -1 }
        if ($exitCode -ne 0 -or $index -lt 0) { return @{Error='Invalid result from pool picker.'} }
    } else {
        for ($i=0;$i -lt $Paths.Count;$i++) { Write-Host "  $($i+1)  $($Paths[$i])" }
        $answer=Read-Host 'Pool number for review (Enter cancels)'
        if (!$answer) { return @{Error='Cancelled.'} }
        if ($answer -cnotmatch '^[1-9][0-9]{0,7}$' -or [int]$answer -gt $Paths.Count) { return @{Error='Invalid pool selection.'} }
        $index=[int]$answer-1
    }
    return @{Path=$Paths[$index]}
}

function Find-PmxPoolPath {
    param($Model,[string]$Query,$Options,[string]$Chosen,[switch]$Literal)
    $paths=@($Model.OrderedIds | Where-Object { $Model.Pools.ContainsKey($_) })
    $parts=$Query.Split('/')
    $parent=''
    for ($i=0;$i -lt $parts.Count-1;$i++) {
        $wanted=$parent+$parts[$i]
        $matchesHere=@($paths | Where-Object { $_ -eq $wanted })
        if (!$matchesHere.Count -and !$Literal) {
            $matchesHere=@($paths | Where-Object {
                $_.StartsWith($parent,[StringComparison]::Ordinal) -and
                ($_.Substring($parent.Length) -replace '[-_.]','') -eq ($parts[$i] -replace '[-_.]','')
            })
        }
        if ($matchesHere.Count -ne 1) { return @{Error='Missing or ambiguous parent. Check the full path with pmx pool list.'} }
        $parent=$matchesHere[0]+'/'
    }

    $leaf=$parts[-1]
    $key=($leaf -replace '[-_.]','').ToLowerInvariant()
    $target=$parent+$leaf
    $literalHits=@($paths | Where-Object { $_ -eq $target })
    if ($literalHits.Count -gt 1) { return @{Error="Case conflict: $($literalHits -join ', ')"} }
    if ($Literal -or ($parent -and $literalHits.Count)) {
        if ($literalHits.Count) { return @{Path=$literalHits[0]; Tier='literal'; Paths=$literalHits} }
        return @{Path=$target; Tier='missing'; Paths=@()}
    }
    if (!$key) { return @{Error='Use a pool name containing a letter or number.'} }
    $buckets=@{exact=@();prefix=@();contains=@();ordered=@();typo=@()}
    foreach ($id in $paths) {
        if ($parent -and $id.Substring(0,$id.LastIndexOf('/')+1) -cne $parent) { continue }
        $candidate=($id.Split('/')[-1] -replace '[-_.]','').ToLowerInvariant()
        if (!$candidate) { continue }
        if ($candidate -eq $key) { $buckets.exact+=$id; continue }
        if ($candidate.StartsWith($key)) { $buckets.prefix+=$id; continue }
        if ($candidate.Contains($key)) { $buckets.contains+=$id; continue }
        $offset=0
        foreach ($letter in $candidate.ToCharArray()) {
            if ($letter -eq $key[$offset]) { $offset++ }
            if ($offset -eq $key.Length) { break }
        }
        if ($offset -eq $key.Length) { $buckets.ordered+=$id; continue }
        if ($key.Length -le 128) { $buckets.typo+=,@($id,$candidate) }
    }
    $tier='exact'
    $choices=$buckets.exact
    if (!$choices.Count) {
        $tier='partial'
        $choices=$buckets.prefix+$buckets.contains+$buckets.ordered
    }
    if (!$choices.Count) {
        $tier='suggestion'
        # Only compute edit distance when there is no ordinary match. A swapped
        # pair of adjacent letters is also a likely typo in short pool names.
        foreach ($pair in $buckets.typo) {
            $candidate=$pair[1]
            if ($key.Length -eq $candidate.Length) {
                $i=0
                while ($i -lt $key.Length -and $key[$i] -eq $candidate[$i]) { $i++ }
                if ($i+1 -lt $key.Length -and $key[$i] -eq $candidate[$i+1] -and
                    $key[$i+1] -eq $candidate[$i] -and $key.Substring($i+2) -ceq $candidate.Substring($i+2)) {
                    $choices+=$pair[0]
                    continue
                }
            }
            if (Get-PFNearestName $key @($candidate)) { $choices+=$pair[0] }
        }
    }
    if (!$choices.Count -and $key.Length -gt 128) { return @{Error='Name too long for typo checking. Use an existing full path or review pmx pool create.'} }
    if (!$choices.Count) { return @{Path=$target; Tier='missing'; Paths=@()} }
    if (@($choices | Sort-Object -Unique).Count -ne $choices.Count) {
        return @{Error="Case conflict: $($choices -join ', ')"}
    }
    if ($Chosen) {
        if ($choices -cnotcontains $Chosen) { return @{Error='Pool choice changed.'} }
        $selected=$Chosen
    } elseif ($choices.Count -eq 1 -and $tier -ne 'suggestion') {
        $selected=$choices[0]
    } else {
        if (!(Test-PmxPoolInteractive $Options)) {
            return @{Error="Specify a full pool path. Candidates: $($choices -join ', ')";Paths=$choices}
        }
        $pick=Select-PmxPoolPath $choices $Query ($tier -eq 'suggestion')
        if ($pick.Error) { return $pick }
        $selected=$pick.Path
    }
    return @{Path=$selected; Tier=$tier; Paths=$choices}
}
