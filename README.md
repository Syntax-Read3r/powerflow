# 🚀 PowerFlow

> A beautiful, intelligent PowerShell profile that supercharges your terminal experience with smart navigation, enhanced Git workflows, and productivity-focused tools.

[![Latest Release](https://img.shields.io/github/v/release/Syntax-Read3r/powerflow)](https://github.com/Syntax-Read3r/powerflow/releases)
[![PowerShell](https://img.shields.io/badge/PowerShell-7.0%2B-blue.svg)](https://github.com/PowerShell/PowerShell)
[![Windows Terminal](https://img.shields.io/badge/Windows%20Terminal-Recommended-brightgreen.svg)](https://github.com/microsoft/terminal)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

## 🎬 Demo

<div align="center">

### See PowerFlow in Action!

<!-- Upload demo-video.mp4 to GitHub Issues to get the CDN link, then replace this line: -->
<!-- https://github.com/Syntax-Read3r/powerflow/assets/USER_ID/VIDEO_ID.mp4 -->

![PowerFlow Demo](assets/demo-pic.png)

### Feature Screenshots

<img src="assets/demo-pic-1.png" width="45%" alt="PowerFlow Git Workflow"/> <img src="assets/demo-pic-2.png" width="45%" alt="PowerFlow File Operations"/>

_🎥 **Full video demo**: Upload `assets/demo-video.mp4` to a GitHub issue to get the embeddable link_

</div>

## ✨ Features

Read the [command guide](docs/command-names.md) for the v5.10.1 names, platform differences and migration notes. Use `pfw help tab` or `pfw help open-nt` to find the same tab controls.

**Breaking change in v5.10.1** — The Next.js generator and its short name have been removed. Update scripts that call `create-next` or `create-n`. Existing projects remain untouched.

### 🧭 Smart Navigation System

- **Intelligent Project Search**: `nav chess-guru` finds projects across multiple directories
- **Persistent Bookmarks**: Create, manage, and navigate to frequently used locations
- **Fuzzy Search Integration**: Beautiful fzf interfaces for everything
- **Context-Aware Navigation**: Adapts based on your current location

### 🎯 Enhanced Git Workflow

- **Beautiful Add-Commit-Push**: Interactive workflow with visual feedback
- **Repository-Based Versioning**: Auto-increment versions from git tags
- **Rollback System**: Create rollback branches from any commit safely
- **Interactive Branch Manager**: Pick, create, delete branches with visual interface
- **GitHub Integration**: Browse, clone, and manage your repositories with token security

### ✂️ File Operations That Speak Bash

- **Real GNU flags**: `rm -rf`, `mkdir -p a/b/c`, `touch -c`, `ls -la` — your muscle
  memory just works, on Windows too
- **Move or cut**: `mv old.txt new.txt` moves like bash; `mv filename` cuts, `f put` pastes
- **Interactive Rename**: Beautiful interface for renaming files
- **Safety Checks**: `rm <dir>` without `-r` refuses, like GNU — a typo'd path should
  not take a tree with it

### 🎓 It Teaches You Linux While You Use It

- **`lesson <command>` / `l <command>`**: learn any command — runs nothing, always safe.
  24 lessons across 7 topics, with tab-completion
- **Brother commands**: `changemode` → `chmod`, `findtext` → `grep`, `dirsize` → `du` and
  20 more — same flags, same result, and each prints the real command it ran
- **`perms <path>`**: file permissions with every column actually labelled
- **`linux-lessons full|hint|off`**: teaching is a phase, not a permanent state

### 🔑 YubiKey

Start with `yubi setup` on the computer with your USB key. PowerFlow checks YubiKey
Manager CLI, asks before installing it and offers a first FIDO PIN when needed.
Use `yubi ssh` to create or test a hardware-backed SSH pair locally. Both `yubi` and
`yubikey` open the [complete reference](docs/yubikey.md). Review `yubi reset --dry-run`
before considering a destructive reset.

### 🌐 Servers by Name, Not by IP

- **`srv proxmox`** connects using a saved alias without repeating its username, address, or
  port in the UI—including the password prompt and failed-authentication message
- **Alias-only live status**: bare `srv` and `srv list` show the saved name plus `✅ online`,
  `🟡 host up, ssh not answering`, or `⛔ offline · last seen Jul 17`
- **Authenticated details**: `srv proxmox info` authenticates first and reveals the stored
  endpoint only when authentication succeeds
- **Tested before saving**: `srv add` probes the SSH port first, catching typo'd IPs

> A short-lived platform helper displays `Password for 'proxmox':` and passes the hidden input
> directly to OpenSSH's askpass pipe. The password is never stored, logged, echoed, placed in an
> environment variable, or added to a process command line.

### 🖥️ Machine Health at a Glance

- **`pc status`**: CPU, GPU, RAM spec, drives, free ports/slots, BIOS age, power plan,
  hardware errors — one screen, no hex, no GUIDs. Custom/OEM power plans get flagged
- **`pc ram`**: a map of where your memory is, in five levels — `huge` `large`
  `medium` `small` `tiny`. Read-only, five rows instead of 167. Open one with `-ram huge`
- **`pc ram java`**: that program's processes with **command lines**, so you can tell
  eight javas apart. Enter closes one process (confirm with its PID), ctrl-a closes the whole
  program (warned harder) — system-critical processes and your own shell are never killed
- **`pc cap set 85` / `pc cap restore`**: cap CPU speed with **guaranteed restoration** —
  the prior state is recorded to disk before anything changes
- **`pc rename web-prod`**: rename the machine **and** sync `/etc/hosts` in the same step.
  Renaming alone leaves the resolver naming the old host, and every later `sudo` stalls on
  *"unable to resolve host"* — it still works, which is exactly why nobody traces it back.
  Previews both edits, backs the file up, and verifies the new name resolves
- **`storage report`**: `lsblk` + `fdisk -l` + `swapon --show` + `free -h` + `/etc/fstab` in
  one read-only view, and it never asks for a password
- **`--educate` on any command**: a plain-English footer explaining what you just looked at,
  printed *after* the data so an expert ignores it by not reading down
- **`room list`**: every AI agent watcher on the machine, and whether it is actually
  **live** — then `room stop <name>` ends it. Previously you could only ask the agent
  to stop itself

### ⚡ Proxmox Without the Incantations

- **`pmx`**: node, disks, ZFS pools, guests and pending updates on the host — one command
  instead of `pvesh` + `lsblk` + `smartctl` + `zpool` + `journalctl`
- **VM management from either side**: use local transport on Proxmox or a saved `srv` SSH
  alias from Windows/Linux for VM discovery, full clones, CPU/memory changes, disk growth,
  lifecycle actions, and snapshots
- **Clone and start** — add `--start` to power on a verified clone. Optionally
  [register Debian first-boot setup](docs/proxmox.md#start-a-clone-and-verify-first-boot)
  using the experimental helper installed separately on the owning node.
- **Private VMID register** — `pmx id add` records ranges, guests and holds offline.
  Compare a plan with `pmx id 4101 --live` or check a possible number with
  `pmx id next Web/Example`. [Set up a register](docs/proxmox.md#private-vmid-register).
- **Resource pools and startup** — `pmx tree` connects pools and guests, including empty
  groups. Add disk, RAM and CPU with `pmx -tsmc`. Preview a move or a new destination
  with `pmx pool mv 205 Web/Demo --dry-run`. Check the next boot
  independently with `pmx vm autostart`. See the [operator guide](docs/proxmox-resource-pools.md).
- **VM consoles** — on the owning Proxmox host, run `pmx console --check` to see current
  and pending sockets. Use `pmx console` to pick a running VM, or open it by ID or full name.
  The guest handles login. [Opening and leaving a console](docs/proxmox.md#vm-consoles).
- **Local ZFS mirrors** — use `pmx help` to inspect a pool, review disk exclusions,
  choose each pair and [save a native preview](docs/proxmox.md#local-zfs-mirrors).
  Live additions are disabled pending lab validation.
- **Private connection state**: unavailable password-only remote management shows the saved alias
  and directs you to `srv proxmox`; raw `user@host` SSH errors never reach the PMX dashboard
- **VM networking in human terms**: `pmx vm network`, `pmx vm nic`, and `pmx vm ip` separate
  configured adapters from addresses reported inside the VM; native Proxmox vocabulary stays
  hidden unless you ask for `--show-native`
- **Guest OS management**: `pmx guest <vm> access`, `hostname check`, `service status`,
  `docker diagnose` and guarded changes over a separate verified SSH association. Use
  `pmx help` for the action inventory and [guest management guide](docs/proxmox-guest.md).
- **`pmx net status`**: which VMs are running, what addresses their agents report, and which
  have SSH answering — one table instead of `qm list` plus one `qm guest cmd` per VM plus an
  ssh attempt each. It probes **only** addresses the guest agent reported: no ARP, no DNS
  guessing, no DHCP leases, no subnet sweep. `ready` means the TCP port answered, and says so
  — not that a login would succeed
- **Safe mutations**: every change previews, confirms in a real terminal, re-reads state,
  executes an allow-listed `qm` operation, verifies the result, and writes a secret-free audit
  record. `--dry-run` stops before execution
- **`pmx disk sdg report`**: *is this drive genuine?* Zero WWN, a generic model string, a
  six-digit serial, a drive that refuses SMART, a size that disagrees with itself, kernel
  I/O errors — each is evidence, and the report says which fired and what it means
- **`--write`** saves the whole bundle (report, raw SMART, kernel log, stable IDs) so a
  refund request is a file you attach, not a story you tell

### 🐳 Containers Without the Flags (`dkr` · `pman`)

- **`dkr` drives docker, `pman` drives podman** — one implementation, two entry points. The
  command *name* is the engine, so there is no `--engine` flag to remember and help text never
  becomes machine-dependent
- **One table, grouped by compose stack**, replacing
  `docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"`. Stopped containers are
  listed, not hidden
- **Mark several, act once**: with `fzf`, Tab marks containers and Enter picks one action for all
  of them — so stopping four becomes four keystrokes instead of four typed names
- **Names resolve from anywhere**: container → compose service → project → substring, so
  `dkr restart sonarr` works from any directory
- **`restart` is compose-correct** — a plain restart ignores an edited compose file, which is the
  classic "I changed the yml and nothing happened"
- **`down` can never reach `-v`**, so it cannot delete your named volumes
- **`pman stores`** shows every store a machine has. Podman keeps *rootless* and *rootful*
  containers in separate stores, so a container can be plainly running and still invisible —
  the engine answers truthfully that there are none *here*
- **Never a confident wrong answer**: when zero containers come back it re-probes engine health
  first, because podman can report a usable client version while the service is unreachable

### 🎨 Beautiful Interface

- **FiraCode Nerd Font Mono**: Auto-installed for single-cell icon display
- **Starship Prompt**: Cross-shell prompt with Git integration
- **Color-Coded Output**: Consistent visual feedback throughout
- **Auto-Update System**: Keeps PowerFlow current with latest features

### 🪟 Terminal Enhancement

- **Tab Management**: Create, switch, and close Windows Terminal tabs
- **Auto-Dependency Management**: Automatically installs required tools
- **Comprehensive Help**: Built-in documentation system
- **Performance Optimized**: Fast loading with smart caching

## 💻 Code Examples

```powershell
# Smart navigation - finds projects intelligently
nav my-react-app

# Enhanced Git workflow
pgit ui publish               # Beautiful add → commit → push interface
release              # Interactive release: pick patch/minor/major, commit, tag, push

# Cut and paste files
f cut important-file  # Hold a file for moving
# Navigate to destination
f put                 # Complete the move

# Interactive Git log
pgit ui log              # Beautiful log viewer with actions

# GitHub repo browser
github             # Browse your repos; select one to clone/open

# Learn Linux as you go
l grep             # a lesson on grep — runs nothing, always safe
perms ward-a       # permissions with every column explained
changemode 775 dir # runs chmod 775, and tells you it did

# Machine health
pc status          # CPU, GPU, RAM, drives, BIOS age, power, errors — one screen
pc ram     # a map of where your RAM went, in five levels
pc ram huge # open the level that matters — then drill in to close something

# PowerFlow
pfw                # Loaded version, platform and shortcuts
pfw check          # Check GitHub without installing
pfw update         # Review the version and confirm installation
pfw new            # Replay your last upgrade offline
```

## ⚡ Quick Installation

PowerFlow runs on **Windows and Linux** from one codebase.

### 🪟 Windows

```powershell
irm https://github.com/Syntax-Read3r/powerflow/releases/latest/download/install.ps1 | iex
```

### 🐧 Linux

```bash
# terminal — and start PowerFlow automatically on login
curl -fsSL https://github.com/Syntax-Read3r/powerflow/releases/latest/download/install.sh | bash -s -- --auto-login

# ...or a graphical installer (zenity / kdialog / yad)
curl -fsSL https://github.com/Syntax-Read3r/powerflow/releases/latest/download/install-gui.sh -o install-gui.sh
bash install-gui.sh
```

The Linux installer installs PowerShell if you don't have it (Debian, Ubuntu, Fedora,
Arch, openSUSE, Alpine), then PowerFlow, its dependencies, and a Nerd Font.

> #### ⚠️ On Linux, PowerFlow only loads when `pwsh` runs
>
> It is a PowerShell *profile*. Your login shell is normally bash, so after a reboot you
> land in bash and PowerFlow is **not there** — nothing is broken, you're just in a
> different shell. **`--auto-login`** (above) handles this by adding a guarded block to
> `~/.bashrc`. Already installed without it? Turn it on from inside PowerFlow — no
> re-install:
>
> ```
> pwsh-autologin          # start PowerFlow on login  (pwsh-autologin off to undo)
> ```
>
> The hook is guarded: if pwsh is ever removed or broken you still get bash, so you can't
> be locked out of your own server. Test it without logging out with `bash -l`.

> #### 🎨 If the prompt or `ls` shows boxes / Chinese characters
>
> That's a **missing Nerd Font** — Starship and lsd draw with special glyphs. The installer
> now installs one, but a font can only be *set* by you:
>
> ```
> pwsh-font          # install the font (if needed) and print the one terminal step
> ```
>
> Then set your terminal's font to **FiraCode Nerd Font Mono**. The Mono variant keeps
> lsd's icons from overlapping filenames.

### 🐧 Linux keeps its GNU coreutils

`rm`, `mv`, `cp`, `cat`, `grep` and friends stay the **real GNU tools** — PowerFlow never
shadows them. Its own versions are **`del`** and **`mvf`**.

### Prerequisites

| | |
|---|---|
| **Windows** | PowerShell 7.0+ · Windows 10/11 or Server 2016+ · Scoop (installed automatically if missing) |
| **Linux** | Any distro with apt / dnf / pacman / zypper / apk (PowerShell 7 is installed for you) |
| **Both** | Internet connection, for dependency installation |

**📖 [Complete Installation Guide](docs/installation.md)** · **[Upgrading from v2.x](docs/migration/v3-upgrade.md)**

## 🚀 What Happens After Installation?

PowerFlow automatically sets up your environment:

1. **🧰 Verifies the Windows prerequisite** - Scoop is installed automatically if missing
   and activated in the current shell; Linux uses the distro package manager
2. **🎨 Installs FiraCode Nerd Font Mono** - Scoop on Windows, direct download + `fc-cache`
   on Linux (re-run any time with `terminal font install`)
3. **📦 Installs Dependencies** - Starship, fzf, zoxide, lsd (Scoop / your distro's
   package manager)
4. **🔖 Creates Default Bookmarks** - Quick access to common directories
5. **🔄 Enables Auto-Updates** - Stay current with latest features
6. **💡 Shows Setup Tips** - Points you at the one manual step: setting the terminal font

### Final Setup Step

**Configure Windows Terminal Font:**
1. Open Windows Terminal → Settings (`Ctrl+,`)
2. Go to your PowerShell profile → Appearance
3. Set **Font face** to `FiraCode Nerd Font Mono`
4. Restart terminal and enjoy! 🎉

## 🎯 Quick Start Guide

### Navigation Basics

```powershell
# Create bookmarks for frequent locations
nav cb work          # Bookmark current directory as 'work'
nav b work           # Navigate to 'work' bookmark
nav list             # Interactive bookmark manager

# Smart project navigation
nav my-project       # Finds project in ~/Code or bookmarked directories
nav .. src           # Go up one level, then into 'src' directory
```

### Git Workflow

```powershell
# Enhanced add-commit-push
pgit ui publish                # Interactive workflow with file preview
release               # Interactive release: bump version, commit, tag, push

# Rollback system
pgit ui rollback create abc123        # Create rollback branch from commit
pgit ui rollback push              # Rollback branch workflow (only on rollback-* branches)

# Interactive tools
pgit ui branches                # Branch picker and manager
pgit ui log                # Beautiful log viewer
pgit ui status                # Interactive status viewer
```

### File Operations

```powershell
# Cut and paste workflow
mv myfile.txt        # Cut file (supports fuzzy search)
mv-t                 # Paste file in current directory
mv-c                 # Cancel move operation

# Smart rename
rn                   # Interactive file picker and rename
rn myfile.txt        # Direct rename with interface

# Enhanced listing
ls                   # Beautiful directory listing
ls --tree            # Tree view with smart depth
ls -t                # Sort by time (real GNU flag)
```

### GitHub Integration

```powershell
# Browse your repositories (gh remains the GitHub CLI)
github                    # 10 recent repos; choose action 1 to clone here
github 20                 # Show 20 recent repos
github 50 --oldest         # Oldest last push first
github org my-team        # Browse an organization's repos

# Review projects that might be ready to retire
github stale                  # All owned repos, oldest last push first
github stale --older-than 1y  # No push for a year (also 180d or 6m)
github stale --pages          # Pages-enabled repos, including custom domains

# Token management
github token status       # Check token sources without revealing the value
github token reset        # Remove saved token; GITHUB_TOKEN is unchanged
github help               # Full command reference
```

Last push measures repository activity, not whether a project is still used. Review shows
Pages hosting, build status, site URLs, and archived/fork/template context. A Pages site with
unavailable details stays marked as enabled; unknown dates are grouped last. Review offers
inspect, open, copy, and clone actions. It never deletes or archives repositories.

With fzf in an interactive terminal, select a repository and choose an action; otherwise the
command prints a report. `gh-l`, `gh-l-org`, `gh-l-status`, and `gh-l-reset` still work and
print a migration hint once per session. Windows retains the existing Credential Manager
store; Linux uses `GITHUB_TOKEN` or an interactively entered token for the invocation.

## 🔧 Version Control Setup

### Release Workflow

PowerFlow releases are prepared through `release`: an interactive fzf workflow that bumps the version, commits, tags, and pushes to trigger the project's CI/CD pipeline. The pipeline validates, builds, and publishes the release.

#### How It Works

```powershell
release         # Prepare a release and push its tag
release setup   # Confirm this project and write its setup guide
release help    # Read-only usage reference (also --help or -h)
```

`git-rl` and `git-release` remain compatibility commands with a migration hint once per
session. Their existing `-h`/`--help` flags still open setup; the new `release -h`/`--help`
shows usage without writing files. An existing `docs/git-release-help.md` is recognized,
while new setup runs write `docs/release-help.md`. The command lives in the release chapter
of `pwsh-h`; versioning, tag creation, and publication behavior are unchanged.

The workflow:
1. Reads the current version from `config/PowerFlow.settings.ps1`
2. Presents a bump-type selector (patch / minor / major / custom)
3. Prompts for a release description
4. Updates `config/PowerFlow.settings.ps1` to the new version
5. Runs `git add .`, commits **all working-tree changes**, pushes, creates the tag, and pushes
   the tag. Review `git status --short` first; this is not limited to files you staged earlier.

**Example Flow:**
- **Current**: `v2.0.1` + pick **patch** → **Next**: `v2.0.2`
- **Current**: `v2.0.1` + pick **minor** → **Next**: `v2.1.0`
- **Current**: `v2.0.1` + pick **major** → **Next**: `v3.0.0`

#### Setting Up Development Environment

For PowerFlow development and contributions:

```powershell
# 1. Fork and clone the repository
git clone https://github.com/your-username/powerflow.git
cd powerflow

# 2. Set up upstream remote
git remote add upstream https://github.com/Syntax-Read3r/powerflow.git

# 3. Create development branch
git checkout -b feature/your-feature-name

# 4. Make your changes and test
# Edit files in components/ — the profile is now a bootloader
# that dot-sources 28 component files under components/ and config/
# Test your changes thoroughly

# 5. Commit and push your changes
pgit ui publish                # Use PowerFlow's own workflow!

# 6. Create pull request to upstream
```

#### Version Release Workflow

For maintainers creating releases:

```powershell
# 1. Ensure you're on main branch with latest changes
git checkout main
git pull upstream main

# 2. Run the release workflow
release              # fzf picker: choose patch/minor/major/custom

# This will:
# - Present a version bump selector
# - Update config/PowerFlow.settings.ps1 to the new version
# - Commit all changes with a versioned commit message
# - Push the commit to remote
# - Create and push the version tag (e.g., v2.0.2)
# - Trigger the GitHub Actions release pipeline
```

#### Manual Version Control

If you need to manage tags directly:

```powershell
# View tag history
git tag --list --sort=-version:refname

# Delete incorrect tags
git tag -d v2.0.0           # Delete locally
git push origin :v2.0.0     # Delete remotely
```

#### GitHub Actions Integration

PowerFlow includes automated release workflows:

- **🔍 Validation**: Checks profile syntax and version consistency
- **📦 Build**: Creates install scripts and release assets
- **🚀 Release**: Creates GitHub release with downloadable files
- **🔔 Notifications**: Updates auto-update system

**Release Process:**
1. Push version tag → Triggers workflow
2. Workflow validates and builds release
3. Creates GitHub release with install scripts
4. Users get auto-update notifications

#### Best Practices

**For Contributors:**
- Always test your changes thoroughly
- Use descriptive commit messages
- Create feature branches for new work
- Don't create version tags (maintainers only)

**For Maintainers:**
- Use `release` for all version releases
- Update `CHANGELOG.md` before running `release`
- Test the release workflow in development
- Monitor GitHub Actions for build status

**Version Tag Format:**
- ✅ `v1.0.0` - Semantic versioning with 'v' prefix
- ✅ `v1.2.3` - Major.Minor.Patch format
- ❌ `1.0.0` - Missing 'v' prefix
- ❌ `v1.0` - Incomplete version number

## 📚 Complete Feature Reference

Start with `pfw help` or `pwsh-h` for the module index and command reference. Try `pwsh-h -a` to search by a short name,
or `pfw help git-rl` to check exactly what a familiar spelling does. The manual
groups related commands. Each spelling keeps its own defaults and safety checks.
For example, `release help` shows instructions while `git-rl -h` opens the setup
workflow. Use `pmx help` for the full Proxmox reference.

### Smart Navigation & Bookmarks

| Command               | Description                              |
| --------------------- | ---------------------------------------- |
| `nav <project>`         | Smart project search with fuzzy matching |
| `nav -docs <name>`      | Search from a named starting point — see below |
| `nav -pics`             | Go straight there, no argument needed    |
| `nav bookmark go <bookmark>`      | Navigate to bookmark                     |
| `nav bookmark save`               | Bookmark the directory you are in        |
| `nav setup`             | **Find the drive your code is on**, name it, and make `nav` search it |
| `nav anchors add . <name>` | Make **your own** starting point → `nav -<name>` |
| `nav anchors add D:\Projects pro` | One anchor, several spellings → `nav -projects` **and** `nav -pro` |
| `nav anchors`           | Every starting point: built-in vs yours  |
| `nav anchors remove <name>` | Remove one you made, by any of its spellings (built-ins are protected) |
| `nav list`              | Interactive bookmark manager             |
| `nav roots`             | Where a bare `nav` searches, plus every starting point |
| `nav roots add /srv`    | Also search `/srv` (or `/opt`, `/mnt/data`, …) |
| `..`, `...`, `....`, `.....` | Go up one to four levels. Try `... reports` to find a folder there |
| `back` / `cd-` | Return through this PowerShell 7 session’s location history |
| `here` / `here copy` | Show the current folder summary or copy its path |
| `here open` | Request the file manager. `op` also works when no other command owns it |

**Starting points** save you typing a path. The same names work on Windows and Linux:

```
-home  -code  -documents  -downloads  -pictures  -videos  -music  -desktop  -config  -tmp
                                    Linux also:  -srv  -opt  -www  -etc  -log  -mnt
       shorthand:  -docs  -pics  -dl  -vids  -desk  -cfg
```

```bash
nav -srv downloads      # search /srv for it, then pick from the same fzf you already know
nav -pics screenshots   # your real Pictures folder — OneDrive-redirected or local, whichever it is
ls  -srv complete       # list it without cd'ing
```

`/dev`, `/proc`, `/sys` and `/run` are deliberately excluded — there is nothing in a
kernel-backed pseudo-filesystem to navigate to. On Windows the folders are read from the
**Known Folder registry**, so `-docs` finds your real Documents even when OneDrive has moved it;
`pc settings` → *User folders* switches to local paths and offers to create any that are missing.

### Enhanced Git Workflow

`pfw git status` and `pgit status` run Git. `pgit ui status` opens the PowerFlow tool. Native Git aliases and helpers take precedence over abbreviations. For raw bytes and output redirection use `git` directly.

| Command           | Description                                          |
| ----------------- | ---------------------------------------------------- |
| `pgit ui publish`           | Review changes, enter a commit message and push. Escape stops before staging |
| `release`          | Interactive release: bump version, commit, tag, push. Reads any project's own version file — `package.json`, `pyproject.toml`, `Cargo.toml`, `*.csproj`, `build.gradle`, `VERSION` — and keeps several in sync. In a project **not yet set up** for releases it says so and points at `release setup`, writing nothing |
| `release setup`       | Set up `release` in **another** project. Confirms you are in the right folder first, then writes the walkthrough to `docs/release-help.md` **in that project** and copies an AI setup prompt to your clipboard. With an assistant open in the repo there is nothing to paste — point it at the file |
| `release help` | Show usage without prompting, writing, or preparing a release |
| `pgit ui rollback create <commit>` | Create rollback branch from commit                   |
| `pgit ui rollback push`         | Rollback branch add-commit-push                      |
| `pgit ui log`           | Interactive log viewer with actions                  |
| `pgit ui branches`           | Branch picker. Deleting from origin requires separate confirmation |
| `pgit ui branch delete topic` | Delete a merged local branch. `pgit ui branch force-delete topic` also deletes unmerged work |
| `pgit ui status`           | Interactive status viewer                            |

### File Operations

Try `file help` or `f help`. On Linux use `f` when the native `file` utility is installed. The direct `mvf` command still holds a single file, and bare `del` still opens the picker. The grouped `move` requires a destination and `delete` requires explicit paths. Linux `rm` and `mv` keep their native meanings.

| Command              | Description                                        |
| -------------------- | -------------------------------------------------- |
| `f copy "one file.txt"` / `f cp "one file.txt"` | Copy one file path to the clipboard for paste |
| `f paste` / `pf` | Copy the file here, or give a destination folder. `pfw` manages PowerFlow |
| `f cancel` | Cancel a held move without changing the clipboard |
| `f move <src> <dst>`    | Move or rename, like bash (`-f` force, `-n` never overwrite) |
| `f move <a> <b> <dir>/` | Move several files into a directory                |
| `f cut <file>`         | Hold one path for a later move          |
| `f put`               | Paste cut file                                     |
| `f rename [file]`          | Interactive file rename                            |
| `f rename <file> --chmod 600` | Rename and set the mode in one step — applied to the **new** path and verified by reading it back. A failed chmod never undoes the rename (Linux) |
| `ls --perms`         | A permission view: mode first in both notations, ⚠ only where earned (world-writable, setuid, setgid) |
| `del`                | fzf picker, then confirm before deleting           |
| `f delete -rf <dir>`      | Recursive force remove — bash muscle memory works  |
| `f delete *.log`          | Wildcard removal — lists every match, one confirm  |
| `ls -la` / `ls -t`   | Real GNU flags (list all / sort by time)           |
| `ls --tree`          | PowerFlow's tree view with smart depth             |

On Windows only — these three are GNU clones for a platform that ships none of them
(`windows-only/coreutils.ps1`). On Linux the real tools are better and are left alone:

| Command             | Description                                        |
| ------------------- | -------------------------------------------------- |
| `mkdir -p a/b/c`    | Create the whole chain                             |
| `touch -c <file>`   | Bump timestamp only if it exists — never truncates |
| `rmdir <dir>`       | Remove a directory; asks before taking contents    |

### Learn Linux While You Use It

| Command                | Description                                      |
| ---------------------- | ------------------------------------------------ |
| `lesson <command>`     | Learn any command — runs nothing, always safe    |
| `l grep` · `l rm`      | Shorthand; tab-completes commands and topics     |
| `lesson permissions`   | Every lesson in a topic (7 topics, 24 lessons)   |
| `perms <path>`         | Permissions with every column labelled           |
| `changemode 775 <dir>` | Brother of `chmod` — same flags, teaches the real command |
| `dirsize -sh *`        | Brother of `du` (also: `diskfree`, `listports`, `systemlogs`, …) |
| `defaultmode 022`      | The umask, with what it actually produces        |
| `linux-lessons off`    | Hide the teaching (`full` · `hint` · `off`)      |

### Machine Health

| Command              | Description                                       |
| -------------------- | ------------------------------------------------- |
| `pc status`          | Vitals: power plan, CPU cap, HW errors, BIOS age  |
| `pc power`   | Every power plan, caps decoded — no hex, no GUIDs |
| `pc crashes` | Hardware errors, bugchecks, dumps (`-export` bundles the evidence) |
| `pc bios`    | Firmware version, age, board model                |
| `pc ram`     | The map: how much memory sits in each level (read-only) |
| `pc ram huge`| One level: `huge` · `large` · `medium` · `small` · `tiny` (`-min N` for a custom cut-off) |
| `pc ram java`| That program's processes with **command lines** — Enter closes one, ctrl-a closes all |
| `pc cap set 85`          | Cap CPU speed — prior state recorded for safe undo |
| `pc system` | What this machine IS: hostname, OS, kernel, arch, virtualisation, container, model |
| `storage report`| Volumes, memory, swap and disk layout in one read-only view |
| `pc rename <new-name>` | Rename this machine **and** keep `/etc/hosts` in step, so `sudo` does not start stalling. Previews both edits, backs the file up, verifies the name resolves |
| `storage root`        | **Which drive could hold what grows**, and what is still on the system one (read-only) |
| `storage d SteamLibrary` | Open a folder on the selected drive. Follow Next or Up to change depth |
| `storage d 'SteamLibrary/steamapps/common'` | Inspect the immediate children only. For a Linux mount, try `storage /mnt/data 'Games/Library'` |
| `storage 'D:\SteamLibrary'` | Size the immediate files and folders inside a directory, largest first |
| `storage report`     | One read-only view instead of `lsblk` + `fdisk -l` + `swapon` + `free` + `cat /etc/fstab` — and no sudo |
| `shell keys`          | What Ctrl+Left/Right, Ctrl+Del and Ctrl+Shift+Arrow are bound to, and who bound them. PowerFlow fills in unbound chords (five of them on Linux) and never replaces one that works |
| `<any command> --educate` | A plain-English footer explaining what you just looked at. Opt-in, printed after the data, so an expert ignores it by not reading down |
| `pc cap restore`     | Put back exactly what was recorded                |
| `room list`          | Every agent watcher on this machine — which are **live**, and stop them |
| `room stop <name>` | Stop a room: disarm it and end its watcher process |
| `room start <name>`| Re-arm a room you previously set up (arm is boot-scoped) |

### YubiKey

Use either `yubi` or `yubikey`. [Setup, permissions and recovery](docs/yubikey.md)

| Command | Purpose |
| --- | --- |
| `yubi` | Read the offline reference |
| `yubi setup` | Check software and connect a USB key |
| `yubi list` | List attached keys with masked serials |
| `yubi status` | Check model, firmware and FIDO PIN state |
| `yubi pin` | Set a first PIN or change a PIN you know |
| `yubi ssh` | Create or test a hardware-backed SSH key locally |
| `yubi reset --dry-run` | Preview what a reset would erase |
| `yubi reset` | Review and confirm permanent loss of FIDO credentials |

### Proxmox VE

`pmx` is one command for the things you otherwise reach for `pvesh`, `lsblk`, `smartctl`,
`zpool`, `journalctl` and `qm` to answer. Host and physical-disk inspection runs locally on a
Proxmox node. VM management can run there too, or over SSH from Windows/Linux through a saved
`srv` alias. PMX stores the alias and policy settings, never an SSH key or password.

| Command                  | Description                                     |
| ------------------------ | ----------------------------------------------- |
| `pmx`                    | Node dashboard: uptime, load, memory, storage, guests, updates |
| `pmx config set host <srv-alias>` | Select a saved SSH target; use `pmx config validate` to test it |
| `pmx discover` / `pmx node status` / `pmx storage list` | Discover nodes, bridges, VM storage, templates and capacity |
| `pmx tree` | Connect pools, guests and states in a tree. Add `--explain` for counts, owners and raw states |
| `pmx console --check` | Inspect current and pending serial sockets on local VMs and templates. Guest logins stay untested |
| `pmx console` / `pmx console 102` / `pmx console lab-web` | As root on the owner, pick a running VM or supply its ID or unique name. Sign out of your own guest shell before Ctrl+O |
| `pmx id` / `pmx id add` | Browse or enter private VMID ranges, guests, moves and holds offline |
| `pmx id 4101` / `pmx id 4100-4199` / `pmx id Web/Example` | Look up a number, interval or project. Add `--live` to compare with Proxmox |
| `pmx id next Web/Example` | Check a candidate in an active range without reserving it |
| `pmx pool list` | List complete pool IDs and direct and subtree counts. Use `pmx pools` for storage and ZFS. |
| `pmx pool status Web` | Inspect one branch including child groups and direct storage members |
| `pmx pool create Web/Reports --dry-run` | Preview one empty pool under an existing parent |
| `pmx -tsmc` · `pmx tree --storage --memory --cpu` | Add disk, RAM and CPU usage. Use `pmx -tm` for RAM or `pmx -c` for CPU |
| `pmx pool mv 205 Web/Demo --dry-run` | Preview the resolved path, including any proposed pool creation |
| `pmx pool move 204 Development --dry-run` | Preview first assignment or transfer of one QEMU VM or template |
| `pmx list` / `pmx vm list` | Read VM inventory (`pmx list` is the `qm list` spelling) |
| `pmx status`             | [Memory and root disk used, available, total and percentage](docs/terminal-views.md). Same as `pmx node status`. Use `pmx storage list` for VM image storage |
| `pmx net status`         | **Which VMs can I actually get into:** state, agent, address and SSH per VM. Probes only agent-reported addresses — never scans — and `ready` means the TCP port answered, not that a login would succeed |
| `pmx net <vm> status`    | The same for one VM, with every interface listed |
| `pmx vm next-id`         | The authoritative next free VMID |
| `pmx vm show <vm>` / `pmx vm status <vm>` | Inspect one VM by name or VMID |
| `pmx vm config <vm>` / `pmx vm config <vm> --current` | [Inspect the detailed configuration](docs/proxmox.md#inspect-a-vm). The default includes pending edits. |
| `pmx vm clone 900 lab-web --pool Web/Demo --dry-run` | Preview a stopped, full copy in an existing resource pool, retaining source storage |
| `pmx vm clone 900 lab-web --start --dry-run` | Preview an immediate start after clone verification. Host autostart stays unchanged. |
| `pmx vm clone 900 lab-web --start --first-boot-setup --dry-run` | Preview the [one-time Debian setup](docs/proxmox.md#start-a-clone-and-verify-first-boot) with the optional owner helper. Omit `--start` to leave setup pending. |
| `pmx vm first-boot status 4102` | Read the recorded hostname and Ed25519 result after reconnecting. |
| `pmx vm autostart 102` / `pmx vm autostart video-demo --explain` | Check start at boot, startup order, timing and the host service |
| `pmx vm rename <vm> <name> --dry-run` | Preview a guarded Proxmox display-name change |
| `pmx guest <vm> access` / `pmx guest <vm> link <srv-alias> --dry-run` | Inspect the guest connection or preview a verified SSH association |
| `pmx guest <vm> hostname check` / `pmx guest <vm> hostname sync --dry-run` | Compare the VM and Debian names or preview synchronization |
| `pmx guest <vm> ssh fingerprint --via agent` | Read the Ed25519 public host fingerprint for manual comparison |
| `pmx guest <vm> hostname sync --via agent --dry-run` | Preview a [guarded Debian rename before guest SSH](docs/proxmox-guest.md#set-up-a-running-clone-before-guest-ssh) |
| `pmx guest <vm> service status docker` / `pmx guest <vm> docker diagnose <container>` | Inspect a service or the container's configured and active port bindings |
| `pmx guest <vm> upgrade --dry-run` | Review a conservative cached Debian upgrade plan |
| `pmx guest --all hostname check` | Compare names across the selected node without interactive guest prompts |
| `pmx vm network <vm>` / `pmx vm net <vm>` | Combine configured adapters, VM-reported addresses, agent state, and an inferred primary candidate |
| `pmx vm network adapters <vm>` / `pmx vm nic <vm>` | Show virtual adapter model, bridge, MAC, firewall, VLAN, and link configuration |
| `pmx vm network addresses <vm>` / `pmx vm ip <vm>` | Show addresses reported from inside a running VM; use `-4` or `-6` to filter |
| `pmx vm network stats <vm>` / `pmx vm net stats <vm>` | Show exact receive/transmit counters reported by the VM agent |
| `pmx vm network list` / `pmx vm net list` | Summarize adapters, addresses, and agent state across QEMU VMs |
| `pmx vm clone linux-template app-vm` or `pmx vm clone 850 app-vm` | Preview and confirm a full clone with the next available VMID and the source disks’ storage placement |
| `pmx vm clone 850 app-vm --dry-run --explain --show-native` | Show the placement, capacity, and native command without cloning |
| `pmx vm cpu set <vm> --cores <number>` | Guarded CPU allocation change |
| `pmx vm memory set <vm> --size <size>` | Guarded memory allocation change |
| `pmx disk list --vm <vm>` | List IEC size, boot/data role, storage, and backing identity |
| `pmx disk grow <vm> <size>` | Grow automatically only when exactly one eligible disk exists |
| `pmx disk grow <vm> <slot> <size>` | Grow an explicitly selected disk to a final size; never shrink |
| `pmx disk grow --vm <vm> --disk <slot> --to <size>` | Script-friendly explicit disk growth |
| `pmx vm start <vm>` / `pmx vm shutdown <vm>` | Guarded start and graceful shutdown |
| `pmx snapshot list --vm <vm>` / `pmx snapshot create --vm <vm> --name <name>` | Inspect and create named VM snapshots |
| `pmx disks`              | Every physical disk — model, size, SSD/HDD, what is using it |
| `pmx disk sdg`           | One disk in full: stable IDs, SMART, and what would be destroyed |
| `pmx disk sdg smart`     | The SMART report, decoded                       |
| `pmx disk sdg report`    | **Is this drive genuine?** Evidence-based authenticity + health verdict |
| `pmx disk sdg report --write` | Save the evidence bundle (report, raw SMART, kernel log, IDs) for an RMA |
| `pmx pools` / `pmx guests` / `pmx updates` | ZFS pools · VMs and containers · pending updates |
| `pmx zfs status <pool>` | Inspect the local pool, its mirrors, member errors, scan and capacity |
| `pmx zfs candidates <pool>` | List disk identities, sector sizes and reasons for exclusions |
| `pmx zfs plan <pool>` | Pick both disks in each mirror and optionally save a matched native preview |
| `pmx zfs verify <plan-id>` | Compare current membership and health with a saved plan, even after expiry |
| `pmx zfs apply <plan-id>` | Review the saved change locally. Live addition is disabled |

Run `pmx help` for the complete offline reference. Inline help flags show the same page.
Subgroup help has been retired. Guarded VM changes accept
`--dry-run` and `--show-native`; network reads also accept `-j`/`-t` and address-family
shortcuts `-4`/`-6` where documented.
Commands already under `pmx vm` take the VM name or VMID directly; `--vm` is reserved for
cross-resource commands such as `pmx disk` and `pmx snapshot`.

PMX uses `KiB`/`MiB`/`GiB`/`TiB` for binary sizes. Resize arithmetic always uses exact
configured bytes, never the decorative table. If a VM has multiple eligible disks, the concise
growth form lists them and stops; it never guesses which disk is the system disk.

### Appearance & Login

| Command                | Description                                              |
| ---------------------- | ------------------------------------------------------- |
| `terminal font install`            | Install the Nerd Font, then show the terminal-font step  |
| `terminal font status`    | Is the font installed? (installs nothing)                |
| `pfw autostart on`      | Start PowerFlow on login — no installer re-run (Linux)   |
| `pfw autostart off`   | Stop starting on login                                   |
| `shell bash`            | Drop to bash without closing your SSH session (Linux)    |
| `pc settings`          | Menu that **applies** OS settings: timezone, locale, hostname, time-sync (+ keyboard on Linux) |
| `start-folder`         | Manage what runs at login — Enter toggles, ctrl-d deletes (alias `startup`) |

### System

| Command                  | Description                                     |
| ------------------------ | ----------------------------------------------- |
| `pc shutdown 1h 30m`        | Schedule a shutdown (10 min – 6 hr range)        |
| `pc shutdown cancel` / `s c`| Cancel a scheduled shutdown                     |
| `set-path <dir>`         | Add a directory to the User PATH (no quotes)     |
| `set-path --system <dir>` | Add to the System PATH (requires Administrator)  |

### Containers

`dkr` is docker, `pman` is podman. Every verb below works with either name.

| Command             | Description                                                  |
| ------------------- | ------------------------------------------------------------ |
| `dkr`               | Every container, grouped by stack; fzf multi-select to act    |
| `dkr logs [name]`   | Last 30 lines, timestamped and tidied, with a lifecycle footer — `-f` follows (streamed untouched), no name opens a picker |
| `dkr logs <name> 100` | That many lines (same as `--tail 100`); `--raw` for exactly what the engine printed; `-a` for all history |
| `dkr inspect [name]` | State, exit verdict, start/finish, stop signal and ports — no Go templates. `show` is the short spelling, `--json` keeps the structured form |
| `dkr shell [name]`  | Shell in: `bash` if the image has it, else `sh`               |
| `dkr up [stack]`    | Bring a compose stack up (works when nothing is running)      |
| `dkr down [stack]`  | Take it down — confirms, and keeps named volumes              |
| `dkr restart <name>`| Compose-correct restart, from any directory                   |
| `dkr stop` / `start`| No name opens a multi-select picker                           |
| `pman stores`       | Every store this engine sees, and where containers really are |

### Disk Reclaim

Nothing below **1 GB** is ever listed, and a query **cannot span two size bands** —
an unreviewable list in front of a delete action is how people destroy things.

| Command                  | Description                                             |
| ------------------------ | ------------------------------------------------------- |
| `storage apps`      | Overview of every size band, then drill into one         |
| `storage apps browse`         | Pick a size band, then browse installed apps             |
| `storage apps 2gb-4gb` | Apps in a range (must fit inside a single band)          |
| `storage big`               | Large **folders and files** (vhdx, node_modules, caches) |
| `storage big 50gb-200gb`    | The biggest offenders on disk                            |
| `storage big --path D:\`    | Scan a specific location instead of the usual hot spots  |

Bands: `1–5 GB` · `5–20 GB` · `20–50 GB` · `50 GB+`.
Each row shows **size and age** — big *and* old is the strongest reclaim signal.
Actions: open folder · copy path · **uninstall properly** · Recycle Bin · permanent delete.
Protected system paths are refused outright, and virtual disks (`.vhdx`/`.vmdk`) warn that
deleting them destroys every container and volume inside.

### Version Management

| Command              | Description                      |
| -------------------- | -------------------------------- |
| `pfw` · `powerflow` | Show the local overview. Both names accept the same commands. |
| `pfw check` | Check for a newer release without prompting or changing reminders |
| `pfw update` · `pfw -u` · `pfw --update` | Confirm a full update. `powerflow-update` stays available. |
| `pfw new` · `pfw new 5.9.1` | Replay the last upgrade or one release offline |
| `pfw version` · `pfw -v` · `powerflow-version` | Show the loaded version |
| `pfw status` | Show installation details with `Get-PowerFlowVersion` |
| `pfw help [topic]` · `pfw -h` · `pfw find` | Browse by module, open `pfw -h pmx console` or search without running a command |
| `pfw help --all` | Expand the offline command reference |
| `pfw keys` · `pfw edit profile` · `pfw edit starship` | Review shortcuts or open your settings. Windows also supports `pfw edit terminal` |
| `pfw autostart` · `pfw autostart on` · `pfw autostart off` | On Linux, check or change PowerShell startup after Bash login. Bare `pwsh-autologin` still enables it |
| `pfw bash` | Enter Bash on Linux. Exiting can end your SSH session |
| `pfw path add <folder>` · `pfw system [setting]` | Update your PATH or manage system settings. Quote paths containing spaces |
| `pfw font status` · `pfw font install` | Check or explicitly install the prompt font |
| `pfw startup apps list` | Inspect desktop startup entries. Use `open` or `add <path>` to manage them |
| `pfw reminders` · `pfw recovery` | Open the existing reminder controls or recovery menu |
| `Get-PowerFlowVersion` | Detailed version information   |

The longer `powerflow` spelling accepts the same actions when available.
Existing names remain supported through this transition. Look up an old name
with `pfw help pwsh-profile`. Both `pfw help "pmx console"` and `pfw -h pmx console`
open the same focused guide.

### Finding a command by task

Start with `pfw help` for the module list and full reference. Type `pfw -h ` and press Tab to see the guides available on this system. Try `pfw help git`, then `pfw help git branches`. The first shows the overview. The second explains branch changes, including the difference between deleting a merged branch and force-deleting one.

| What you want to do | Start here | Other topics |
|---|---|---|
| Read container output or locate resources | `pfw help dkr logs`, `pfw help pman stores` | Both engines have `logs` and `stores`. Pods belong to Podman. |
| Connect by a saved name | `pfw help srv` | `pfw help srv info` explains when connection details are revealed. |
| Work with a security key | `pfw help yubi reset` | `setup`, `ssh`. Read the recovery warning before considering a reset. |
| Check space or machine health | `pfw help storage apps`, `pfw help health vitals` | `storage big`, `pc system`, `pc shutdown cancel` |
| Manage agent watchers | `pfw help room` | Review what `--all` does to the scheduled connector. |
| Inspect work or recover a commit | `pfw help git history` | `branches`, `rollback` |
| Check access or review old repositories | `pfw help github token` | `github stale` |
| Set up a release | `pfw help release setup` | `release help` |
| Find and revisit folders | `pfw help nav bookmarks` | `roots`, `anchors` |
| Inspect or move files | `pfw help file-ops move` | `listing`, `clipboard` |
| Read a Linux lesson | `pfw help lesson files` | `permissions`, `text`, `archives`, `disk`, `network`, `processes` |
| Review shell and terminal actions | `pfw help shell jobs`, `pfw help tabs` | `shell environment` and, on Windows, `wsl` |

Help labels such as `file-ops` and `git branches` work inside help. Read the command spelling on the page before running it. `pfw help lesson rm` teaches the command without deleting anything. `pfw help yubi reset` runs no device operation. `pfw find` opens the searchable reference when an interactive picker is available.

For release instructions use `release help`. The legacy shortcuts `git-rl -h` and `git-release -h` open project setup.

### Finding PowerFlow settings

Run `pfw -h pfw` for a list of topics. These help commands work offline.

| Help | What you'll find |
|---|---|
| `pfw -h pfw update` | Check versions, review an update, manage reminders or recover an installation |
| `pfw -h pfw edit` | Open the profile, Starship configuration or Windows Terminal settings where available |
| `pfw -h pfw startup` | List desktop startup apps and review Linux shell login options |
| `pfw -h pfw system` | Check key bindings, PATH options, system settings and fonts |

For a read-only version check, run `pfw check`. On Linux, `pfw autostart` reports whether PowerShell starts after Bash login. Use `pfw autostart on` to enable it or `pfw autostart off` to undo it. The older `pwsh-autologin` command enables the hook when called without arguments.

For desktop login, `pfw startup apps list` prints the entries. In the interactive `pfw startup apps` picker, Enter toggles an entry, Ctrl+D requests deletion by name, Ctrl+O opens its folder and Esc closes the picker.

### Finding a Proxmox command

1. Run `pfw -h pmx` to see the host commands and eleven topics. Type `pfw -h pmx cons` and press Tab to complete `console`.
2. Run `pfw help pmx console` for the prerequisites, examples and safe exit instructions. The help page works offline and opens no session. `pfw -h pmx console --check` explains just the check.
3. On the owning Linux node as root, `pmx console --check` inspects the current and pending sockets. A configured socket does not guarantee a login prompt. The guest handles login. Pending-only ports cannot be opened.
4. Use `pmx help` for the full native reference, `pfw find` to search or `pfw help` to return to the manual.

If you see a blank screen or someone else's session, press **Ctrl+O** without typing into the guest. In your own shell, type `exit` until the login prompt returns, then press **Ctrl+O**. Detaching alone can leave you signed in.

See [reading terminal output](docs/terminal-views.md) and the [resource tree guide](docs/proxmox-resource-pools.md) for partial readings and how to cancel a pool move.

On startup, PowerFlow checks for updates once a day (via the `releases/latest`
redirect — no API quota) and offers: **install now · remind me tomorrow · snooze a
week · turn off**. Piped/non-interactive shells get one quiet line, never a prompt.

### Terminal Management

Windows uses Windows Terminal. Linux tab commands need an active tmux session.
Run `tmux` first if the command reports that there are no windows to manage.

| Command | Description |
| --- | --- |
| `tab new` / `tab new bash` | Request a new shell in this folder |
| `tab next` / `tab prev` | Request the adjacent tab |
| `tab go 3` | Select the third tab in the last active Windows Terminal window, or tmux window index 3 |
| `tab close 3` | Close a verified tmux window. On Windows, select it, save work and close manually |
| `exit` | Leave this shell. This may disconnect SSH |
| `terminal send <keys>` | Send keys to the focused terminal. Check focus and never send secrets |
| `shell bash` | On Linux, enter Bash and exit PowerShell when Bash finishes |
| `wslo` / `wslo "Demo Linux"` | On Windows, request a unique Ubuntu profile or specify a name |

WSL launchers use Windows Terminal’s settings file. From a local drive they
print a quoted `cd` command and try to copy it after Terminal accepts the request.
A failed clipboard write leaves the command on screen. These paths assume the
standard `/mnt/<drive>` layout.

### Configuration

| Command         | Description                    |
| --------------- | ------------------------------ |
| `shell profile`  | Edit PowerShell profile        |
| `shell prompt` | Edit Starship config           |
| `terminal settings` | Edit Windows Terminal settings |
| `pfw help` | Read the command manual or use `pfw find` to search |
| `pwsh-help`     | Long alias for `pwsh-h` (`pwsh-help --advanced` = `pwsh-h -a`) |

## 🔧 Configuration

### Auto-Installed Dependencies

On Windows, **Scoop is a PowerFlow prerequisite** and is installed automatically when missing.
Its shim is activated immediately so the same run can install:

- **Starship**: Cross-shell prompt with Git integration
- **fzf**: Fuzzy finder for interactive selection
- **zoxide**: Smart directory navigation with learning
- **lsd**: Modern ls replacement with icons
- **git**: Version control system
- **FiraCode Nerd Font Mono**: Single-cell prompt and file-list glyphs

Uninstall keeps Scoop by default, even with `-Yes`. An interactive uninstall asks separately
whether to remove it; answering yes first explains that Scoop removal affects every
Scoop-managed application, bucket and shim, then Scoop asks for final confirmation.

### Customization

```powershell
shell profile # Opens profile in VS Code for editing
```

### Disable Features

Edit `config/PowerFlow.settings.ps1` and set any of these flags to `$false`:

```powershell
$script:CHECK_DEPENDENCIES = $false    # Skip dependency checks
$script:CHECK_UPDATES = $false         # Skip PowerShell update checks  
$script:CHECK_PROFILE_UPDATES = $false # Skip PowerFlow update checks
```

## 🔄 Auto-Update System

**Coming from v5.9.1 or earlier?** Run `powerflow-update`, answer `y` at
the old prompt and open a new PowerShell session when installation succeeds.
The new commands become available when that session loads the updated profile.

```powershell
pfw check             # Look up the release without changing anything
pfw update            # Review the proposed update and confirm
pfw new               # Read the complete last upgrade offline
pfw new v5.9.1        # Look back at one release
pfw help pfw          # All shortcuts
```

`pfw -u`, `pfw --update`, `powerflow update`, `powerflow -u`,
`powerflow --update` and `powerflow-update` all use the same updater.
Enter declines a manual installation. Type `y` or `yes` to install, or `n`
or `no` to cancel. Only use `--yes` (legacy `-Yes`) when deliberately
approving an unattended update. The startup offer defaults to tomorrow.
You can also snooze for a week or turn off reminders with `pfw reminders`.

After a verified upgrade, the first interactive shell shows up to six examples.
`pfw new` includes the rest and covers any releases skipped since the earliest
unread upgrade. A fresh install shows the ordinary welcome. Replay then shows
the loaded release. Bundled history starts at v5.9.0. Older gaps link to
release notes. Examples are displayed as text and never run.

PowerFlow preserves existing commands with either shortcut name. If both names
are occupied, use `powerflow-update` and `pwsh-help`. `pf` still pastes files.
If installation fails, read the diagnostic and open `pwsh-recovery`. Option 8
only checks availability. The installer preserves your original profile backup
and settings. A partial replacement may require manual recovery.

## 🛡️ Safety Features

When you approve an update, PowerFlow downloads the selected release archive and
checks its size, SHA-256, layout and version before launching the bundled installer.
Keep the manifest, ownership receipt and original profile backup together.

- Use `cf "report [1].txt"` and `pf` to copy and paste a file. Use `f cut <file>` and `f put` to move it, or `f cancel` to cancel a held move. If a transfer stops, inspect both paths before retrying.
- Use `pgit ui copy hash` to copy a commit hash and `pgit ui log` for commit actions. The legacy cleanup commands require an interactive preview. Read `pwsh-h git-f` or `pwsh-h git-next` first.
- For a generated project, fill in the ignored environment files before starting its database.

See [how to check a partial transfer, recover an installation and configure project secrets](docs/installation-safety.md).


- **Profile backup** preserves the original pre-PowerFlow profile across upgrades.
- **Current Branch Protection**: Prevents deletion of active Git branches
- **Confirmation Prompts**: For destructive operations like file deletion
- **Path Validation**: Ensures operations target valid locations
- **Error Handling**: Graceful handling of missing dependencies
- **Corporate-Friendly**: Works in restricted environments

## 📖 Documentation

- **📦 [Installation Guide](docs/installation.md)** - Complete setup instructions
- **🚨 [Troubleshooting](docs/troubleshooting.md)** - Fix common issues quickly  
- **🎯 [Features Guide](docs/features.md)** - Detailed feature documentation
- **💡 [Contributing](CONTRIBUTING.md)** - How to contribute to PowerFlow

## 🆘 Need Help?

### Quick Self-Help

```powershell
pfw help            # Read the command manual
pfw find            # Search by task or an earlier name
pfw status          # Version and installation details
Get-Command starship, fzf, zoxide, lsd, git  # Check dependencies
```

### Common Issues

**Icons show as squares?** → Run `terminal font install`, then select FiraCode Nerd Font Mono in Windows Terminal
**Commands not found?** → Run PowerShell as Administrator for first setup  
**Profile won't load?** → Check execution policy: `Set-ExecutionPolicy RemoteSigned -Scope CurrentUser`

**🚨 [Full Troubleshooting Guide](docs/troubleshooting.md)** - Solutions for all common problems

### Community Support

- **🐛 [Report Issues](https://github.com/Syntax-Read3r/powerflow/issues)** - Bug reports and feature requests
- **💬 [Discussions](https://github.com/Syntax-Read3r/powerflow/discussions)** - General questions and community chat
- **📚 [Documentation](docs/)** - Complete guides and references

## 🤝 Contributing

Contributions are welcome! PowerFlow is community-driven and benefits from diverse perspectives.

### Quick Contributing Guide

1. **Fork the repository** and create a feature branch
2. **Make your changes** with clear, well-commented code  
3. **Test thoroughly** on different Windows/PowerShell versions
4. **Update documentation** if needed
5. **Submit a pull request** with a clear description

### Areas for Contribution

- 🚀 Additional Git workflow improvements
- 📁 More file operation enhancements  
- 🌐 Cross-platform compatibility
- ⚡ Performance optimizations
- 🔧 New navigation features
- 📖 Documentation improvements
- 🎨 UI/UX enhancements

**📄 [Contributing Guidelines](CONTRIBUTING.md)** - Detailed contribution instructions

## 🚀 Releases & Updates

PowerFlow uses semantic versioning and automated releases:

- **🏷️ [Latest Release](https://github.com/Syntax-Read3r/powerflow/releases/latest)** - Current stable version
- **📋 [All Releases](https://github.com/Syntax-Read3r/powerflow/releases)** - Complete version history  
- **📝 [Changelog](CHANGELOG.md)** - Detailed changes by version
- **🔔 Auto-Updates** - Get notified of new versions automatically

## 📄 License

PowerFlow is licensed under the [MIT License](LICENSE) - see the LICENSE file for details.

### What this means:
- ✅ **Use** - Personal, commercial, any purpose
- ✅ **Modify** - Change the code however you want  
- ✅ **Distribute** - Share your modifications
- ✅ **Private Use** - Use in private/internal projects
- ℹ️ **Attribution** - Keep the license notice (that's it!)

## 🙏 Acknowledgments

PowerFlow builds on amazing open-source projects:

- **[Starship](https://starship.rs/)** - Beautiful cross-shell prompt
- **[fzf](https://github.com/junegunn/fzf)** - Amazing fuzzy finding capabilities
- **[zoxide](https://github.com/ajeetdsouza/zoxide)** - Smart directory navigation
- **[lsd](https://github.com/Peltoche/lsd)** - Modern file listing with icons
- **[Windows Terminal](https://github.com/microsoft/terminal)** - Excellent terminal experience
- **[PowerShell](https://github.com/PowerShell/PowerShell)** - Powerful cross-platform shell

## 🌟 Star History

[![Star History Chart](https://api.star-history.com/svg?repos=Syntax-Read3r/powerflow&type=Date)](https://star-history.com/#Syntax-Read3r/powerflow&Date)

---

<div align="center">
  <strong>Made with ❤️ for the PowerShell community</strong>
  <br>
  <sub>If PowerFlow improves your workflow, consider giving it a ⭐!</sub>
  <br><br>
  
  **🚀 Ready to supercharge your terminal?**
  
  ```powershell
  irm https://github.com/Syntax-Read3r/powerflow/releases/latest/download/install.ps1 | iex
  ```
</div>
