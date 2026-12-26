# One registration expands to these passive manual, browser and completion entries.
function Get-PFYubiCatalog {
    $rows = @(
        ,@('', 'Show all YubiKey commands and when to use them.', 'help')
        ,@('setup', 'Start here. Install the tool if needed, check your key and set a first PIN if you want one.', 'install ykman FIDO')
        ,@('list', 'Show the keys connected to this computer.', 'USB')
        ,@('status', 'Show the key model, firmware and whether a FIDO PIN is set.', 'ykman')
        ,@('pin', 'Set a first PIN or change a PIN you know.', 'FIDO')
        ,@('ssh', 'Create or test an SSH key that uses your YubiKey.', 'hardware key FIDO')
        ,@('reset --dry-run', 'Preview what would be erased. Change nothing.', 'FIDO recovery')
        ,@('reset', 'Review and confirm permanent removal of the FIDO PIN and FIDO sign-ins on this key.', 'recovery')
    )
    foreach ($row in $rows) {
        $name = "yubi $($row[0])".TrimEnd()
        [pscustomobject]@{
            Name = $name
            Action = $row[0]
            Id = $name.Replace(' ', '.')
            Aliases = @()
            Section = '🔑 YubiKey'
            Platform = 'Both'
            Synopsis = $row[1]
            Example = $name.Replace('yubi','yubikey')
            Search = "YubiKey $($row[2])"
        }
    }
}

function Get-PFYubiWidth {
    if (Test-Path Function:Get-PFView) { return (Get-PFView).Width }
    try { $width = $Host.UI.RawUI.WindowSize.Width } catch { $width = 0 }
    if ($width -lt 32) { return 80 }
    return $width
}

function Write-PFYubiLine {
    param([string]$Text,[string]$Prefix='    ',[switch]$Warning)
    $limit = (Get-PFYubiWidth) - $Prefix.Length
    while ($Text.Length -gt $limit) {
        $cut = $Text.LastIndexOf(' ',$limit)
        if ($cut -lt 1) { break }
        $line = $Prefix + $Text.Substring(0,$cut)
        if ($Warning) { Write-Host $line -ForegroundColor Yellow } else { Write-Host $line }
        $Prefix = ' ' * $Prefix.Length
        $Text = $Text.Substring($cut+1)
    }
    if ($Warning) { Write-Host "$Prefix$Text" -ForegroundColor Yellow } else { Write-Host "$Prefix$Text" }
}

function Show-PFYubiWarning {
    Write-PFYubiLine 'This permanently erases the FIDO PIN and passkeys stored on this key. Existing FIDO2 and U2F sign-ins using this key will stop working, including hardware-backed SSH keys even if no SSH credentials appear in the stored list.' -Warning
    Write-PFYubiLine 'Make sure you have another way into every affected account. You will need to register the key again to use it with those accounts. If you know the current PIN, use yubi pin instead.'
    Write-PFYubiLine 'A preview cannot identify every affected account or verify recovery access.'
}

function Show-PFYubiReference {
    param([switch]$RowsOnly)
    if (!$RowsOnly) { Write-Host '  🔑 YubiKey' -ForegroundColor Cyan }
    Write-PFYubiLine 'Use yubi or yubikey for any command'
    foreach ($row in Get-PFYubiCatalog) {
        if ((Get-PFYubiWidth) -lt 60) {
            Write-Host "    $($row.Name)" -ForegroundColor Cyan
            Write-PFYubiLine $row.Synopsis '      '
        } else { Write-PFYubiLine $row.Synopsis ('    {0,-22}' -f $row.Name) }
    }
    if ($RowsOnly) { return }
    Write-Host ''
    Write-PFYubiLine 'Start with yubi setup. Use yubikey ssh for a local SSH check.'
    Write-PFYubiLine 'A FIDO credential is what a site or app registers when you sign in with the key.'
    Write-PFYubiLine 'Know your PIN? Use yubi pin. Forgot it? Check account recovery first.'
    Write-PFYubiLine 'Preview with yubi reset --dry-run. A reset also breaks hardware-backed SSH sign-ins.' -Warning
}
