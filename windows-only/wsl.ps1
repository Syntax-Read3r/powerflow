# ==============================================================================
# PowerFlow — WSL Launcher
# ==============================================================================
# Domain   : Terminal
# File     : windows-only/wsl.ps1
# Purpose  : Open Ubuntu/WSL tabs with path bridging from Windows to WSL filesystem
# Functions: open-ubuntu, open-wsl-simple
# Depends  : platform/windows/adapters/terminal.ps1
# ==============================================================================

function open-ubuntu {
    Open-PFWslTerminal | Out-Null
}

function open-wsl-simple {
    param([string]$ProfileName)
    Open-PFWslTerminal -ProfileName $ProfileName | Out-Null
}

# ── pwsh-h registration ───────────────────────────────────────────────────────
Register-PFCommand -Name 'open-ubuntu'     -Section '🐧 WSL (WINDOWS-ONLY)' -Synopsis 'open a WSL Ubuntu tab in Windows Terminal' -Platform 'Windows'
Register-PFCommand -Name 'open-wsl-simple' -Section '🐧 WSL (WINDOWS-ONLY)' -Synopsis 'open a named Windows Terminal profile' -Example 'open-wsl-simple -ProfileName "Demo Linux"' -Platform 'Windows'

# This typed shortcut is disabled unless the user has opted in. It does
# not define a command named wsl or intercept script execution.
function Get-PFWslExpansion {
    param([string]$Line)
    $tokens=$errors=$null
    $ast=[Management.Automation.Language.Parser]::ParseInput($Line,[ref]$tokens,[ref]$errors)
    if ($errors.Count -or $ast.EndBlock.Statements.Count -ne 1 -or $Line -match '[\r\n]') { return }
    $pipe=$ast.EndBlock.Statements[0]
    if ($pipe -isnot [Management.Automation.Language.PipelineAst] -or $pipe.PipelineElements.Count -ne 1 -or
        $pipe.Background -or $pipe.Extent.Text -cne $Line.Trim()) { return }
    $cmd=$pipe.PipelineElements[0]
    if ($cmd -isnot [Management.Automation.Language.CommandAst] -or $cmd.Redirections.Count -or $cmd.InvocationOperator -ne 'Unknown') { return }
    $e=$cmd.CommandElements
    if ($e.Count -notin 2,3 -or $e[0].Extent.Text -cne 'wsl' -or $e[1].Extent.Text -cne 'open') { return }
    if ($e.Count -eq 3 -and ($e[2] -isnot [Management.Automation.Language.StringConstantExpressionAst] -or
        $e[2].Value -match '^[-@]|[\p{C}]' -or !$e[2].Value.Trim() -or $e[2].Extent.Text -match '`')) { return }
    @{Start=$e[0].Extent.StartOffset;Length=$e[1].Extent.EndOffset-$e[0].Extent.StartOffset}
}

function Test-PFWslShortcutOwner {
    $owner=Get-Command wsl -ErrorAction SilentlyContinue
    (Test-PFTaskName wslo) -and $owner.CommandType -eq 'Application' -and
        $owner.Source -eq (Join-Path ([Environment]::SystemDirectory) 'wsl.exe')
}

# Only consume or remove the marker this launcher writes. A folder, a link
# or an unrelated file at the preference path belongs to somebody else.
function Get-PFWslChoice {
    $item=Get-Item -LiteralPath $script:PFWslChoice -Force -ErrorAction SilentlyContinue
    if (!$item) { return 'absent' }
    if ($item.PSIsContainer -or $item.LinkType -or $item.Length -gt 9) { return 'other' }
    if ((Get-Content -LiteralPath $item.FullName -Raw -ErrorAction SilentlyContinue) -cmatch '\Aenabled\r?\n\z') { return 'enabled' }
    return 'other'
}

function Initialize-PFWslShortcut {
    # Called from the interactive bootloader after the component scripts
    # have returned. The shared interactive check rejects nested .ps1 calls.
    $enabled=(Get-PFWslChoice) -eq 'enabled'
    if ($enabled -or $script:PFWslValidation) { Set-PFWslExpansion $enabled }
}

function Update-PFWslShortcutState {
    # Another profile or module can replace Enter, validation or the
    # launcher after activation. Withdraw stale help without rebinding.
    if (!$script:PFWslShortcutActive) { return }
    if ((Get-Module PSReadLine) -and $script:PFWslValidation -and
        [object]::ReferenceEquals((Get-PSReadLineOption).CommandValidationHandler,$script:PFWslValidation) -and
        (Get-PSReadLineKeyHandler -Chord Enter).Function -eq 'ValidateAndAcceptLine' -and
        (Test-PFWslShortcutOwner)) { return }
    $script:PFWslShortcutActive=$false
    $script:PFActionCache=$script:PFHelpNavigation=$script:PFFinderRows=$null
}

function Set-PFWslExpansion {
    param([bool]$Enable)
    if (!(Get-Module PSReadLine) -or !(Test-PFUpdateInteractive)) { return }
    $script:PFWslShortcutActive=$false
    $script:PFActionCache=$script:PFHelpNavigation=$script:PFFinderRows=$null
    $options=Get-PSReadLineOption
    if (!$options.PSObject.Properties['CommandValidationHandler']) { return }
    $enter=(Get-PSReadLineKeyHandler -Chord Enter).Function
    if ($script:PFWslValidation -and [object]::ReferenceEquals($options.CommandValidationHandler,$script:PFWslValidation)) {
        Set-PSReadLineOption -CommandValidationHandler $null
        if ($script:PFWslEnter -and $enter -eq 'ValidateAndAcceptLine') {
            Set-PSReadLineKeyHandler -Chord Enter -Function AcceptLine
            $enter='AcceptLine'
        }
    }
    $script:PFWslValidation=$null
    $script:PFWslEnter=$false
    if (!$Enable -or (Get-PSReadLineOption).CommandValidationHandler -or
        $enter -notin 'AcceptLine','ValidateAndAcceptLine' -or !(Test-PFWslShortcutOwner)) { return }
    Set-PSReadLineOption -CommandValidationHandler {
        param($CommandAst)
        if (!$script:PFWslShortcutActive -or $CommandAst.GetCommandName() -cne 'wsl' -or !(Test-PFWslShortcutOwner)) { return }
        $line=''; $cursor=0
        [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line,[ref]$cursor)
        $change=Get-PFWslExpansion $line
        if ($change) { [Microsoft.PowerShell.PSConsoleReadLine]::Replace($change.Start,$change.Length,'wslo') }
    }
    $script:PFWslValidation=(Get-PSReadLineOption).CommandValidationHandler
    if ($enter -eq 'AcceptLine') {
        Set-PSReadLineKeyHandler -Chord Enter -Function ValidateAndAcceptLine
        $script:PFWslEnter=$true
    }
    $script:PFWslShortcutActive=$true
}

function Invoke-PFWslLauncher {
    if ($MyInvocation.InvocationName -eq 'wslo' -and !(Test-PFTaskInvocation wslo)) { return }
    if ($args[0] -eq '--shortcut') {
        if ($args.Count -ne 2 -or $args[1] -notin 'on','off','status') {
            Write-PFFailure 'Use wslo --shortcut on, off or status.'; return
        }
        if ($args[1] -in 'on','off' -and (!(Test-PFUpdateInteractive) -or $MyInvocation.ExpectingInput -or $MyInvocation.PipelineLength -gt 1)) {
            Write-PFWarning 'Change this shortcut from an interactive PowerShell prompt.'; return
        }
        $choice=Get-PFWslChoice
        if ($args[1] -eq 'on') {
            if ($choice -eq 'other') { Write-PFWarning 'The shortcut preference path is in use. Its contents were preserved.'; return }
            Write-PFWarning 'This reserves typed wsl open for PowerFlow. Use wsl.exe open to run the native Linux command.'
            if ((Read-Host 'Enable this interactive shortcut? (y/N)') -ne 'y') { return }
            if (!(Test-PFWslShortcutOwner)) { Write-PFWarning 'Native WSL or launcher ownership is unavailable.'; return }
            Set-PFWslExpansion $true
            if ($script:PFWslShortcutActive -and $choice -eq 'absent') {
                try {
                    [void][IO.Directory]::CreateDirectory((Split-Path $script:PFWslChoice -Parent))
                    $stream=[IO.File]::Open($script:PFWslChoice,'CreateNew','Write','None')
                    try {
                        $bytes=[Text.Encoding]::UTF8.GetBytes("enabled`n")
                        $stream.Write($bytes,0,$bytes.Length)
                    } finally { $stream.Dispose() }
                } catch {
                    Set-PFWslExpansion $false
                    Write-PFWarning 'Could not save the shortcut. It was left off.'
                }
            }
        } elseif ($args[1] -eq 'off') {
            Set-PFWslExpansion $false
            if ($choice -eq 'enabled' -and (Get-PFWslChoice) -eq 'enabled') {
                try { Remove-Item -LiteralPath $script:PFWslChoice -ErrorAction Stop }
                catch { Write-PFWarning 'Disabled in this shell only. The saved preference could not be removed.' }
            } elseif ($choice -eq 'other') { Write-PFWarning 'An unrelated preference file was preserved.' }
        }
        Update-PFWslShortcutState
        if ($script:PFWslShortcutActive) { Write-Host 'Typed shortcut active. Use wsl open or wsl open "Demo Linux".' }
        else { Write-Host 'Typed shortcut inactive. Use wslo [profile]. Custom keyboard handlers are preserved.' }
        return
    }
    if (!$args.Count) { open-ubuntu; return }
    if ($args.Count -ne 1 -or $args[0] -isnot [string] -or !$args[0].Trim() -or $args[0] -match '^-|[\p{C}]') {
        Write-PFFailure 'Use wslo or wslo "Demo Linux".'; return
    }
    open-wsl-simple -ProfileName $args[0]
}
if (Get-Command Register-PFTaskName -ErrorAction SilentlyContinue) {
    Register-PFTaskName wslo Invoke-PFWslLauncher '🐧 WSL (WINDOWS-ONLY)' 'Request a Windows Terminal Linux profile'
    $script:PFWslChoice=Join-Path (Get-PowerFlowConfigPath) 'wsl-open.enabled'
}
