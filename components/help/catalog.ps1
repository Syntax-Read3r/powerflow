# Domain: Help | File: catalog.ps1
# Purpose: Project owner metadata into passive action records on first use.
# Functions: New-PFHelpAction, Get-PFHelpBrowserRows, Get-PFHelpMatch
#            Get-PFHelpNavigation, Complete-PFHelpTopic, Set-PFHelpTasks, Get-PFHelpTasks
# Depends: registry.ps1 and loaded family catalogues

function New-PFHelpAction {
    param([string]$Name,[string]$Synopsis,[string]$Syntax,[string[]]$Aliases=@(),[string]$Note,
        [string[]]$Hints=@(),[string]$Example,[string]$Section,[string]$Platform='Both',[string]$Id,
        [string]$Group,[string]$GroupHint,[string]$Effect,[string]$Child)
    if (!$Id) { $Id=$Name }
    if (!$Syntax) { $Syntax=$Name }
    [pscustomobject]@{Id=$Id;Name=$Name;Synopsis=$Synopsis;Syntax=$Syntax;Aliases=$Aliases;Hints=$Hints
        Group=$Group;GroupHint=$GroupHint;Effect=$Effect;Child=$Child
        Section=$Section;Platform=$Platform;Note=$Note;Example=$Example;Search=(@($Name,$Syntax)+$Aliases+$Hints -join ' ')}
}

function Get-PFHelpBrowserRows {
    Update-PFTaskBindings
    if ($script:PFActionCache) { return $script:PFActionCache }
    $base=@(Get-PFCommandRegistry)
    $names=@($script:PFShortNames)
    $preferred=@{}
    $expanded=[Collections.Generic.List[object]]::new()
    if ($names.Count -and $names[0] -in $base.Name) {
        $prefix=$names[0]
        $root=New-PFHelpAction $prefix 'Manage PowerFlow and browse commands' -Section 'PowerFlow' -Aliases @($names | Select-Object -Skip 1)
        $root.Search=(@(foreach ($name in $names) { foreach ($form in Get-PFShortForms) { "$name $form" } }) -join ' ')
        $expanded.Add($root)
        foreach ($item in Get-PFPreferenceActions $prefix) {
            $item.Section='PowerFlow'
            foreach ($old in $item.Hints) { $preferred[$old]=$item.Name }
            if ($names.Count -eq 2) {
                $item.Aliases+=@(@($item.Name)+$item.Aliases | ForEach-Object { $_ -replace '^pfw ','powerflow ' })
            }
            $item.Search+=' '+($item.Aliases -join ' ')
            $expanded.Add($item)
        }
    }
    foreach ($entry in $base) {
        if ($entry.Name -in $names -or ($script:PFTaskBindings -and $script:PFTaskBindings[$entry.Name])) { continue }
        if ($entry.Name -eq 'yubi') {
            foreach ($item in Get-PFYubiCatalog) {
                $record=New-PFHelpAction $item.Name $item.Synopsis -Aliases @($item.Example) -Id $item.Id -Section $item.Section
                $record.Search+=" $($item.Search)"
                $expanded.Add($record)
            }
            continue
        }
        if ($preferred.ContainsKey($entry.Name)) {
            $owner=$expanded | Where-Object Name -eq $preferred[$entry.Name] | Select-Object -First 1
            $owner.Hints+=@($entry.Aliases)
            $owner.Search+=' '+($entry.Aliases -join ' ')
            continue
        }
        $row=New-PFHelpAction $entry.Name $entry.Synopsis -Aliases $entry.Aliases -Example $entry.Example -Section $entry.Section -Platform $entry.Platform
        if ($entry.Name -eq 'powerflow-uninstall') {
            $row.Child='system'
            $row.Effect='REMOVE'
            $row.Note='Review what will be removed before continuing.'
        }
        if ($entry.ManualHint) { $row.Note=$entry.ManualHint }
        if ($entry.Name -eq 'srv info') {
            $row.Name=$row.Syntax='srv <name> info'
            $row.Hints=@('srv info')
            $row.Example=''
        }
        if ($entry.Name -eq 'srv') { $row.Example='srv list' }
        if ($entry.Name -eq 'team-room') { $row.Example='team-room list' }
        $expanded.Add($row)
        if ($entry.Name -eq 'pmx') {
            # guest abbreviates the guest branch, never the dashboard.
            $row.Aliases=@()
            $expanded.Add((New-PFHelpAction 'pmx help' 'Read the full offline Proxmox reference' -Section $entry.Section))
            foreach ($pmx in Get-PmxCommandInventory) {
                $label="pmx $($pmx.Id)"
                if ($pmx.Id -eq 'dashboard') { $row.Synopsis=$pmx.Purpose; $row.Id='pmx:dashboard'; $row.Syntax=$pmx.Syntax; $row.Effect=$pmx.Effect; continue }
                if ($pmx.Id -in 'disk test','disk report','disk capacity-test') { $label=$label.Replace('disk ','disk <device|serial> ') }
                $alternate=@(foreach ($a in $pmx.Aliases) { "pmx $a" })
                $hints=@($pmx.Example)
                if ($pmx.Id -eq 'tree') { $hints+='pmx tree --cpu','pmx tree --memory','pmx tree --storage' }
                if (($pmx.Id -eq 'guest' -or $pmx.Id -like 'guest *') -and 'guest' -in $entry.Aliases) { $alternate+=$pmx.Id }
                $note=(@($pmx.Story)+@($pmx.Safety) -join ' ').Trim()
                $action=New-PFHelpAction $label $pmx.Purpose ($pmx.Syntax -join '  |  ') $alternate $note $hints ($pmx.Example -join '  |  ') $entry.Section -Id "pmx:$($pmx.Id)"
                $action.Syntax=$pmx.Syntax
                $action.Group=$pmx.Group
                $action.GroupHint=$pmx.GroupHint
                $action.Effect=$pmx.Effect
                $expanded.Add($action)
            }
        }
    }
    $owners=@{
        dkr='Get-PFContainerHelpActions';pman='Get-PFContainerHelpActions';srv='Get-PFServerHelpActions'
        nav='Get-PFNavHelpActions';github='Get-PFGitHubHelpActions';release='Get-PFReleaseHelpActions'
        'team-room'='Get-PFRoomHelpActions';storage='Get-PFStorageHelpActions';'pc-whoami'='Get-PFHealthHelpActions'
    }
    $byName=@{}
    foreach ($item in $expanded) { $byName[$item.Name]=$item }
    foreach ($entry in $base) {
        $provider=$owners[$entry.Name]
        if (!$provider -or !(Test-Path "Function:$provider")) { continue }
        foreach ($item in & $provider $entry.Name) {
            $item.Section=$entry.Section
            $existing=$byName[$item.Name]
            $byName[$item.Name]=$item
            if ($existing) { [void]$expanded.Remove($existing) }
            $expanded.Add($item)
        }
    }
    if ($script:PowerFlowOS -eq 'windows' -and (Test-Path Function:Get-PFBindingHelpActions)) {
        foreach ($item in Get-PFBindingHelpActions) { $expanded.Add($item) }
    }
    Set-PFHelpTasks $expanded
    if ($script:PFTaskBindings.Count) { Set-PFActionNames $expanded }
    $script:PFActionCache=$expanded.ToArray()
    return $script:PFActionCache
}

# Enrich existing records, never register group names as commands. Work only on
# the platform-filtered copy. The finder, manual and completion share this data.
function Set-PFHelpTasks {
    param($Rows)
    $byId=@{}
    foreach ($row in $Rows) { $byId[$row.Id]=$row }

    # Group by durable IDs where a task combines several different commands.
    $members=[ordered]@{
        logs='dkr logs','pman logs'
        stores='dkr stores','pman stores'
        setup='yubi.setup','release setup'
        ssh='yubi.ssh'
        reset='yubi.reset.--dry-run','yubi.reset'
        apps='storage apps','installed-apps'
        big='storage big','disk-big'
        vitals=@($byId.Keys -like 'pc-whoami*')
        branches='git-b','git-cm','git-bd','git-bd-force','git-c.sb'
        history='git-l','git-p'
        rollback='git-rb','git-rba'
        token='github token status','github token reset','gh-l-status','gh-l-reset'
        stale='github stale'
        roots='nav roots','nav roots add','nav roots rm','nav roots reset'
        anchors='nav anchors','nav --anchor','nav anchors rm'
        bookmarks='nav b','nav b .','nav list','nav cb','nav rb','nav db'
        listing='ls','la','ll'
        clipboard='copy-file','paste-file'
        move='mvf','mv-t','mv-c'
        environment='export','unset','source'
        jobs='jobs','fg','bg'
    }
    foreach ($key in $members.Keys) {
        foreach ($id in $members[$key]) { if ($byId[$id]) { $byId[$id].Child=$key } }
    }
    if ($byId.lesson -and $script:PF_Lessons) {
        foreach ($entry in $script:PF_Lessons.GetEnumerator()) {
            $row=$byId[$entry.Value.Brother]
            if (!$row) { continue }
            $row.Child=$entry.Value.Topic
            $row.Search+=" lesson $($entry.Key) lesson $($row.Name) $($row.Child)"
            $row.Note="Read without running examples with lesson $($entry.Key) or $($row.Name) --lesson."
        }
    }

    $forms=@{
        'yubi'='yubi help','yubi -h','yubi --help','yubi -help','yubi /?','yubi -?'
        'srv help'='srv -h','srv --help','srv /?'
        'storage help'='storage --help','storage -h'
        'team-room help'='team-room --help','team-room -h'
        'github help'='github --help','github -h'
        'nav anchors'='nav anchor'
        'nav --anchor'='nav -anchor','nav --start-repo'
        'nav b .'='nav b ./','nav b .\'
        'git-rl'='git-rl -h','git-rl --help','git-rl -help','git-rl --show-setup-prompt'
        'git-release'='git-release -h','git-release --help','git-release -help','git-release --show-setup-prompt'
    }
    foreach ($id in $forms.Keys) {
        if (!$byId[$id]) { continue }
        if ($id -in 'git-rl','git-release' -and $byId['release setup']) {
            # The compatibility help flags enter setup. Describing a push here
            # would conflate them with the bare legacy action.
            $byId['release setup'].Hints+=@($forms[$id])
            $byId['release setup'].Search+=' '+($forms[$id] -join ' ')
        }
        elseif ($id -in 'git-rl','git-release','yubi') { $byId[$id].Hints+=@($forms[$id]) }
        else { $byId[$id].Aliases+=@($forms[$id]) }
        $byId[$id].Search+=' '+($forms[$id] -join ' ')
    }
    $syntax=@{
        'nav --anchor'='nav --anchor <path> [names...]'
        'nav b'='nav b [name]'
        'pc-cap'='pc-cap [5-100]'
        'pc-whoami --ram'='pc-whoami --ram [level | program] [--min GiB]'
        'pc-whoami --crashes'='pc-whoami --crashes [--days N] [--export]'
        'pc-name'='pc-name [name] [--force]'
        'shutdown'='shutdown <duration>'
        'storage apps'='storage apps [band] [--measure]'
        'installed-apps'='installed-apps [-o | band] [--measure]'
        'storage big'='storage big [band] [--path <folder>]'
        'disk-big'='disk-big [band] [--path <folder>]'
        'git-rb'='git-rb <commitHash> [--force]'
        'git-c.sb'='git-c.sb [label] [suffixOrCommit]'
        'git-bd'='git-bd <branch>'
        'git-bd-force'='git-bd-force <branch>'
        'github'='github [count] [--oldest]'
        'ls'='ls [path] [flags]'
        'paste-file'='paste-file [destination]'
        'copy-file'='copy-file <path>'
        'mvf'='mvf [source ...] [destination]'
        'export'='export [NAME=value]'
        'unset'='unset <name>'
        'source'='source <path>'
        'fg'='fg [id]'
        'bg'='bg [id]'
        'lesson'='lesson [topic | command]'
        'linux-lessons'='linux-lessons [full | hint | off]'
        'open-nt'='open-nt [shell]'
        'open-t'='open-t <1-9>'
        'close-t'='close-t <1-9>'
        'send-keys'='send-keys <keys>'
        'open-wsl-simple'='open-wsl-simple [-ProfileName <name>]'
    }
    foreach ($id in $syntax.Keys) {
        if ($byId[$id]) { $byId[$id].Syntax=$syntax[$id]; $byId[$id].Search+=" $($syntax[$id])" }
    }
    $effects=@{
        READ='dkr inspect','pman inspect','dkr logs','pman logs','dkr stores','pman stores','srv list','yubi.list','yubi.status','pc-whoami','storage','storage report','storage apps','storage big','team-room list','team-room <name>','github token status','gh-l-status','nav roots','nav anchors','nav list','ls','la','ll','jobs','bg','history'
        PREVIEW='yubi.reset.--dry-run'
        SESSION='srv <name>','dkr shell','pman shell','export','unset','alias','unalias','source','fg','send-keys'
        CHANGE='dkr up','pman up','dkr start','pman start','dkr restart','pman restart','srv add','srv rename','yubi.pin','yubi.setup','yubi.ssh','pc-cap','pc-cap restore','pc-name','team-room start','shutdown cancel','nav roots add','nav --anchor','nav b .','nav cb','nav rb','linux-lessons'
        WRITE='release setup','paste-file','mvf','mv-t','rn','mkdir','touch'
        COPY='copy-file','copy-pwd','git-p'
        LOCAL='git-rb','git-cm','git-c.sb','git-b','git-l','git-stash','git-sh'
        REMOTE='srv info','github stale','github','github org','gh-l','gh-l-org','git-r'
        PUSH='git-rba','git-a','release','git-rl','git-release'
        STOP='shutdown','team-room stop','dkr stop','pman stop','dkr down','pman down','close-ct','close-t'
        REMOVE='srv rm','github token reset','gh-l-reset','git-bd','nav db','nav roots rm','nav roots reset','nav anchors rm'
        DESTRUCTIVE='yubi.reset','git-f','git-next','git-bd-force','del','rmdir'
    }
    foreach ($effect in $effects.Keys) {
        foreach ($id in $effects[$effect]) { if ($byId[$id]) { $byId[$id].Effect=$effect } }
    }
    $notes=@{
        'srv'='Enter connects, Ctrl+D forgets an entry, Ctrl+R renames it and Esc cancels.'
        'srv info'='An open port only shows reachability. SSH authentication is separate. Last seen can come from a port check. Only successful authentication reveals the endpoint.'
        'srv rm'='Forget the local entry. The remote machine is unchanged. -f skips confirmation.'
        'yubi'='Use yubi or yubikey. Start with yubi setup. Preview a reset with yubi reset --dry-run.'
        'yubi.setup'='Connect one key. Setup can install ykman and offer a first PIN. Use status to check before trying again.'
        'yubi.pin'='Changing a PIN requires the current PIN. Avoid guessing and check recovery options if blocked.'
        'yubi.ssh'='Have one FIDO key and compatible SSH tools ready. Follow the private PIN and touch prompts. A local check cannot verify server access.'
        'yubi.reset.--dry-run'='A preview cannot identify every affected account or verify recovery access.'
        'yubi.reset'='Permanent loss of FIDO credentials, including passkeys and hardware-backed SSH access. Verify another sign-in for every account first. Cancel before confirming if unsure. Check yubi status after an uncertain result.'
        'storage <volume>'='Use a volume and a relative folder, or one existing path. Next opens a child and Up returns to its parent. Partial totals exclude unreadable items, links and nested mounts.'
        'installed-apps'='Bare installed-apps opens the browser. Use -o for an overview.'
        'pc-whoami --ram'='Start with the map. Choose huge, large, medium, small or tiny. Use --min instead for a minimum in GiB. A program opens its processes. Stopping one or a group loses unsaved work.'
        'pc-whoami --crashes'='The default is seven days. --export writes evidence to pc-crash-report. Check it for private data before sharing.'
        'pc-whoami --storage'='Uses storage report. Missing counters are unknown.'
        'storage apps'='Adding options replaces the default -o. Use -o --measure to measure for the overview.'
        'github org'='Choose an organisation or supply its name. Clone-all asks before copying the displayed repositories.'
        'pc-cap'='Changing the CPU limit can require elevated access. Use pc-cap restore to recover the saved setting.'
        'pc-name'='Bare pc-name shows the current hostname. Check the new name before confirming. --force bypasses confirmation.'
        'shutdown'='Save your work first. Cancel a scheduled shutdown with shutdown cancel or s c.'
        'team-room start'='Arms an existing room for this boot. --all or -All also enables its scheduled connector.'
        'team-room stop'='Stops watchers and disarms the room. Only --all or -All also disables its scheduled connector.'
        'git-s'='Inspect the working tree before staging changes.'
        'git-b'='Review the selected branch before switching or deleting. Remote deletion has its own confirmation.'
        'git-bd-force'='Can discard unmerged work without a second prompt. Check the branch and try git-bd first.'
        'git-l'='Selection copies the hash. Choose details, a new branch, cherry-pick or Done. Cherry-pick changes the current branch.'
        'git-p'='Copies the selected hash to the clipboard without checking out or cherry-picking.'
        'git-rb'='Review the selected commit and branch. Replacing a rollback branch can lose work. The --force flag skips confirmations.'
        'git-rba'='Requires a rollback- branch with an alphanumeric suffix. Adds, commits and pushes changes or pushes existing commits. A failed push leaves local work.'
        'git-f'='Review the destructive preview. --include-ignored and --include-lockfiles expand what can be removed.'
        'git-next'='Deletes .next and reinstalls dependencies with npm ci. Check the project and lockfile first.'
        'github'='Selection copies the URL. Choose open, clone or copy. Permanent deletion requires three confirmations. Keep tokens out of history.'
        'github token reset'='Removes the saved credential only. GITHUB_TOKEN remains in the environment.'
        'gh-l-reset'='Removes the saved credential only. GITHUB_TOKEN remains in the environment.'
        'github stale'='Use a positive age such as 30d, 3m or 1y. Oldest pushes come first, unknown dates last. --count applies after filtering. Unavailable Pages data is inconclusive.'
        'release setup'='Offers to write the guide or copy a setup prompt. git-rl -h and git-release -h also open setup. For instructions use release help.'
        'gh-l'='Selecting a repository copies its URL. Check the target before cloning or deleting.'
        'release'='Updates files, commits and pushes a tag. Check the pipeline separately for publication.'
        'nav roots reset'='Replaces saved search locations with defaults. Files stay in place.'
        'nav --anchor'='The folder name becomes a shortcut. Add extra names if needed. Use nav -name to start there.'
        'nav db'='Removes a saved bookmark. Files stay in place.'
        'nav b'='Jump to a saved location. Use nav b . to save the current folder.'
        '..'='Use .. for one level, ... for two, .... for three and ..... for four.'
        'mvf'='No paths shows the held item. One path holds a cut for mv-t. Two or more move immediately. Check the destination before replacing files.'
        'mv-t'='Check the held source after a conflict or failure. Use mv-c to cancel the cut.'
        'paste-file'='Check the destination before replacing a file. The source stays in place.'
        'del'='Check the path before recursive deletion. -f can suppress prompts.'
        'export'='Without arguments this prints the environment, which can contain secrets.'
        'source'='Only load trusted files. Scripts can execute code and change your session.'
        'fg'='Waits for completion, returns job output and removes the finished job. Defaults to the latest running job.'
        'bg'='Reports the selected job state. It does not start or resume a job.'
        'history'='Review expanded commands before running them. Shell history can contain secrets.'
        'close-ct'='Exits the current shell and may end a remote session. Save work first.'
        'close-t'='Closes an existing tab or window. Save work there first.'
        'send-keys'='Check which terminal has focus. Never send a secret this way.'
        'open-wsl-simple'='Choose an installed Windows Terminal profile. This does not install a distribution.'
    }
    foreach ($id in $notes.Keys) { if ($byId[$id]) { $byId[$id].Note=$notes[$id] } }
    foreach ($short in 'll','la') {
        if ($byId[$short]) {
            $byId[$short].Syntax=$short+' '+$byId[$short].Note
            $byId[$short].Note=''
        }
    }
    if ($byId['release setup']) { $byId['release setup'].Synopsis='Prepare the project setup guide' }
    if ($byId['git-bd-force']) { $byId['git-bd-force'].Synopsis='Force-delete a local branch even if unmerged' }
    if ($byId['pc-name']) { $byId['pc-name'].Synopsis='Rename this machine' }
    if ($byId['defaultmode']) { $byId['defaultmode'].Note+=' Without a mask this reads the setting. Supplying a mask changes it. Windows inherits permissions through ACLs.' }
    if ($byId['listfiles']) { $byId['listfiles'].Note+=' Normal execution uses PowerFlow ls.' }
    if ($byId['next-t']) { $byId['next-t'].Synopsis='Switch to the next tab or tmux window' }
    if ($byId['open-t']) { $byId['open-t'].Synopsis='Switch to an existing tab or tmux window' }
    if ($byId['git-rl']) {
        foreach ($id in 'git-rl','git-release') {
            if ($byId[$id]) { $byId[$id].Note="Use release help to read instructions. $id -h opens setup." }
        }
    }
}

# Only materialise pages that have a visible action in this profile.
function Get-PFHelpTasks {
    param($Group)
    $key=$Group.Key
    $direct=@(foreach ($row in $Group.Rows) { if (!$row.Child) { $row } })
    if ($direct.Count) {
        [pscustomobject]@{Key='';Direct=$true;Rows=$direct;Heading='Commands'}
    }
    $titles=switch ($key) {
        dkr { [ordered]@{logs='Read or follow Docker logs';stores='Compare Docker contexts'} }
        pman { [ordered]@{logs='Read or follow Podman logs';stores='Compare Podman stores'} }
        yubi { [ordered]@{setup='Set up a key and check its PIN';ssh='Create or test an SSH key';reset='Preview or erase FIDO credentials'} }
        storage { [ordered]@{apps='Compare installed applications';big='Find large files and folders'} }
        health { @{vitals='Inspect this machine'} }
        git { [ordered]@{branches='Switch, create or delete branches';history='Inspect commits and copy hashes';rollback='Recover work on a separate branch'} }
        github { [ordered]@{token='Check or remove saved credentials';stale='Review repositories by last push'} }
        release { @{setup='Set up version control for releases'} }
        nav { [ordered]@{roots='Choose where to search';anchors='Name a starting folder';bookmarks='Save and revisit folders'} }
        'file-ops' { [ordered]@{listing='List files and inspect directories';clipboard='Copy and paste a file';move='Move immediately or cut and paste'} }
        lesson {
            $filters=[ordered]@{}
            if (Test-Path Function:Get-LessonTopics) {
                foreach ($name in Get-LessonTopics) { $filters[$name]="Read the $name lessons" }
            }
            $filters
        }
        shell { [ordered]@{environment='Set variables and load files';jobs='Inspect jobs and receive output'} }
    }
    if (!$titles) { return }
    foreach ($task in $titles.Keys) {
        $items=@(foreach ($row in $Group.Rows) { if ($row.Child -eq $task) { $row } })
        if (!$items.Count) { continue }
        [pscustomobject]@{Key=$task;Direct=$false;Rows=$items;Title=$titles[$task]}
    }
}

# Build literal labels from active bindings. Example text stays searchable in the finder,
# but is never a completion source. Registration invalidates this alongside the rows.
function Get-PFHelpNavigation {
    param([switch]$Scoped)
    Update-PFTaskBindings
    if ($script:PFHelpNavigation -and ($Scoped -or $script:PFHelpNavigation.Parents)) {
        return $script:PFHelpNavigation
    }
    $rows=@(Get-PFHelpBrowserRows)
    if (!$script:PFHelpNavigation) {
        $topics=@{}
        if ('pmx:dashboard' -in $rows.Id -and (Test-Path Function:Get-PmxHelpTopics)) {
            $topics.pmx=@(Get-PmxHelpTopics $rows)
        }
        if ($script:PFShortNames.Count -and (Test-Path Function:Get-PFPreferenceTopics)) {
            $preferences=@(Get-PFPreferenceTopics $rows)
            foreach ($root in $script:PFShortNames) { $topics[$root]=$preferences }
        }
        $labels=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        [void]$labels.Add('--all')
        foreach ($entry in Get-PFCommandRegistry) {
            foreach ($name in @($entry.Name)+$entry.Aliases) {
                if ($name -and $name -notmatch '[<>\[\]\p{C}]|^=') { [void]$labels.Add($name) }
            }
        }
        foreach ($item in $rows) {
            $shipped=@($item.Hints | Where-Object { $_ -match '^(pfw|powerflow) ' })
            foreach ($name in @($item.Name)+$item.Aliases+$shipped) {
                if ($name -and $name -notmatch '[<>\[\]\p{C}]|^=') { [void]$labels.Add($name) }
            }
        }
        $script:PFHelpNavigation=@{Topics=$topics;Labels=@($labels | Sort-Object);Modules=@{};Aliases=@{yubikey='yubi';z='nav';l='lesson'}}
    }
    # PMX and preferences have their own grouped inventories. Their scoped
    # lookups need no index of the remaining command families.
    if (!$Scoped) {
        $nav=$script:PFHelpNavigation
        $parents=@(Get-PFHelpIndex $rows)
        foreach ($group in $parents) {
            if ($group.Key -in $script:PFShortNames -or $group.Key -in 'pmx','more') { continue }
            $nav.Topics[$group.Key]=@(Get-PFHelpTasks $group)
            $nav.Modules[$group.Key]=$group
        }
        $extra=@(if ($nav.Modules.lesson -and $script:PF_Lessons) {
            foreach ($entry in $script:PF_Lessons.GetEnumerator()) {
                "lesson $($entry.Key)"
                "lesson $($entry.Value.Brother)"
            }
        })
        $aliases=@{tab='tabs';file='file-ops';f='file-ops';pc='health';room='team-room';pgit='git';term='terminal'}
        foreach ($alias in $aliases.Keys) {
            if ($nav.Modules[$aliases[$alias]]) {
                $nav.Aliases[$alias]=$aliases[$alias]
                $extra+=$alias
            }
        }
        $nav.Labels=@($nav.Labels+$parents.Key+$extra | Sort-Object -Unique)
        $nav.Parents=$parents
    }
    $script:PFHelpNavigation
}

function Complete-PFHelpTopic {
    param([string]$Before,[string]$Word,[switch]$Execution)
    $quote=if ($Word -match '^[''"]') { $Word[0] }
    $prefix=$Word.Trim("`"'")
    $prior=$Before.Trim("`"' ") -replace '\s+',' '
    $scope=("$prior $prefix").TrimStart() -replace '\s+',' '
    $parent,$tail=$scope -split ' ',2
    $nav=Get-PFHelpNavigation -Scoped:($null -ne $tail -and ($parent -eq 'pmx' -or $parent -in $script:PFShortNames))
    $parentTopics=$nav.Topics[$parent]
    if ($null -ne $tail -and ($parent -in 'tab','tabs','file','f','here','pc','terminal','term','shell','room','pgit','nav','git' -or
        ($parent -in $script:PFShortNames -and $tail -like 'git *'))) {
        $base=$scope.Substring(0,$scope.LastIndexOf(' ')+1)
        $probe=$base -replace '^tabs ','tab '
        if ($script:PFShortNames.Count -and $parent -in $script:PFShortNames) {
            $probe=$probe -replace '^\S+ ',($script:PFShortNames[0]+' ')
        }
        $options=@(foreach ($row in Get-PFHelpBrowserRows) {
            $terms=@($row.Name)+$row.Aliases
            if (!$Execution -or $row.Id -notlike 'native-git:*') { $terms+=$row.Hints }
            foreach ($term in $terms) {
                if (!$term -or !$term.StartsWith($probe,[StringComparison]::OrdinalIgnoreCase)) { continue }
                $next=$term.Substring($probe.Length).Split(' ')[0]
                if ($next -match '^[a-z][a-z0-9-]*$') { $next }
            }
        })
        if (!$Execution -and $base -eq "$parent ") {
            $options+=@($parentTopics | Where-Object { !$_.Direct } | ForEach-Object Key)
        }
        if ($options.Count) {
            foreach ($item in $options | Sort-Object -Unique) {
                if (("$base$item").StartsWith($scope,[StringComparison]::OrdinalIgnoreCase)) {
                    if ($quote) { "$quote$base$item$quote" } else { $item }
                }
            }
            return
        }
        if ($Execution) { return }
    }
    $canonical=$null
    if ($null -ne $tail -and $parent -in $nav.Labels) {
        $canonical=$nav.Aliases[$parent]
        if ($canonical -and $nav.Topics[$canonical]) {
            $scope=$canonical+' '+$tail
            if ($prior) { $prior=$prior -replace '^\S+',$canonical }
            $parent=$canonical
            $parentTopics=$nav.Topics[$parent]
        }
    }
    # After a child offer literal details only. A valid match such as --check
    # also prevents the shell falling back to local path completion.
    $choices=$nav.Labels
    if ($parentTopics -and $null -ne $tail -and !$tail.Contains(' ')) {
        $choices=@(foreach ($page in $parentTopics) {
            if (!$page.Direct) { "$parent $($page.Key)" }
        })
        foreach ($label in $nav.Labels) {
            if (!$label.StartsWith("$parent ",[StringComparison]::OrdinalIgnoreCase)) { continue }
            $words=$label.Split(' ')
            if ($label -in $choices) { continue }
            if ($words.Count -eq 2 -or ($parent -in $script:PFShortNames -and $words[1] -in 'path','font')) {
                $choices+=$label
            }
        }
    }

    foreach ($label in $choices) {
        if ($null -eq $tail -and $label.Contains(' ')) { continue }
        if (!$label.StartsWith($scope,[StringComparison]::OrdinalIgnoreCase)) { continue }
        $rest=if ($prior) { $label.Substring($prior.Length+1) } else { $label }
        if ($parent -in $script:PFShortNames -and $prior -match ' startup$' -and $rest.Contains(' ')) { continue }
        if ($canonical -and !$prior) { $rest=$rest -replace '^\S+',($prefix -split ' ')[0] }
        if ($quote) { "$quote$rest$quote" } else { $rest }
    }
}

function Get-PFHelpMatch {
    param([string]$Topic,$Rows)
    if ($Topic -match '^pmx console (.+)$' -and $Matches[1] -cne '--check' -and $Matches[1] -notin '<name>','<vmid>') { return }
    # Parse only the literal tree flags. Avoid treating the sample strings as a grammar.
    if ($Topic -match '^pmx (?:tree |-)') {
        $parts=$Topic.Split(' ')
        $selector=$parts[1]
        if ($selector -ceq '-s' -and $parts.Length -eq 2) { $Topic='pmx storage' }
        else {
            if ($selector -ne 'tree' -and $selector -cnotmatch '^-(?:t[smc]*|c)$') { return }
            $tail=@($parts | Select-Object -Skip 2)
            if ($selector -ne 'tree') {
                if ($tail -ccontains '-t') { return }
                if ($selector -ceq '-c') { $tail=@('-c')+$tail }
                elseif ($selector.Length -gt 2) { $tail=@('-'+$selector.Substring(2))+$tail }
            }
            if (!(Test-Path Function:ConvertFrom-PmxPoolOptions)) { return }
            $route=Get-PmxPoolCatalog | Where-Object Topic -eq tree
            if (!(ConvertFrom-PmxPoolOptions $route $tail).Success) { return }
            $Topic='pmx tree'
        }
    }
    foreach ($item in $Rows) { if ([string]::Equals($item.Name,$Topic,[StringComparison]::OrdinalIgnoreCase)) { return $item } }
    foreach ($item in $Rows) {
        if ($Topic -in $item.Aliases -or $Topic -in $item.Syntax -or
            ($item.Id -notlike 'pmx:*' -and $Topic -in $item.Hints)) { return $item }
    }
}
function Get-PFHelpIndex {
    # Keys select help groups. They are not installed commands.
    param($Rows)
    $prefix=$script:PFShortNames | Select-Object -First 1
    $groups=@(
        ,@('PowerFlow',"$prefix",'Updates, settings and recovery',"$prefix new",'PowerFlow|CONFIGURATION')
        ,@('Servers & containers','pmx','Proxmox hosts, VMs and pools','pmx tree','PROXMOX')
        ,@('Servers & containers','srv','Saved SSH connections','srv list','SSH SERVERS')
        ,@('Servers & containers','yubi','YubiKey setup and SSH keys','yubi status','YubiKey')
        ,@('Servers & containers','dkr','Docker containers','dkr inspect demo','^dkr')
        ,@('Servers & containers','pman','Podman containers','pman stores','^pman')
        ,@('Files & system','nav','Navigation and bookmarks','nav roots','NAVIGATION')
        ,@('Files & system','file-ops','List, copy and move files','ls --tree','FILE OPERATIONS')
        ,@('Files & system','storage','Disk usage and large files','storage report','DISK RECLAIM')
        ,@('Files & system','health','Machine health and power','pc-whoami --ram','MACHINE HEALTH')
        ,@('Development','git','Branches, commits and rollback','git-s','GIT WORKFLOW')
        ,@('Development','github','Repositories and access','github stale','GITHUB BROWSER')
        ,@('Development','release','Project releases','release help','RELEASE WORKFLOWS')
        ,@('Development','team-room','Agent rooms and watchers','team-room list','^team-room')
        ,@('Shell & learning','lesson','Linux command lessons','lesson chmod','LEARN LINUX')
        ,@('Shell & learning','shell','Variables, jobs and history','jobs','BASH BUILTINS')
        ,@('Shell & learning','tabs','Terminal tabs and windows','next-t','TERMINAL TABS')
        ,@('Shell & learning','terminal','Settings and advanced key sending','send-keys','TERMINAL$')
        ,@('Shell & learning','wsl','Linux on Windows','open-ubuntu','WSL')
    )
    $remaining=[Collections.Generic.List[object]]::new()
    $remaining.AddRange([object[]]$Rows)
    foreach ($group in $groups) {
        $key=$group[1]
        if (!$key) { continue }
        $members=@(foreach ($row in $remaining) {
            if ($row.Id -like 'team-room*') { if ($key -eq 'team-room') { $row }; continue }
            if ($row.Id -in 'shutdown','shutdown cancel') { if ($key -eq 'health') { $row }; continue }
            if ($row.Id -in 'which','pwd','grep','less') { if ($key -eq 'shell') { $row }; continue }
            if ($row.Name -like 'team-room*' -and $key -ne 'team-room') { continue }
            if ($row.Section -match $group[4] -or ($group[4].StartsWith('^') -and $row.Name -match $group[4])) { $row }
        })
        if (!$members.Count) { continue }
        foreach ($member in $members) { [void]$remaining.Remove($member) }
        $example=switch ($key) {
            health { if (Test-PFTaskName pc) { 'pc status' } else { $group[3] } }
            git { if (Test-PFTaskName pgit) { 'pgit status' } elseif ($prefix) { "$prefix git status" } else { 'git-s' } }
            'team-room' { if (Test-PFTaskName room) { 'room list' } else { $group[3] } }
            tabs { if (Test-PFTaskName tab) { 'tab new' } else { $group[3] } }
            terminal { if (Test-PFTaskName terminal) { 'terminal help' } elseif (Test-PFTaskName term) { 'term help' } else { 'pwsh-h send-keys' } }
            wsl { if (Test-PFTaskName wslo) { 'wslo' } else { $group[3] } }
            default { $group[3] }
        }
        [pscustomobject]@{Category=$group[0];Key=$key;Title=$group[2];Example=$example;Rows=$members}
    }
    if ($remaining.Count) { [pscustomobject]@{Category='Other';Key='more';Title='Other commands';Example='pwsh-h';Rows=$remaining.ToArray()} }
}
