# ==============================================================================
# PowerFlow — Git Commit Workflow
# ==============================================================================
# Domain   : Git
# File     : components/git/commit.ps1
# Purpose  : Interactive add→commit→push workflow with fzf interface
# Functions: git-a
# Depends  : components/git/remote.ps1
# ==============================================================================

function Invoke-PFGitPush {
    param([string[]]$Arguments=@())
    # Capture this attempt once. A diagnostic retry could publish without consent.
    $output = @(git push @Arguments 2>&1)
    $code = $LASTEXITCODE
    foreach ($line in $output) { Write-Host "$line" }
    return [pscustomobject]@{ Success=($code -eq 0); Message=($output -join "`n") }
}

function Invoke-PFGitCommit {
    param([string[]]$Status,[string[]]$Commits,[string]$Branch,[switch]$HasRemote,[switch]$Rollback)
    # Format commits with numbering (latest first)
    $commitLines = @()
    if ($commits) {
        $commitArray = @($commits)
        for ($i = 0; $i -lt $commitArray.Count; $i++) {
            $commitLines += "   $($i + 1). $($commitArray[$i])"
        }
    } else {
        $commitLines += "   (No previous commits)"
    }

    # Enhanced file status formatting
    $fileLines = @()
    $status | ForEach-Object {
        $statusCode = $_.Substring(0, 2)
        $fileName = $_.Substring(3)

        switch ($statusCode.Trim()) {
            "M"  { $fileLines += "   📝 $fileName (modified)" }
            "A"  { $fileLines += "   ➕ $fileName (added)" }
            "D"  { $fileLines += "   🗑 $fileName (deleted)" }
            "R"  { $fileLines += "   🔄 $fileName (renamed)" }
            "C"  { $fileLines += "   📋 $fileName (copied)" }
            "??" { $fileLines += "   ❓ $fileName (untracked)" }
            default { $fileLines += "   📄 $fileName ($statusCode)" }
        }
    }

    $workflowHeader = "🚀 Git Add → Commit → Push Workflow"

    # Minimalistic formatted display for fzf
    $formLines = @('', $(if ($Rollback) { "🔄 Rollback Branch: $branch" } else { "🌿 Branch: $branch" }))

    if (!$Rollback) { $formLines += $(if ($HasRemote) { "📡 Remote: origin" } else { "📁 Status: Local-only (no remote)" }) }

    $formLines += @(
        "",
        "📋 Files to be committed:"
    ) + $fileLines + @(
        "",
        "📚 Recent commit history:"
    ) + $commitLines + @(
        "",
        "💬 Type your commit message above and press Enter"
    )

    # Launch fzf with --print-query to get typed input, not selected line
    $fzfOutput = $formLines | fzf `
        --ansi `
        --reverse `
        --border=rounded `
        --height=80% `
        --prompt="📝 Commit Message: " `
        --header="$workflowHeader" `
        --header-first `
        --color="header:bold:blue,prompt:bold:green,border:cyan,spinner:yellow" `
        --margin=1 `
        --padding=1 `
        --print-query `
        --expect=enter
    # fzf: 0 selected, 1 nothing matched, 130 Escape. Captured on the next line because
    # anything else that runs replaces it.
    $fzfExit = $LASTEXITCODE

    if ($fzfExit -notin 0,1) {
        Write-Host '↩ Commit message cancelled or picker failed' -ForegroundColor DarkGray
        return $false
    }

    # Extract the commit message from fzf output
    $userMessage = ""
    if ($fzfOutput) {
        $lines = @($fzfOutput)
        if ($lines.Count -gt 0) {
            $userMessage = $lines[0].Trim()
        }
    }

    # Validate user message
    if ([string]::IsNullOrWhiteSpace($userMessage) -or $userMessage.Length -lt 3) {
        Write-Host "↩ Commit message too short or cancelled" -ForegroundColor DarkGray
        return $false
    }

    $commitMessage = if ($Rollback) { $userMessage } else { "commit - $userMessage" }

    # Execute the workflow with progress indicators
    Write-Host "📂 Adding all changes..." -ForegroundColor Yellow
    # The picker supplies a message only. Never interpret rendered status as paths.
    git --literal-pathspecs add '--' . | Out-Host
    if ($LASTEXITCODE -ne 0) {
        Write-Host "❌ git add failed" -ForegroundColor Red
        return $false
    }
    Write-Host "✅ Files staged successfully" -ForegroundColor Green

    Write-Host "💾 Committing changes..." -ForegroundColor Yellow
    Write-Host "📝 Full commit message: $commitMessage" -ForegroundColor DarkGray
    git commit -m $commitMessage | Out-Host
    if ($LASTEXITCODE -ne 0) {
        Write-Host "❌ git commit failed" -ForegroundColor Red
        return $false
    }
    Write-Host "✅ Commit created successfully" -ForegroundColor Green
    return $true
}

function git-a {

    # Check if we're in a git repository
    if (-not (git rev-parse --git-dir 2>$null)) {
        Write-Host "❌ Not in a Git repository" -ForegroundColor Red
        Write-Host "📁 Current directory: $(Get-Location)" -ForegroundColor Cyan

        # Offer to initialize git repository
        $initChoice = Read-Host "Would you like to initialize a Git repository here? (y/N)"
        if ($initChoice -eq 'y') {
            Write-Host "🚀 Initializing Git repository..." -ForegroundColor Yellow
            git init
            if ($LASTEXITCODE -eq 0) {
                Write-Host "✅ Git repository initialized successfully" -ForegroundColor Green
                # Continue with the workflow
            } else {
                Write-Host "❌ Failed to initialize Git repository" -ForegroundColor Red
                return
            }
        } else {
            return
        }
    }

    # Check for changes
    $status = git status --short
    if ($LASTEXITCODE -ne 0) { Write-Host '❌ git status failed' -ForegroundColor Red; return }
    if (-not $status) {
        Write-Host "✅ No changes to commit - working tree is clean" -ForegroundColor Green
        return
    }

    # Get current branch and check remote status
    $branch = git rev-parse --abbrev-ref HEAD 2>$null
    if (-not $branch) {
        # Fresh repo, no commits yet - default to main
        $branch = "main"
        git checkout -b main 2>$null
    }

    $remoteUrl = git remote get-url origin 2>$null

    # Display repository status
    if ($remoteUrl) {
        Write-Host "📡 Remote: origin" -ForegroundColor DarkCyan
    } else {
        Write-Host "📁 Local repository (no remote configured)" -ForegroundColor Yellow
    }

    $commits = git log --oneline --color=always -n 2 2>$null

    if (!(Invoke-PFGitCommit -Status $status -Commits $commits -Branch $branch -HasRemote:([bool]$remoteUrl))) { return }

    # Check if remote exists BEFORE attempting to push
    $remoteUrl = git remote get-url origin 2>$null
    $hasUpstream = git rev-parse --abbrev-ref --symbolic-full-name "@{u}" 2>$null
    $hadRemoteInitially = [bool]$remoteUrl

    if (-not $remoteUrl) {
        Write-Host "⚠️  No remote repository configured" -ForegroundColor Yellow
        Write-Host "🔍 This appears to be a local-only repository" -ForegroundColor Cyan

        # Check if GitHub CLI is available BEFORE offering to create remote
        if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
            Write-Host "❌ GitHub CLI (gh) is not installed - cannot create remote repository" -ForegroundColor Red
            Write-Host "📦 Install it from: https://cli.github.com" -ForegroundColor Cyan
            Write-Host "💡 After installing, run: gh auth login" -ForegroundColor DarkGray
            Write-Host "🔄 Then run git-a again to push your changes" -ForegroundColor Yellow
            return
        }

        # Offer to create remote repository
        if (Create-RemoteRepository) {
            # Re-check remote URL after creation
            $remoteUrl = git remote get-url origin 2>$null
            $hasUpstream = $null  # Force setting upstream on first push
        } else {
            Write-Host "❌ Cannot push without a remote repository" -ForegroundColor Red
            return
        }
    } elseif (-not $hasUpstream) {
        Write-Host "📡 Remote exists but no upstream branch set" -ForegroundColor Yellow
    }

    # Now attempt the push
    Write-Host "🚀 Pushing to remote..." -ForegroundColor Yellow

    $push = if ($hasUpstream) { Invoke-PFGitPush }
    else { Invoke-PFGitPush -Arguments @('-u','origin',$branch) }
    if (!$push.Success) {
        Write-Host "❌ git push failed. The commit remains local. Check remote access before retrying." -ForegroundColor Red
        if ($push.Message -match "repository not found|remote.*does not exist") {
            Write-Host "⚠️  The remote repository could not be found with the current credentials." -ForegroundColor Yellow
            Write-Host "💡 The remote URL is configured but the repository may have been deleted" -ForegroundColor DarkGray

            $recreate = Read-Host "Would you like to create a new repository? (y/N)"
            if ($recreate -eq 'y') {
                git remote remove origin
                if ($LASTEXITCODE -ne 0) { Write-Host 'Could not remove the old remote.' -ForegroundColor Red; return }
                if (Create-RemoteRepository) {
                    Write-Host "🚀 Retrying push to newly created remote..." -ForegroundColor Yellow
                    if ((Invoke-PFGitPush -Arguments @('-u','origin',$branch)).Success) {
                        Write-Host "✅ Successfully pushed to '$branch'" -ForegroundColor Green
                    }
                }
            }
        } else {
            Write-Host "💡 You may need to resolve conflicts or check your permissions" -ForegroundColor DarkGray
        }
        return
    }

    Write-Host "✅ Successfully pushed to '$branch'" -ForegroundColor Green

    # Show summary if this was a new remote creation
    if ($remoteUrl -and -not $hadRemoteInitially) {
        Write-Host "`n🎊 Complete! Your project is now live on GitHub!" -ForegroundColor Magenta
        Write-Host "📍 URL: $remoteUrl" -ForegroundColor Cyan
    }

}

# ── pwsh-h registration ───────────────────────────────────────────────────────
Register-PFCommand -Name 'git-a'      -Section '🎯 ENHANCED GIT WORKFLOW' -Synopsis 'add - commit - push, interactively' -Example 'git-a'
