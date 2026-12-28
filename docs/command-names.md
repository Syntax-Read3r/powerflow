# PowerFlow commands by task

Start with `pfw help`, search with `pfw find` or ask for a command directly. For example, `pfw help tab new` and `pfw help "tab new"` describe the same action. Try `pfw help open-nt` if you remember an older spelling. Reading a help page does not launch the action.

PowerFlow offers new names only where free. Use `powerflow` if `pfw` belongs to another program. If both are occupied, `pwsh-h` and the original commands are available. Use `Get-Command <name>` to check your session.

**Removed in v5.10.1** — `create-next` and `create-n` are retired without replacement. Update automation before upgrading. Projects, private settings and `git-next` maintenance remain independent. If an older definition cannot be verified during reload, start a new PowerShell session. See [installation safety](installation-safety.md).

## Terminal and shell

| Task | Preferred | Earlier spelling |
|---|---|---|
| Start PowerShell in this folder | `tab new` | `open-nt` |
| Request a shell | `tab new bash` | `open-nt -Shell bash` |
| Select index 3 | `tab go 3` | `open-t 3` |
| Move one tab | `tab next`, `tab prev` | `next-t`, `prev-t` |
| Close a verified tmux window | `tab close 3` | `close-t 3` |
| Leave the current shell | `exit` | `close-ct` |
| Clear the display | `clear` | `clr` |
| Send keys to the focused terminal | `terminal send <keys>`, `term send <keys>` | `send-keys` |

Indices must be single whole numbers from 1 to 9. On Linux use an active tmux session and its actual window indices. On Windows, run `tab go 2` inside Windows Terminal to request the second tab in its most recently active window. Numbered switches use `wt.exe` and count from 1. Windows Terminal cannot prove which tab has focus. Select the intended tab, check your work, save it and close it manually. Both numbered close commands decline there. Leaving a remote shell can disconnect SSH. Check focus before sending keys and never send secrets.

On Windows, `wslo` requests the unique visible Ubuntu profile. Use `wslo "Demo Linux"` for an exact profile name. Run the displayed directory command in the new tab if needed. `open-ubuntu` and `open-wsl-simple` remain available.

The typed shortcut defaults to off. Check `wslo --shortcut status`, enable with `wslo --shortcut on` and undo with `wslo --shortcut off`. This reserves a literal interactive `wsl open` or `wsl open "Demo Linux"` in a compatible PSReadLine session. Existing custom validation or Enter handlers can prevent activation. Use `wslo` in scripts. `wsl.exe open` always bypasses the shortcut.

## Machine, settings and learning

| Task | Commands |
|---|---|
| Check the machine | `pc status`, `pc system`, `pc power`, `pc bios`, `pc crashes --days 7` |
| Inspect RAM | `pc ram`, `pc ram huge`, `pc ram java`. Save work before stopping processes |
| CPU limit | `pc cap` reads it. `pc cap set 85` changes it. `pc cap restore` restores the saved value |
| Rename a host | `pc rename <name>`. Check the preview before confirming |
| Schedule or cancel shutdown | `pc shutdown 1h 30m`, `pc shutdown cancel`. `s` and `s c` retain the same limits |
| Change settings | `pc settings`, `pc path add <folder>`. System-wide PATH changes require elevated access |
| Manage desktop startup | `pc startup`, `pc startup list`, `pc startup open`, `pc startup add <path>` |
| Edit shell preferences | `shell keys`, `shell profile`, `shell prompt` |
| Check or install a font | `terminal font status`, `terminal font install`. Windows also has `terminal settings` |
| Linux login | `pfw autostart` reads the setting. Use `pfw autostart on` or `pfw autostart off` to change it. Bare `pwsh-autologin` still enables it. `shell bash` enters Bash |
| Adjust lessons | `teach full`, `teach hint`, `teach off`. `lesson chmod` reads a lesson |
| Check a saved server | `srv <name> info` |
| Agent rooms | `room list` or `room ls`, `room show <name>`, `room start <name>`, `room stop <name>`. Adding `--all` also changes the scheduled connector |

Earlier `pc-whoami`, `pc-cap`, `pwsh-keys`, `team-room` and `linux-lessons` routes still work. The shipped `pfw keys`, `edit`, `font`, `system`, `path`, `startup` and Linux `bash` forms remain available with either management prefix. Use `pfw help pfw` for their syntax. Review removal only from a verified installation with `pfw uninstall`. It accepts no options and asks before removal.

## Files and locations

Use `file` where available, or `f`. Linux normally has its own `file` command. If both names are in use, use the earlier forms below.

| Purpose | Grouped command | Earlier command |
|---|---|---|
| Copy a file path to the clipboard | `f copy "My report.txt"` or `f cp "My report.txt"` | `copy-file`, `cf` |
| Copy the file here | `f paste` | `paste-file`, `pf` |
| Hold one item for moving | `f cut "My report.txt"` | `mvf "My report.txt"` |
| Check the held item | `f status` or `f st` | `mvf` |
| Complete or cancel the move | `f put`, `f cancel` | `mv-t`, `mv-c` |
| Move immediately | `f move -n "My report.txt" Archive` or `f mv -n "My report.txt" Archive` | `mvf <source> <destination>` |
| Rename interactively | `f rename` or `f rn` | `rn` |
| Remove named items | `f delete <path>` or `f del <path>` | `del <path>` |

Clipboard and held moves are independent. A grouped move requires a destination. Use `-n` to avoid overwriting and `--` before a dash-leading filename. Grouped delete requires paths. Only the older bare `del` opens the picker. Review wildcard matches carefully. Force and recursion can remove files permanently.

`here` shows the current folder. Use `here copy` or `here c` for its path and `here open` or `here o` for the file manager. Use `nav bookmark save [name]` in a folder, `nav list` to browse and `nav bookmark go <name>` to return. Use `nav bookmark add <name>`, `rename <old> <new>` or `remove <name>` under the same prefix. Reusing a bookmark can replace its destination. `nav anchors add <path> [name]` creates a starting point. `nav anchors remove <name>` and `nav roots remove <path>` change your navigation settings.

## Follow a large folder

```powershell
storage d
storage d SteamLibrary
storage d 'SteamLibrary/steamapps/common'
storage 'D:\SteamLibrary'
storage /mnt/data 'Games/My Library'
```

The second word is relative to the volume. Use actual Linux spelling. Follow **Next** into the largest fully measured child directory and **Up** to return. No command changes your working directory. The first 20 rows use the total of all measured children, including hidden items. A folder row includes its descendants. Links and nested mounts are skipped. Partial totals are lower bounds. Logical bytes can differ from reclaimable space.

`storage report` displays disk and memory information. `storage apps` gives the overview, `storage apps browse` opens the browser, and `storage big` searches by size. `storage d apps` opens a folder named apps.

## Git, GitHub and releases

`pfw git status`, `powerflow git status` and `pgit status` run the installed Git. `pgit ui status` opens the PowerFlow status tool. For native Git help use `pgit --help`. To read PowerFlow help use `pfw help git`. Git helpers and aliases have priority. After global options such as `-C`, use full Git command names.

| Short form | Git command | Short form | Git command |
|---|---|---|---|
| st | status | lg | log |
| br | branch | df | diff |
| sho | show | sw | switch |
| co | checkout | ad | add |
| ci | commit | fe | fetch |
| pl | pull | ps | push |
| cl | clone | mg | merge |
| rbs | rebase | rs | restore |
| re | remote | tg | tag |
| ss | stash | bl | blame |
| wt | worktree | chp | cherry-pick |

Use lowercase shortcuts only when you know what your local Git configuration owns. Use native `git` for binary data, byte-sensitive pipelines, NUL-delimited formats and file redirection. The wrapper refuses known unsafe transfers. PowerShell can open or truncate a redirect target before the command starts.

Under `pgit ui` use `publish`, `branches`, `main`, `branch delete <name>`, `branch force-delete <name>`, `switch`, `rollback create <commit>`, `rollback push`, `log`, `status`, `copy hash`, `stash`, `remote` or `cleanup`. Use `pgit --ui` if Git owns `ui`. Force deletion can discard unmerged work. Review the cleanup preview before confirming.

Use `github` or `github org` to browse repositories. Search by full owner and name. Enter selects one row and can copy its URL. Esc cancels. Check the full name before acting. Incomplete or ambiguous lists cannot dispatch a selection. Pages hosting, build details and last push answer different questions. A quiet repository may still serve traffic. `github token status` checks the credential source.

`release help` reads instructions. `release setup` starts setup. For compatibility, `git-rl -h` and `git-release -h` still enter setup. `release` starts the interactive release workflow.
