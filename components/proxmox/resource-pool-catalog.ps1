# Domain: Proxmox | File: resource-pool-catalog.ps1
# Purpose: Define resource-pool routes, validation and offline help.
# Functions: Get-PmxPoolCatalog, Add-PmxPoolHelpTopics, Test-PmxPoolId, Invoke-PmxPoolCommand
# Depends: shared.ps1, resource-pool-read.ps1 and resource-pool-change.ps1

function Get-PmxPoolCatalog {
    $index = 'pvesh get /pools --output-format json'
    $inventory = 'pvesh get /cluster/resources --type vm --output-format json'
    $detail = 'pvesh get /pools --poolid <pool> --output-format json'
    $read = 'Read only. No guest login or membership changes.'
    @(
        [pscustomobject]@{
            Topic='tree'; Syntax='pmx tree'; Count=0; Change=$false
            Purpose='Show the cluster hierarchy, guest owners, kinds and power states.'
            Story='Guests appear once. Empty groups stay visible. Uncertain membership has its own group.'
            Example=@('pmx tree','pmx tree -j'); Native=@($index,$inventory); Safety=$read
        }
        [pscustomobject]@{
            Topic='pool list'; Syntax='pmx pool list'; Count=0; Change=$false
            Purpose='List the full paths of visible resource pools, including empty pools.'
            Story='Direct counts exclude child pools. Subtree counts include every descendant.'
            Example=@('pmx pool list -t','pmx pool list --json'); Native=@($index,$inventory); Safety=$read
        }
        [pscustomobject]@{
            Topic='pool status'; Syntax='pmx pool status <pool>'; Count=1; Change=$false
            Purpose='Inspect one exact pool path, its direct members and its child groups.'
            Story='Pool IDs are case-sensitive. Storage and other resources are counted separately.'
            Example=@('pmx pool status Web','pmx pool status Web/Demo -j')
            Native=@($index,$inventory,$detail); Safety=$read
        }
        [pscustomobject]@{
            Topic='pool create'; Syntax='pmx pool create <pool>'; Count=1; Change=$true
            Purpose='Create one empty resource pool under an existing parent or at the root.'
            Story='Use one to three levels. Start each segment with a letter. Existing pools are left alone.'
            Example=@('pmx pool create Web --dry-run','pmx pool create Web/Reports --dry-run')
            Native=@('pvesh create /pools --poolid <pool>')
            Safety='Requires interactive confirmation and a fresh check. Parent permissions may apply.'
        }
        [pscustomobject]@{
            Topic='pool move'; Syntax='pmx pool move <vm> <pool>'; Count=2; Change=$true
            Purpose='Assign or transfer one QEMU VM or template to an existing resource pool.'
            Story='Use a VMID or unique name. The VM keeps its owner, disks, network and power state.'
            Example=@('pmx pool move 204 Development --dry-run','pmx pool move demo-stage Development --explain --dry-run')
            Native=@('pvesh set /pools --poolid <pool> --vms <vmid>', 'Verified transfer only: add --allow-move 1')
            Safety='Review inherited permissions and pool-based backup selection. Confirmation and revalidation required.'
        }
    )
}

function Add-PmxPoolHelpTopics {
    param($Topics)
    $catalog = @(Get-PmxPoolCatalog)
    foreach ($route in $catalog) {
        $flags = if ($route.Change) { '[--dry-run]' } else { '[--json|-j|--table|-t]' }
        $Topics[$route.Topic] = [pscustomobject]@{
            Purpose=$route.Purpose; Story=$route.Story; Example=$route.Example
            Syntax="$($route.Syntax) $flags [--explain] [--show-native]"
            Native=$route.Native; Safety=$route.Safety
        }
    }
    $Topics['pool'] = [pscustomobject]@{
        Purpose='Inspect resource pools and manage guest membership.'
        Story='Use pmx tree for the hierarchy. The separate pmx pools command shows storage and ZFS.'
        Syntax=@($catalog.Syntax)
        Example=@('pmx pool status Web/Demo','pmx pool move 204 Development --dry-run')
        Native=@('pveum pool list','pvesh get /pools','pvesh create /pools','pvesh set /pools')
        Safety='List and status are read only. Create and move require interactive confirmation.'
    }
}

function Test-PmxPoolId {
    param($Value,[switch]$New)
    if ($Value -isnot [string]) { return $false }
    $segment = if ($New) { '[A-Za-z][A-Za-z0-9._-]*' } else { '(?!\.{1,2}(?:/|\z))[A-Za-z0-9._][A-Za-z0-9._-]*' }
    return $Value -cmatch "\A$segment(?:/$segment){0,2}\z"
}

function Invoke-PmxPoolCommand {
    param([string]$Group, [object[]]$Arguments)
    $topic = 'tree'
    if ($Group -eq 'pool') {
        if (!$Arguments.Count) { Show-PmxTopicHelp 'pool'; return }
        $topic = "pool $($Arguments[0])"
        $Arguments = Get-PmxCommandTail -Arguments $Arguments -Start 1
    }
    $route = Get-PmxPoolCatalog | Where-Object { [string]::Equals($_.Topic,$topic,[StringComparison]::OrdinalIgnoreCase) }
    if (!$route) { Write-Host 'Unknown pool action. Run pmx help pool.' -ForegroundColor Red; return }

    $switches = @{ 'explain'='Explain'; 'show-native'='ShowNative' }
    if ($route.Change) { $switches['dry-run']='DryRun' }
    else { $switches['json']='Json'; $switches['table']='Table' }
    $tokens = @(foreach ($arg in $Arguments) {
        switch -CaseSensitive ($arg) { '-j' { '--json' } '-t' { '--table' } default { $arg } }
    })
    $parsed = ConvertFrom-PmxArguments -Arguments $tokens -SwitchOptions $switches -MinPositionals $route.Count -MaxPositionals $route.Count
    $options = $parsed.Options
    if (!$parsed.Success -or ($options.Json -and $options.Table) -or $tokens -ccontains '--') {
        Write-Host "Check arguments and flags. Usage: $($route.Syntax). Run pmx help $($route.Topic)." -ForegroundColor Red
        return
    }
    $poolId = $parsed.Positionals[-1]
    if ($route.Count -and !(Test-PmxPoolId $poolId -New:($route.Topic -eq 'pool create'))) {
        Write-Host 'Invalid pool path. Use up to three levels like Web/Demo. Start new segments with a letter.' -ForegroundColor Red
        return
    }
    if ($route.Change) {
        $selector = $parsed.Positionals[0]
        if ($route.Count -eq 2 -and !(Test-PmxVmId $selector) -and $selector -cnotmatch '\A(?![0-9]+\z)[A-Za-z0-9][A-Za-z0-9._-]*\z') {
            Write-Host 'Use one VMID or unique VM name.' -ForegroundColor Red
            return
        }
        Invoke-PmxPoolChange -Topic $route.Topic -PoolId $poolId -Selector $selector -Options $options
        return
    }
    Show-PmxPoolInventory -View ($route.Topic.Split(' ')[-1]) -PoolId $poolId -Options $options
}
