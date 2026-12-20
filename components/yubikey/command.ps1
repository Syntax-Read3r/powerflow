# Deliberately unbound. Never print, forward or put rejected arguments into errors.
function yubi {
    $words = @($args)
    foreach ($word in $words) {
        if ($word -is [string] -and $word -in 'help','-h','--help','-help','/?','-?') {
            Show-PFYubiReference
            return
        }
    }
    if (!$words.Count) { Show-PFYubiReference; return }
    $valid = $words.Count -le 2
    foreach ($word in $words) {
        if ($word -isnot [string] -or $word -cnotmatch '\A[a-zA-Z-]+\z') { $valid = $false }
    }
    $action = if ($valid) { ($words -join ' ').ToLowerInvariant() }
    if (!$action -or $action -notin (Get-PFYubiCatalog).Action) {
        Write-Host 'Unsupported YubiKey command. Run yubi for help. Never put a PIN on the command line.' -ForegroundColor Yellow
        return
    }
    if ($PSVersionTable.PSVersion -lt [version]'7.4') { Write-Host 'Use PowerShell 7.4 or newer for YubiKey operations.'; return }
    if ($action -notin 'list','status','reset --dry-run' -and
        ($MyInvocation.ExpectingInput -or !(Test-PFYubiTerminal))) {
        Write-Host "Run yubi $action in an interactive terminal without redirected input or output."
        return
    }
    try {
        switch ($action) {
            'setup' { Invoke-PFYubiSetup }
            'list' { Show-PFYubiList }
            'status' { $null = Get-PFYubiStatus }
            'pin' { $null = Invoke-PFYubiPin }
            'ssh' { Invoke-PFYubiSsh }
            'reset --dry-run' { Invoke-PFYubiReset -Preview }
            'reset' { Invoke-PFYubiReset }
        }
    } catch {
        Write-Host 'Operation stopped. Check yubi status and any files before deciding what to do next.' -ForegroundColor Yellow
    }
}

function Invoke-PFYubiReset {
    param([switch]$Preview)
    $key = Get-PFYubiStatus
    Show-PFYubiWarning
    if (!$key) { return }
    if (!(Test-PFYubiChange $key)) { return }
    if ($key.ResetBlocked -or $key.Pin -notin 'Unset','Set','Blocked','Required','Temporary') {
        Write-Host 'Reset blocked or status uncertain. Consult the model-specific Yubico instructions.'
        return
    }
    if ($key.Tool.Version -ne '5.9.2') {
        Write-Host 'Reset requires the reviewed YubiKey Manager CLI 5.9.2 with reinsertion checks.'
        return
    }
    if ($Preview) { Write-Host 'Preview only. No changes made.'; return }
    if (!(Confirm-PFYubi "Continue to Yubico’s own reset confirmation?")) {
        Write-Host 'Cancelled before reset. Nothing changed.'
        return
    }
    Write-Host 'When prompted, remove and reinsert the same key. Follow the touch or hold instructions.'
    if (!(Confirm-PFYubiIdentity $key -Reset)) { return }
    $uncertain = 'Reset result unknown. Check yubi status before deciding what to do next.'
    try {
        $result = Invoke-PFYubiDevice $key.Tool Reset $key.Serial
        if (!$result.Success) { Write-PFYubiProblem $result.Kind; Write-Host $uncertain; return }
        $after = Get-PFYubiStatus -Expected $key -Quiet
    } catch { Write-Host $uncertain; return }
    if (!$after -or $after.Pin -ne 'Unset' -or !$after.Ordinary) {
        Write-Host "YubiKey Manager reported success. $uncertain"
        return
    }
    if (!(Confirm-PFYubi 'Set a new FIDO PIN now?')) {
        Write-Host 'FIDO reset complete. No new PIN was set. Run yubi pin when ready.'
        return
    }
    if (Invoke-PFYubiPin $after) { Write-Host 'FIDO reset complete. New PIN set.' }
    else { Write-Host 'FIDO reset complete. New PIN unverified. Check yubi status before using yubi pin.' }
}

Set-Alias -Name yubikey -Value yubi
Register-PFCommand -Name 'yubi' -Aliases @('yubikey') -Section '🔑 YubiKey' `
    -Synopsis (Get-PFYubiCatalog)[0].Synopsis -Example 'yubi setup'

Register-ArgumentCompleter -Native -CommandName yubi,yubikey -ScriptBlock {
    param($wordToComplete, $commandAst, $cursorPosition)
    $parts = $commandAst.CommandElements
    $position = $parts.Count - [int]([bool]$wordToComplete)
    $choices = if ($position -eq 1) {
        (Get-PFYubiCatalog).Action | Where-Object { $_ -and $_ -notmatch ' ' }
        'help'
    } elseif ($position -eq 2 -and $parts[1].Value -eq 'reset') { '--dry-run' }
    foreach ($choice in $choices) {
        if ($choice.StartsWith($wordToComplete, [StringComparison]::OrdinalIgnoreCase)) { $choice }
    }
}
