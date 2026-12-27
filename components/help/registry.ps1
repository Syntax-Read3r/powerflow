# ==============================================================================
# PowerFlow — Command Registry
# ==============================================================================
# Domain   : Help
# File     : components/help/registry.ps1
# Purpose  : The one source of truth for what commands exist and what they do.
#            Every component registers its own commands; pwsh-h renders from here.
# Functions: Register-PFCommand, Get-PFCommandRegistry, Get-PFHelpSections
# Depends  : none — and it MUST load before every other component
# ==============================================================================
#
# WHY THIS EXISTS
#
# pwsh-h used to be a hand-drawn, 350-line wall of box characters in a file far away
# from the commands it documented. Nothing connected `function git-aa` to its menu row,
# so rows went missing (an audit found 4), went FALSE (`ls -t` was documented as "tree
# view" for a full version after 3.3.0 made -t the GNU time-sort), and every row needed
# hand-padding to exactly 80 chars (emoji width broke 11 of them).
#
# Now: each component calls Register-PFCommand right beside the functions it defines.
# Help metadata lives WITH the code, rendering is computed, and CI fails the release if
# a user-facing command exists without a registration (see release-validate.yml).
# ==============================================================================

# Registration order is preserved (bootloader load order), which keeps related
# commands adjacent within a section without any extra bookkeeping.
$script:PF_CommandRegistry = [ordered]@{}
$script:PFActionCache=$script:PFHelpNavigation=$script:PFFinderRows=$null

# Canonical section order — the fine-grained grouping. Sections are what a command
# registers into (and what `pwsh-h <section>` filters by); chapters (below) fold them
# into a handful of readable groups for the printed manual.
$script:PF_HelpSections = @(
    '🧭 SMART NAVIGATION & BOOKMARKS'
    '🎯 ENHANCED GIT WORKFLOW'
    '🐙 GITHUB BROWSER'
    '🚀 RELEASE WORKFLOWS'
    '📂 ENHANCED FILE OPERATIONS'
    '🎓 LEARN LINUX'
    '🐚 BASH BUILTINS'
    '🖥️ MACHINE HEALTH'
    '🐳 CONTAINERS'
    '⚡ PROXMOX VE'
    '🌐 SSH SERVERS'
    '🔑 YubiKey'
    '🗄️ DISK RECLAIM'
    '🪟 TERMINAL TABS'

    '⚙️ CONFIGURATION & SETTINGS'
    '🐧 WSL (WINDOWS-ONLY)'
)

# Chapters — the printed manual (`pwsh-h`) reads like a paper reference: a few broad
# groups, not thirteen small ones. Each chapter folds one or more sections together in
# the order they should appear. A section left out of every chapter still renders (under
# "MORE") so nothing silently vanishes — see Show-PFManual. `pwsh-h -a` (the fzf browser)
# and `pwsh-h <section>` stay on the fine-grained sections above.
$script:PF_HelpChapters = @(
    @{ Title = '🧭 NAVIGATION';     Sections = @('🧭 SMART NAVIGATION & BOOKMARKS') }
    @{ Title = '📂 FILES';          Sections = @('📂 ENHANCED FILE OPERATIONS') }
    @{ Title = '🎯 GIT & GITHUB';   Sections = @('🎯 ENHANCED GIT WORKFLOW', '🐙 GITHUB BROWSER') }
    @{ Title = '🚀 RELEASES';       Sections = @('🚀 RELEASE WORKFLOWS') }
    @{ Title = '🎓 LEARN LINUX';    Sections = @('🎓 LEARN LINUX', '🐚 BASH BUILTINS') }
    @{ Title = '🖥️ SYSTEM & DISK';  Sections = @('🖥️ MACHINE HEALTH', '🐳 CONTAINERS', '⚡ PROXMOX VE', '🌐 SSH SERVERS', '🗄️ DISK RECLAIM') }
    @{ Title = '🔑 YubiKey';        Sections = @('🔑 YubiKey') }
    @{ Title = '⚙️ SETUP & CONFIG'; Sections = @('⚙️ CONFIGURATION & SETTINGS', '🪟 TERMINAL TABS', '🐧 WSL (WINDOWS-ONLY)') }
)

<#
.SYNOPSIS
    Register a user-facing command so pwsh-h can render it. Call beside the function.
.DESCRIPTION
    -Name      the command as the user types it
    -Synopsis  ONE line, ~60 chars, present tense, no trailing period
    -Section   one of $script:PF_HelpSections (new sections: add there first)
    -Example   optional, shown in the detail view and fzf preview
    -Platform  Both (default) · Windows · Linux — filtered at render time
    -Aliases   short forms rendered inline and counted by the CI drift gate
    -ManualParent   group under this entry in the overview only
    -ManualHint     show any injected arguments or different defaults
#>
function Register-PFCommand {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$Synopsis,
        [Parameter(Mandatory)][string]$Section,
        [string]$Example,
        [ValidateSet('Both', 'Windows', 'Linux')][string]$Platform = 'Both',
        [string[]]$Aliases = @(),
        [string]$ManualParent,
        [string]$ManualHint
    )

    $script:PFActionCache=$script:PFHelpNavigation=$script:PFFinderRows=$null
    $script:PF_CommandRegistry[$Name] = [pscustomobject]@{
        Name     = $Name
        Synopsis = $Synopsis
        Section  = $Section
        Example  = $Example
        Platform = $Platform
        Aliases  = $Aliases
        ManualParent = $ManualParent
        ManualHint = $ManualHint
    }
}

<#
.SYNOPSIS
    The registry, filtered to the platform this shell is actually running on.
#>
function Get-PFCommandRegistry {
    $os = if ($script:PowerFlowOS -eq 'linux') { 'Linux' } else { 'Windows' }
    return @($script:PF_CommandRegistry.Values | Where-Object {
        $_.Platform -eq 'Both' -or $_.Platform -eq $os
    })
}

function Get-PFHelpSections { return $script:PF_HelpSections }
function Get-PFHelpChapters { return $script:PF_HelpChapters }

# Overview only. Injected arguments, defaults and legacy warnings still belong
# to the original handlers and stay visible in search, sections and detail.
function Get-PFManualEntries {
    $entries = @(Get-PFCommandRegistry)
    $related = @{}
    foreach ($row in $entries) {
        if (!$row.ManualParent -or $row.ManualParent -notin $entries.Name) { continue }
        $label = (@($row.Name) + $row.Aliases) -join ' / '
        if ($row.ManualHint) { $label += " $($row.ManualHint)" }
        $related[$row.ManualParent] += @($label)
    }
    foreach ($entry in $entries) {
        if ($entry.Name -in 'git-f','git-next','git-bd-force') { continue }
        if ($entry.ManualParent -and $related.ContainsKey($entry.ManualParent)) { continue }
        if ($related.ContainsKey($entry.Name)) {
            $entry | Select-Object *, @{n='Related';e={$related[$entry.Name]}}
        } else { $entry }
    }
}

# Register a single command target. A multi-word operation belongs to its dispatcher.
$script:PFTaskBindings=@{}
if (!$script:PFTaskAliases) { $script:PFTaskAliases=@{} }
function Register-PFTaskName {
    param([string]$Name,[string]$Target,[string]$Section,[string]$Synopsis)
    $existing=Get-Command $Name -ErrorAction SilentlyContinue
    if ($existing -and ![object]::ReferenceEquals($existing,$script:PFTaskAliases[$Name])) { return }
    if (!$existing) {
        if (!$script:PFTaskPath) { $script:PFTaskPath=$env:PATH }
        Set-Alias -Scope 1 -Name $Name -Value $Target
        $script:PFTaskAliases[$Name]=$ExecutionContext.SessionState.InvokeCommand.GetCommand($Name,'Alias')
    }
    $script:PFTaskBindings[$Name]=$Target
    Register-PFCommand -Name $Name -Section $Section -Synopsis $Synopsis
    Register-ArgumentCompleter -Native -CommandName $Name -ScriptBlock {
        param($word,$ast,$cursor)
        $command=$ast.GetCommandName()
        if (!(Test-PFTaskName $command)) { return }
        $parts=@(foreach ($element in $ast.CommandElements) {
            if ($element.Extent.EndOffset -le $cursor-$word.Length) { $element.Extent.Text }
        })
        Complete-PFHelpTopic ($parts -join ' ') $word -Execution
    }
}

function Test-PFTaskName {
    param([string]$Name)
    if (!$script:PFTaskBindings -or !$script:PFTaskBindings[$Name]) { return $false }
    $alias=$ExecutionContext.SessionState.InvokeCommand.GetCommand($Name,'Alias')
    return ($alias -and [object]::ReferenceEquals($alias,$script:PFTaskAliases[$Name]) -and $alias.Definition -ceq $script:PFTaskBindings[$Name])
}

function Update-PFTaskBindings {
    if (!$script:PFTaskBindings.Count) { return }
    $shadowed=@(Get-Command -Name @($script:PFTaskBindings.Keys) -CommandType Alias,Function,Cmdlet -All -ListImported -ErrorAction Ignore |
        Where-Object CommandType -ne Alias)
    $active=foreach ($key in $script:PFTaskBindings.Keys) {
        if (Test-PFTaskName $key) {
            if ($key -in $shadowed.Name -or
                ($script:PFTaskPath -cne $env:PATH -and $ExecutionContext.SessionState.InvokeCommand.GetCommand($key,'Application,ExternalScript'))) {
                # Only remove the alias if this is still the one installed above.
                Remove-Alias -Name $key -Scope Script -ErrorAction SilentlyContinue
                continue
            }
            $key
        }
    }
    $script:PFTaskPath=$env:PATH
    if ($script:PFWslShortcutActive) { Update-PFWslShortcutState }
    $stamp=$active -join '|'
    if ($stamp -cne $script:PFTaskStamp) {
        $script:PFActionCache=$script:PFHelpNavigation=$script:PFFinderRows=$null
        $script:PFTaskStamp=$stamp
    }
}

# A PATH change or a new function may have appeared under our alias
# since startup. Withdraw it and stop this call rather than retrying it.
function Test-PFTaskInvocation {
    param([string]$Name)
    if (!$script:PFTaskBindings[$Name]) { return $true }
    Update-PFTaskBindings
    if (Test-PFTaskName $Name) { return $true }
    Write-PFFailure "Another command now owns $Name. Check Get-Command $Name before continuing."
    $false
}

# PowerShell consumes a bare -- before invoking a function. Use token extents
# only to restore that argument. Never evaluate the original statement.
function Get-PFTaskArguments {
    param($Invocation,[object[]]$Argv)
    if ($Invocation.Statement -match '(?:^|\s)--(?:\s|$)') {
        $ast=[Management.Automation.Language.Parser]::ParseInput($Invocation.Statement,[ref]$null,[ref]$null)
        $elements=$ast.EndBlock.Statements[0].PipelineElements[0].CommandElements
        for ($i=1; $i -lt $elements.Count; $i++) {
            if ($elements[$i].Extent.Text -cne '--') { continue }
            if ($elements.Count -ne $Argv.Count+2) { throw "Pass literal arguments individually or quote '--'." }
            $list=[Collections.Generic.List[object]]::new()
            $list.AddRange([object[]]$Argv)
            $list.Insert($i-1,'--')
            return ,$list.ToArray()
        }
    }
    return ,$Argv
}
