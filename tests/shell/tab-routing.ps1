# All terminal effects stop at recording adapters.
& {
    $calls=[Collections.Generic.List[string]]::new()
    function New-TerminalTab { param($Shell,$Path) $calls.Add("new $Shell"); $true }
    function Switch-TerminalTab { param($Index,$Direction) $calls.Add("go $Index$Direction"); $true }
    function Close-TerminalTabAt { param($Index) $calls.Add("close $Index"); $true }
    function Send-TerminalKeys { param($Keys) $calls.Add("send $Keys") }
    foreach ($bad in @('',0,10,-1,1.5,'3.0','1e0','abc',$null)) {
        close-t $bad 6>$null
        open-t $bad 6>$null
    }
    close-t 3 extra 6>$null
    if ($calls.Count) { throw "Invalid legacy target dispatched: $calls" }
    tab new 6>$null
    tab go 1 6>$null
    tab next 6>$null
    tab prev 6>$null
    tab close 9 6>$null
    terminal send TEST 6>$null
    term send TEST 6>$null
    open-t -Index 2 6>$null
    open-nt -Shell bash 6>$null
    foreach ($bad in @('',0,10,-1,1.5,'3.0','abc',$null)) {
        tab close $bad 6>$null
        tab go $bad 6>$null
    }
    tab close 3 extra 6>$null
    tab new cmd extra 6>$null
    tab wrong 6>$null
    terminal send 6>$null
    if (($calls -join '|') -cne 'new pwsh|go 1|go Next|go Prev|close 9|send TEST|send TEST|go 2|new bash') { throw "Tab calls: $calls" }
}
