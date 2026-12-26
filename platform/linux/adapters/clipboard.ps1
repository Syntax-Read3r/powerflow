# ==============================================================================
# PowerFlow — Clipboard Adapter (Linux)
# ==============================================================================
# Domain   : Platform / Linux
# File     : platform/linux/adapters/clipboard.ps1
# Purpose  : Read and write the system clipboard via wl-clipboard / xclip / xsel
# Contract : Copy-ToClipboard, Get-FromClipboard, Test-ClipboardSupport
# Depends  : none
# ==============================================================================
#
# Linux has no built-in clipboard API — it belongs to the display server.
# Wayland and X11 use different tools, so detect once at load and cache it.
# ==============================================================================

function Get-ClipboardBackend {
    if ($script:PF_ClipboardBackend) { return $script:PF_ClipboardBackend }

    $isWayland = [bool]$env:WAYLAND_DISPLAY

    $script:PF_ClipboardBackend =
        if     ($isWayland -and (Get-Command wl-copy -CommandType Application -ErrorAction SilentlyContinue) -and (Get-Command wl-paste -CommandType Application -ErrorAction SilentlyContinue)) { 'wl-clipboard' }
        elseif (Get-Command xclip -CommandType Application -ErrorAction SilentlyContinue)                     { 'xclip' }
        elseif (Get-Command xsel -CommandType Application  -ErrorAction SilentlyContinue)                     { 'xsel' }
        elseif ((Get-Command wl-copy -CommandType Application -ErrorAction SilentlyContinue) -and (Get-Command wl-paste -CommandType Application -ErrorAction SilentlyContinue)) { 'wl-clipboard' }
        else                                                                          { 'none' }

    return $script:PF_ClipboardBackend
}

function Test-ClipboardSupport {
    return ((Get-ClipboardBackend) -ne 'none')
}

function Copy-ToClipboard {
    param([Parameter(Mandatory, ValueFromPipeline)][AllowEmptyString()][string]$Value)

    process {
        $ErrorActionPreference = 'Stop'
        switch (Get-ClipboardBackend) {
            'wl-clipboard' { $Value | wl-copy --trim-newline 2>$null | Out-Null }
            'xclip'        { $Value | xclip -selection clipboard 2>$null | Out-Null }
            'xsel'         { $Value | xsel --clipboard --input 2>$null | Out-Null }
            default { throw 'No clipboard tool available. Install wl-clipboard, xclip or xsel.' }
        }
        if ($LASTEXITCODE -ne 0) { throw 'Clipboard write failed. Check the display session.' }
    }
}

function Get-FromClipboard {
    $ErrorActionPreference = 'Stop'
    $lines = @(switch (Get-ClipboardBackend) {
        'wl-clipboard' { wl-paste --no-newline 2>$null }
        'xclip'        { xclip -selection clipboard -o 2>$null }
        'xsel'         { xsel --clipboard --output 2>$null }
        default { throw 'No clipboard tool available. Install wl-clipboard, xclip or xsel.' }
    })
    if ($LASTEXITCODE -ne 0) { throw 'Clipboard read failed. Check the display session.' }
    return ($lines -join "`n")
}
