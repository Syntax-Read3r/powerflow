# Guest operations are defined once and used for dispatch and help. Operands have
# independent validators. Only the six explicitly marked reads permit the agent.
function Get-PmxGuestCatalog {
    $definitions = @(
        'access|Read||ssh|Inspect the verified guest association and available access.|SSH identity and Proxmox config'
        'link|Link|alias|ssh|Verify and save an existing srv association.|Strict SSH host verification and guest SMBIOS UUID'
        'unlink|Link||ssh|Remove the local guest association.|PowerFlow config'
        'whoami|Read||ssh,agent|Show the guest execution identity.|id'
        'os|Read||ssh,agent|Show guest distribution, kernel and architecture.|/etc/os-release and uname'
        'uptime|Read||ssh,agent|Show guest uptime.|uptime'
        'health|Read||ssh|Inspect guest load, memory, storage and failed units.|uptime, free, df, systemctl'
        'storage|Read||ssh|Inspect guest filesystems and mount points.|df -hT and lsblk'
        'network|Read||ssh,agent|Show guest interfaces, addresses, routes and DNS when available.|ip address, ip route or guest agent interfaces'
        'ports|Read||ssh|Inspect guest listening TCP and bound UDP sockets.|ss -lntup'
        'failed|Read||ssh|Show failed systemd units.|systemctl --failed'
        'hostname|Read||ssh,agent|Show guest static and running names.|hostnamectl and hostname'
        'hostname check|Read||ssh,agent|Compare the Proxmox display name with the Debian hostname.|hostnamectl and hostname'
        'hostname set|Change|hostname|ssh|Set an explicit Debian hostname.|hostnamectl and guarded hosts-file update'
        'hostname sync|Change||ssh|Apply the Proxmox name to Debian.|hostnamectl and guarded hosts-file update'
        'service list|Read||ssh|List system service runtime and boot states.|systemctl list-units and list-unit-files'
        'service status|Read|unit|ssh|Inspect one service and its boot state.|systemctl show'
        'service logs|Read|unit|ssh|Read bounded journal lines for one service.|journalctl -u'
        'service start|Change|unit|ssh|Start one service now.|systemctl start'
        'service stop|Change|unit|ssh|Stop one service now.|systemctl stop'
        'service restart|Change|unit|ssh|Restart one service.|systemctl restart'
        'service reload|Change|unit|ssh|Reload a service that supports reload.|systemctl reload'
        'service enable|Change|unit|ssh|Enable service startup at boot.|systemctl enable'
        'service disable|Change|unit|ssh|Disable service startup at boot.|systemctl disable'
        'user list|Read||ssh|Show local regular accounts.|/etc/passwd'
        'user show|Read|user|ssh|Inspect one local account and password status.|id and passwd -S'
        'user add|Change|user|ssh|Create a regular account with a locked password.|useradd -m'
        'user password|Change|user?|ssh|Interactively change the signed-in account password.|passwd'
        'user reset-password|Change|user|ssh|Interactively reset another eligible local password.|sudo passwd'
        'user lock|Change|user|ssh|Lock password authentication for an eligible account.|passwd -l'
        'user unlock|Change|user|ssh|Unlock a previously locked usable password.|passwd -u'
        'docker list|Read||ssh|Show running and stopped guest containers.|docker ps -a'
        'docker status|Read|container|ssh|Inspect a container state and network mode.|docker inspect --format'
        'docker ports|Read|container|ssh|Compare configured and active port publication.|docker inspect --format'
        'docker diagnose|Read|container|ssh|Explain observed container and port inconsistencies.|docker inspect --format and ip address'
        'docker logs|Read|container|ssh|Read bounded container logs.|docker logs --tail'
        'docker start|Change|container|ssh|Start an existing container.|docker start'
        'docker stop|Change|container|ssh|Gracefully stop one container.|docker stop'
        'docker restart|Change|container|ssh|Restart one container and verify state.|docker restart'
        'updates|Read||ssh|List cached package upgrade information.|apt-get -s upgrade'
        'upgrade|Change||ssh|Apply a verified conservative package plan.|apt-get -s upgrade and apt-get install --only-upgrade'
    )
    foreach ($definition in $definitions) {
        $fields = $definition.Split('|')
        $wordCount = ($fields[0] -split ' ').Count
        $type = $fields[2].TrimEnd('?')
        $operand = if ($fields[2].EndsWith('?')) { ' [user]' } elseif ($type -eq 'alias') { ' <srv-alias>' } elseif ($type -eq 'hostname') { ' <name>' } elseif ($type) { " <$type>" } else { '' }
        $logAction = $fields[0] -in @('service logs', 'docker logs')
        $syntax = "pmx guest <vm> $($fields[0])$operand"
        if ($logAction) { $syntax += ' [--lines N]' }
        $exampleValue = switch ($type) { alias { 'fixture-guest' }; hostname { 'new-lab' }; unit { 'docker' }; user { 'testuser' }; container { 'example-app' }; default { '' } }
        [pscustomobject]@{
            Id = $fields[0]; Words = @($fields[0] -split ' '); WordCount = $wordCount
            Effect = $fields[1]; Operand = $type; OptionalOperand = $fields[2].EndsWith('?')
            Methods = @($fields[3].Split(',')); Logs = $logAction
            Purpose = $fields[4]; Native = $fields[5]; Syntax = $syntax
            Example = "pmx guest 102 $($fields[0]) $exampleValue".TrimEnd()
        }
    }
}

function Test-PmxGuestOperand {
    param([string]$Kind, [string]$Value)
    switch ($Kind) {
        'alias' { return $Value -cmatch '^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$' }
        'hostname' { return (Test-PmxGuestName $Value) }
        'user' { return $Value -cmatch '^[a-z_][a-z0-9_-]{0,31}$' }
        'unit' { return $Value -cmatch '^[A-Za-z0-9][A-Za-z0-9_.@-]{0,126}$' -and $Value -notmatch '\.(socket|target|timer|mount|path|slice|scope|device|automount|swap)$' }
        'container' { return $Value -cmatch '^[A-Za-z0-9][A-Za-z0-9_.-]{0,127}$' }
        default { return $false }
    }
}

function Get-PmxGuestInvocation {
    param([object[]]$Arguments = @())
    $switches = Get-PmxGlobalSwitchMap
    $switches['all'] = 'All'
    $normalized = @($Arguments | ForEach-Object { switch -CaseSensitive ("$_") { '-j' { '--json' } '-t' { '--table' } default { "$_" } } })
    $parsed = ConvertFrom-PmxArguments -Arguments $normalized -ValueOptions @{ via = 'Via'; lines = 'Lines' } -SwitchOptions $switches -MaxPositionals 4
    # The shared parser includes rejected tokens in diagnostics. Account routes must
    # never echo a surplus value that might be a credential.
    $invalid = [pscustomobject]@{ Success = $false; Error = 'Invalid guest arguments. Use pmx help guest. Never put credentials in command arguments.' }
    if (-not $parsed.Success) { return $invalid }
    $positionals = @($parsed.Positionals)
    $options = $parsed.Options
    $fleet = $options.ContainsKey('All')
    if ($fleet) {
        if (($positionals -join ' ') -ine 'hostname check' -or $options.ContainsKey('Via')) { return $invalid }
        $selector = ''
        $actionWords = $positionals
    } else {
        if ($positionals.Count -lt 2 -or $positionals[0] -notmatch '^[A-Za-z0-9][A-Za-z0-9_.-]{0,127}$') { return $invalid }
        $selector = $positionals[0]
        $actionWords = @($positionals | Select-Object -Skip 1)
    }
    $route = @(Get-PmxGuestCatalog | Sort-Object WordCount -Descending | Where-Object {
        $actionWords.Count -ge $_.WordCount -and ($actionWords[0..($_.WordCount - 1)] -join ' ') -ieq $_.Id
    } | Select-Object -First 1)
    if (-not $route.Count) { return $invalid }
    $route = $route[0]
    $operands = @($actionWords | Select-Object -Skip $route.WordCount)
    if ($operands.Count -gt 1 -or ($operands.Count -and -not (Test-PmxGuestOperand $route.Operand $operands[0])) -or
        (-not $operands.Count -and $route.Operand -and -not $route.OptionalOperand)) { return $invalid }
    $via = if ($options.ContainsKey('Via')) { "$($options.Via)" } else { 'ssh' }
    if ($via -cnotin $route.Methods -or ($route.Effect -ne 'Read' -and ($options.ContainsKey('Json') -or $options.ContainsKey('Table'))) -or
        ($route.Effect -eq 'Read' -and $options.ContainsKey('DryRun')) -or ($options.ContainsKey('Json') -and $options.ContainsKey('Table'))) { return $invalid }
    $lines = 50
    if ($options.ContainsKey('Lines') -and (-not $route.Logs -or -not [int]::TryParse($options.Lines, [ref]$lines) -or $lines -lt 1 -or $lines -gt 500)) { return $invalid }
    return [pscustomobject]@{ Success = $true; Selector = $selector; Fleet = $fleet; Route = $route; Operand = $(if ($operands.Count) { $operands[0] } else { '' }); Options = $options; Via = $via; Lines = $lines }
}

function Get-PmxGuestInlineTopic {
    param([object[]]$Arguments = @())
    $words = @()
    $skip = $false
    foreach ($token in $Arguments) {
        if ($skip) { $skip = $false; continue }
        if ($token -in @('--via', '--lines')) { $skip = $true; continue }
        if ($token -like '-*' -or $token -eq '/?') { continue }
        $words += "$token"
    }
    if ('--all' -in $Arguments) { return @('guest', 'hostname', 'check') }
    if ($words.Count -lt 2) { return @('guest') }
    $tail = @($words | Select-Object -Skip 1)
    foreach ($route in @(Get-PmxGuestCatalog | Sort-Object WordCount -Descending)) {
        if ($tail.Count -ge $route.WordCount -and ($tail[0..($route.WordCount - 1)] -join ' ') -ieq $route.Id) { return @('guest') + $route.Words }
    }
    return @('guest')
}

function Add-PmxGuestHelpTopics {
    param($Topics)
    $catalog = @(Get-PmxGuestCatalog)
    foreach ($route in $catalog) {
        $flags = if ($route.Effect -eq 'Read') { ' [--json|--table]' } else { ' [--dry-run]' }
        if ('agent' -in $route.Methods) { $flags += ' [--via ssh|agent]' }
        $safety = switch ($route.Effect) {
            Read { 'Read only. SSH uses the verified guest login. Agent reads require explicit selection and may run as administrator.' }
            Link { 'Local mapping change. Preview, confirm and verify. Existing SSH trust and credentials remain independent.' }
            Change { 'Preview, confirm, recheck the same VM and object, then verify. Requires a verified guest SSH login and appropriate guest permissions.' }
        }
        if ($route.Logs) { $safety += ' Default 50 lines, maximum 500. Logs may contain sensitive data.' }
        if ($route.Id -eq 'user password' -or $route.Id -eq 'user reset-password') { $safety += ' Passwords are entered only in the native interactive terminal.' }
        $syntax = @($route.Syntax + $flags + ' [--explain] [--show-native]')
        if ($route.Id -eq 'hostname check') { $syntax += 'pmx guest --all hostname check [--json|--table]' }
        $Topics["guest $($route.Id)"] = [pscustomobject]@{
            Purpose = $route.Purpose; Story = 'Select a VM in Proxmox and use its independent guest connection.'
            Syntax = $syntax; Example = @($route.Example); Native = @($route.Native); Safety = $safety
        }
    }
    foreach ($group in @('service', 'user', 'docker')) {
        $members = @($catalog | Where-Object { $_.Words[0] -eq $group })
        $Topics["guest $group"] = [pscustomobject]@{ Purpose = "Manage guest $group operations."; Story = 'Choose the VM first, then the operation.'; Syntax = @($members.Syntax); Example = @($members[0].Example); Native = @($members.Native); Safety = 'Read the individual action help before changing guest state.' }
    }
    $Topics['guest hostname'].Syntax += @($catalog | Where-Object { $_.Id -like 'hostname *' } | ForEach-Object Syntax)
    $Topics['guest'] = [pscustomobject]@{ Purpose = 'Manage Debian inside a selected VM while preserving legacy local inventory.'; Story = 'Proxmox, the guest operating system and a saved SSH alias identify separate things.'; Syntax = @('pmx guest [vmid|name]') + @($catalog.Syntax) + @('pmx guest --all hostname check'); Example = @('pmx guest 102 access','pmx guest 102 hostname check','pmx guest 102 hostname sync --dry-run'); Native = @('Proxmox management queries and verified guest SSH operations'); Safety = 'Only previously verified SSH links permit guest changes. Agent reads are explicit. Use --dry-run to preview changes. Never include credentials in arguments.' }
    $shortcut = Get-Command guest -ErrorAction SilentlyContinue
    if ($shortcut.CommandType -eq 'Alias' -and $shortcut.Definition -eq 'Invoke-PmxGuestShortcut') { $Topics['guest'].Example += 'guest 102 hostname check' }
    else { $Topics['guest'].Safety += ' Use the canonical pmx guest syntax when the short name is occupied.' }
    $Topics['vm rename'] = [pscustomobject]@{ Purpose = 'Change the Proxmox display name.'; Story = 'The VM label and Debian hostname are separate.'; Syntax = @('pmx vm rename <vm> <name> [--dry-run]'); Example = @('pmx vm rename 102 new-lab --dry-run'); Native = @('qm set <vmid> --name <name> --digest <digest>'); Safety = 'Confirm the VM and configuration digest. Cloud-init name propagation requires review.' }
}
