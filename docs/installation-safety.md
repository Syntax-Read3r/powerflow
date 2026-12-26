# Protect your files and recover PowerFlow

## A paste, move or rename stopped

`cf "draft [1].txt"` puts one absolute file path on the clipboard. Change folders and use `pf`. In the same folder, choosing yes creates a numbered copy. At a collision, choose `r` to supply an unused filename in that folder. `mvf <file>` holds a move until `mv-t` succeeds or `mv-c` cancels it. `mvf -- --detailed destination.txt` treats the first name after `--` as a filename.

PowerFlow checks file identity, content and parent directories before a replacement. Directories can move to unused names on the same volume. Existing directories, links, junctions, multiple hard links and filesystems without the required safe rename operations can cause a refusal. Linux requires `stat`, `cp` and support for `renameat2`. Large files may need significant free space and time for staged copies and hash checks. On Linux, `mv` remains the system command.

If a command reports **Transfer incomplete**, stop writing to either path. Keep any `.powerflow-transfer-*` folder named in the message. Its `recovery.json` identifies the paths and hashes. `previous` holds a displaced destination when available. An interrupted exchange can also leave a file named `incoming` or `source`. Compare the files with `Get-FileHash -LiteralPath <path>`. Copy any distinct contents to separate safe names before deciding which to keep. An error while retiring the source can leave two complete copies. Repeating an overwrite immediately can destroy the evidence.

## Installation and updates

The initial script is executable code. Use the [official release assets](https://github.com/Syntax-Read3r/powerflow/releases/latest), review downloads in an empty folder, and keep locally trusted checkouts separate. Running `install.ps1` next to a source tree or using `-Prefix` explicitly trusts those files. A standalone bootstrap selects the release it shipped with. An already installed older updater uses its own download rules until you replace it.

`pfw check` checks availability. `pfw update` asks before installing. The updater pins the selected version and checks GitHub's metadata, archive length, SHA-256, entry names and layout. The archive supplies the installer and components together. GitHub supplies both the metadata and the file. This checks transfer integrity without providing an independent publisher signature. If verification fails, check connectivity and the official release assets. Avoid manually replacing the profile or fetching individual components.

`powerflow-uninstall` previews the same inventory as the installed `uninstall.ps1`. It requires typing `yes` and asks separately about tools. The standalone script accepts `-KeepDeps`. `-Yes` still keeps Scoop. Optional tools stay in place. `-Purge` additionally targets bookmarks, navigation roots and the saved SSH server list. On Linux, `bash install.sh --uninstall` also removes a matching unedited launcher. Edited launchers, PowerShell itself and your chosen login shell stay in place.

## A profile change stopped

1. Start `pwsh -NoProfile` or use `pwsh-recovery` option 5. Close other sessions that could write the same profile.
2. Keep a private copy of the profile directory, including hidden files, settings and any `*.powerflow-backup.*` files. Treat paths, settings and journals as private.
3. Keep `.powerflow-manifest.json` and `.powerflow-ownership.sha256` from the same successful installation. The receipt detects accidental changes to recorded ownership. Anyone able to rewrite both local files can also rewrite that receipt. Restore a missing or inconsistent pair from your own trusted backup. Legacy migration recognises v5.9.1 and v5.9.2 using a bundled reference inventory. For older or unrecognised installs, preserve the old tree and compare it with the matching trusted release before migrating.
4. An interrupted operation may leave `.powerflow-recovery`. New writes stop until it has been reviewed. Compare each `journal.jsonl` entry with the actual destination and numbered `.old`, `.new` and `.undo` files. Restore a complete matching backup or reconcile entries in reverse order using their recorded hashes. Preserve any concurrent edits under separate names. Move the recovery directory to private storage only after verification. Package-manager changes require separate review.
5. Preserve edits to shipped files before restoring their matching release copies. Customised settings, untracked files and the original profile backup survive removal. A subsequent fresh install will refuse to overwrite an unowned file. Move it to private storage first, then reapply the preferences you want. Recovery option 4 offers a verified reinstall of the loaded release.

## New projects and earlier credentials

`create-next` writes a blank `.env.example`, ignored `.env.local` and `.env.docker`, and ignore rules for Git and Docker. Set `DATABASE_URL`, `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD` and `NEXTAUTH_SECRET` privately. Use host `db` for the container connection. The generated Compose scripts pass `--env-file .env.docker`. Configure `CI_DATABASE_URL`, `CI_POSTGRES_DB`, `CI_POSTGRES_USER` and `CI_POSTGRES_PASSWORD` as repository secrets for a disposable CI database.

Existing projects stay unchanged. Privately review their generated configuration, tracked files, history and CI output. If real credentials were shared, revoke or rotate them, update the private configuration and follow your repository's incident procedure. Avoid pasting values into issues, logs or commits.

## Git cleanup

Run `pwsh-h git-f` or `pwsh-h git-next` for command help. Inspect the preview and cancel with Enter if anything is unexpected. `git-f` can discard staged and unstaged work, remove listed untracked files and fetch and prune configured remotes. It protects ignored files and lockfiles unless you select and separately confirm `--include-ignored` or `--include-lockfiles`. `git-next` removes the build cache and runs `npm ci`, which replaces dependencies and may execute package scripts. It requires an existing `package-lock.json`. A failed native command stops later steps. Earlier completed steps can remain in effect.
