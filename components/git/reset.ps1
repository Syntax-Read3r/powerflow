# ==============================================================================
# PowerFlow — Git Reset and Clean
# ==============================================================================
# Domain   : Git
# File     : components/git/reset.ps1
# Purpose  : Review and confirm bounded repository or Next.js cleanup
# Functions: git-f, git-next
# Depends  : none
# ==============================================================================

function Invoke-PFCleanupGit {
    $lines=@(& git --literal-pathspecs -c core.quotePath=false @args 2>$null)
    if ($LASTEXITCODE -ne 0) { throw "Git $($args[0]) failed. Check repository state before retrying." }
    $lines
}

function Get-PFCleanupPlan {
    param([switch]$IncludeIgnored,[switch]$IncludeLocks)
    $ErrorActionPreference='Stop'
    $root=Invoke-PFCleanupGit rev-parse --show-toplevel
    if (!$root -or [IO.Path]::GetFullPath($root) -cne $PWD.Path -or $env:GIT_DIR -or $env:GIT_WORK_TREE -or $env:GIT_INDEX_FILE) {
        throw 'Run this command at the worktree root with standard Git paths.'
    }
    $head=Invoke-PFCleanupGit rev-parse --verify HEAD
    $branch=Invoke-PFCleanupGit rev-parse --abbrev-ref HEAD
    $index=@(Invoke-PFCleanupGit ls-files --stage)
    if ($index -match '^160000 |^\d+ [0-9a-f]+ [123]\t') { throw 'Review submodules or unresolved merges manually.' }
    $tracked=@(Invoke-PFCleanupGit diff --no-ext-diff --no-renames --name-only HEAD --)
    $tracked+=@(Invoke-PFCleanupGit diff --no-ext-diff --cached --no-renames --name-only HEAD --)
    $untracked=@(Invoke-PFCleanupGit ls-files --others --exclude-standard)
    $ignored=@(Invoke-PFCleanupGit ls-files --others --ignored --exclude-standard)
    $files=[Collections.Generic.List[object]]::new()
    foreach ($kind in 'tracked','untracked','ignored') {
        if ($kind -eq 'ignored' -and !$IncludeIgnored) { continue }
        $paths=switch ($kind) { 'tracked' { $tracked } 'untracked' { $untracked } 'ignored' { $ignored } }
        foreach ($name in @($paths | Sort-Object -Unique -CaseSensitive)) {
            if (!$IncludeLocks -and $name -match '(^|/)(package-lock\.json|npm-shrinkwrap\.json|yarn\.lock|pnpm-lock\.yaml|[^/]+\.lock|bun\.lockb)$') { continue }
            if ($name -match '^["/]|/$|(^|/)(\.git|\.\.)(/|$)|[\p{C}]' -or
                ($kind -eq 'tracked' -and ($untracked -ccontains $name -or $ignored -ccontains $name))) {
                throw 'A path is ambiguous, nested or obstructed. Review git status first.'
            }
            $path=Join-Path $PWD.Path $name
            for ($p=$path;$p -cne $PWD.Path;$p=Split-Path $p -Parent) {
                if (!$p) { throw 'Path outside worktree.' }
                if (!(Test-Path -LiteralPath $p)) { continue }
                $item=Get-Item -LiteralPath $p -Force
                if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
                    ($item.PSIsContainer -and ($path -ceq $p -or (Test-Path -LiteralPath (Join-Path $p '.git'))))) {
                    throw 'Review links and nested repositories manually.'
                }
            }
            $hash=if (Test-Path -LiteralPath $path) { (Get-FileHash -LiteralPath $path).Hash }
            $files.Add([ordered]@{Action=$kind;Name=$name;Hash=$hash})
        }
    }
    [ordered]@{Root=$root;Branch=$branch;Head=$head;Index=$index;Files=$files.ToArray();Remotes=@(Invoke-PFCleanupGit remote)}
}

function Confirm-PFCleanup {
    param([string]$Action)
    if ([Console]::IsInputRedirected -or ![Environment]::UserInteractive) { return $false }
    return (Read-Host "Type '$Action' to confirm, or press Enter to cancel") -ceq $Action
}

function git-f {
    $ErrorActionPreference='Stop'
    if (@($args | Where-Object { $_ -notin '--include-ignored','--include-lockfiles' }).Count) {
        Write-Host 'Usage: git-f [--include-ignored] [--include-lockfiles]' -ForegroundColor Yellow
        return
    }
    $options=@{IncludeIgnored=($args -contains '--include-ignored');IncludeLocks=($args -contains '--include-lockfiles')}
    try {
        $plan=Get-PFCleanupPlan @options
        Write-Host "Legacy Git cleanup · $($plan.Root) · $($plan.Branch) · $($plan.Head)" -ForegroundColor Yellow
        foreach ($file in $plan.Files) {
            $verb=if ($file.Action -eq 'tracked') { 'Discard tracked changes' } else { "Delete $($file.Action) file" }
            Write-Host "  $verb  $($file.Name)"
        }
        if (!$options.IncludeIgnored) { Write-Host '  Keep ignored files.' }
        if (!$options.IncludeLocks) { Write-Host '  Keep lockfiles.' }
        if ($plan.Remotes.Count) { Write-Host "  Fetch and prune remote references for $($plan.Remotes -join ', ')" }
        if (!$plan.Files.Count -and !$plan.Remotes.Count) { Write-Host 'Nothing selected for cleanup.'; return }
        foreach ($choice in @(
            $(if ($options.IncludeIgnored) { 'delete ignored files' })
            $(if ($options.IncludeLocks) { 'include lockfiles' })
            'apply listed Git cleanup'
        )) {
            if (!(Confirm-PFCleanup $choice)) { Write-Host '↩ Cancelled. No changes.'; return }
        }
        if (($plan|ConvertTo-Json -Compress -Depth 6) -cne ((Get-PFCleanupPlan @options)|ConvertTo-Json -Compress -Depth 6)) {
            throw 'Worktree changed after preview. Review again.'
        }
        foreach ($file in $plan.Files) {
            $name=$file.Name
            if ($file.Action -eq 'tracked') {
                Invoke-PFCleanupGit restore --source=HEAD --staged --worktree -- $name
                if (Invoke-PFCleanupGit status --porcelain -- $name) { throw "Review the remaining changes to $name." }
            } else {
                $path=Join-Path $PWD.Path $name
                if ((Get-FileHash -LiteralPath $path).Hash -cne $file.Hash) { throw "Changed file preserved: $name" }
                Remove-Item -LiteralPath $path -Force -ErrorAction Stop
                if (Test-Path -LiteralPath $path) { throw "Could not remove $name." }
            }
        }
        if ($plan.Remotes.Count) { Invoke-PFCleanupGit fetch --all --prune }
        Write-Host '✅ Listed Git cleanup completed.' -ForegroundColor Green
    } catch { Write-Host "Cleanup stopped. $($_.Exception.Message) Check git status for completed steps." -ForegroundColor Red }
}

function Get-PFNextCleanupPlan {
    $files=@('package.json','package-lock.json')
    $state=[ordered]@{Root=$PWD.Path}
    $root=Get-Item -LiteralPath $PWD.Path -Force
    for ($folder=$root; $folder; $folder=$folder.Parent) {
        if ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Choose a project outside linked folders.' }
    }
    foreach ($name in $files + @('.next','node_modules')) {
        $path=Join-Path $PWD.Path $name
        if (!(Test-Path -LiteralPath $path) -and $name -notin $files) { $state[$name]=$null; continue }
        $item=Get-Item -LiteralPath $path -Force -ErrorAction Stop
        if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or ($item.PSIsContainer -eq ($name -in $files))) {
            throw "Unexpected file type or link: $name"
        }
        if ($item.PSIsContainer) {
            # Snapshot the entire removal scope. Never descend through a link.
            $tree=[Collections.Generic.List[string]]::new()
            $pending=[Collections.Generic.Stack[IO.DirectoryInfo]]::new()
            $pending.Push($item)
            while ($pending.Count) {
                foreach ($entry in $pending.Pop().EnumerateFileSystemInfos()) {
                    if ($entry.Name -eq '.git') { throw "Nested repository in $name. Move it to safety first." }
                    if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) {
                        if ($entry -is [IO.DirectoryInfo]) { throw "Linked directory in $name. Review it first." }
                    } elseif ($entry -is [IO.DirectoryInfo]) { $pending.Push($entry) }
                    $tree.Add("$($entry.FullName)|$($entry.Attributes)|$($entry.LastWriteTimeUtc.Ticks)|$($entry.Length)")
                }
            }
            $tree.Sort([StringComparer]::Ordinal)
            $state[$name]=@($item.LastWriteTimeUtc.Ticks,$tree.ToArray())
        } else { $state[$name]=(Get-FileHash -LiteralPath $path -ErrorAction Stop).Hash }
    }
    $state
}

function git-next {
    $ErrorActionPreference='Stop'
    if ($args.Count) { Write-Host 'Usage: git-next' -ForegroundColor Yellow; return }
    try {
        $plan=Get-PFNextCleanupPlan
        $null=Get-Command npm -ErrorAction Stop
        Write-Host "Legacy Next.js cleanup · $PWD" -ForegroundColor Yellow
        Write-Host 'Remove .next and reinstall node_modules with npm ci. Keep package-lock.json. Package scripts may run.'
        if (!(Confirm-PFCleanup 'reinstall dependencies')) { Write-Host '↩ Cancelled. No changes.'; return }
        if (($plan|ConvertTo-Json -Depth 5) -cne ((Get-PFNextCleanupPlan)|ConvertTo-Json -Depth 5)) { throw 'Project changed. Review again.' }
        if ($null -ne $plan['.next']) {
            Remove-Item -LiteralPath '.next' -Recurse -Force -ErrorAction Stop
            if (Test-Path -LiteralPath '.next') { throw 'Build cache was not removed.' }
        }
        npm ci
        if ($LASTEXITCODE -ne 0) { throw "npm ci failed (exit $LASTEXITCODE). Dependencies may be missing." }
        if ((Get-FileHash -LiteralPath 'package-lock.json').Hash -cne $plan['package-lock.json']) { throw 'Lockfile changed. Review the diff.' }
        Write-Host '✅ Dependencies reinstalled. Lockfile unchanged.' -ForegroundColor Green
    } catch { Write-Host "Cleanup stopped. $($_.Exception.Message)" -ForegroundColor Red }
}

Register-PFCommand -Name 'git-f' -Section '🎯 ENHANCED GIT WORKFLOW' -Synopsis 'Legacy DESTRUCTIVE cleanup with preview. Keep ignored files and lockfiles by default.' -Example 'git-f [--include-ignored] [--include-lockfiles]'
Register-PFCommand -Name 'git-next' -Section '🎯 ENHANCED GIT WORKFLOW' -Synopsis 'Legacy DESTRUCTIVE cleanup of .next and npm ci reinstall. Keep package-lock.json.'
