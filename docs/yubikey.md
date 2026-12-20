# YubiKey on Windows and Linux

Run `yubi setup` on the computer with your USB key. Use an interactive PowerShell 7.4 or newer terminal. PowerFlow checks the CLI, asks before installing it, then checks your key. If you already have a usable FIDO PIN, setup leaves it alone. Run setup again to resume after a cancellation or software installation.

`yubikey` is the full spelling of `yubi`. The same eight actions appear in `pwsh-help` and `pwsh-h`. Search with `pwsh-help --advanced` or `pwsh-h -a`. Selecting a row opens the reference. You can also append `--help` to any action, even without a key or installed CLI.

| Command | Use it to |
| --- | --- |
| `yubi` | Read the reference offline. |
| `yubi setup` | Check software, connect a key and optionally create a first PIN. |
| `yubi list` | See attached keys and masked serials, including incomplete observations. |
| `yubi status` | Check model, firmware and FIDO PIN state. |
| `yubi pin` | Set a PIN or change one you know. |
| `yubi ssh` | Create or test a hardware-backed SSH key locally. |
| `yubi reset --dry-run` | Read the warning and check eligibility without a reset prompt. |
| `yubi reset` | Review permanent FIDO data loss and decide whether to continue. |

## Setup and access

1. **Check the software.** A verified YubiKey Manager CLI (`ykman`) 4.x or 5.x is reused. If it is missing, review the package and permissions. Press Enter to decline or type `y` to install. Setup checks the executable and version again. For a broken or conflicting installation, repair that installation before retrying.
2. **Connect the key.** Disconnect other authenticators. Press Enter to rescan, or Q to quit. You need one identifiable USB key. A short serial suffix helps identify it. PowerFlow checks the complete serial internally and stops if the device changes.
3. **Check the PIN.** Only an explicit missing PIN triggers an offer to create one. PIN creation has its own confirmation. Enter PINs only at Yubico’s native prompts. Never include a PIN or file passphrase in a PowerFlow command. Stop after a rejected PIN. For a temporary block, follow Yubico’s removal and reinsertion instructions. For a required change, use `yubi pin` if you know the current PIN.
4. **Verify.** A read-only check confirms the resulting PIN state. If that fails, check `yubi status` before deciding what to do. PowerFlow never resubmits your PIN. Each service still needs its own registration. A FIDO credential is what the site or app registers when you use your key to sign in.

### Software sources

| Platform | Installation and recovery |
| --- | --- |
| Windows x64 | Run setup as your normal user for [Scoop Main](https://github.com/ScoopInstaller/Main/blob/master/bucket/yubikey-manager-cli.json) `main/yubikey-manager-cli`. If Main cannot supply the CLI, setup can separately offer the machine-wide [WinGet package](https://github.com/microsoft/winget-pkgs/tree/master/manifests/y/Yubico/YubiKeyManagerCLI) `Yubico.YubiKeyManagerCLI`. A failed install stops the walkthrough. |
| Windows access | The resolver checks the Scoop shim and executable and the standalone Yubico CLI in Program Files. For FIDO operations reopen PowerShell as administrator **under the same account** and rerun the command. Elevated execution requires publisher verification. |
| Debian, Ubuntu, Fedora, Arch, Alpine | Setup checks the configured apt, dnf, pacman or apk repositories for `yubikey-manager`. Approve any required sudo prompt yourself. Check USB access rules if access is denied. Run SSH creation as the owner of the home directory, outside sudo. |

If a package is unavailable, follow [Yubico’s standalone installation guide](https://docs.yubico.com/software/yubikey/tools/ykman/Install_ykman.html). Check the source, package integrity and executable location before retrying. Automatic discovery on Linux expects a verifiable distribution package in `/usr/bin`. Other locations or unknown package managers can require manual use of Yubico’s tools. Setup never adds repositories, invokes another installer after failure or changes device interfaces.

## Local SSH keys

Run `yubi ssh` in your own account. Check the displayed key and disconnect other authenticators. Windows users should select the external USB security key in the system dialog. PowerFlow cannot bind OpenSSH to a YubiKey serial or infer that serial from a public key.

Use one trusted distribution of `ssh`, `ssh-keygen` and its security-key helper. The walkthrough checks native [Windows OpenSSH 8.9+](https://github.com/PowerShell/Win32-OpenSSH/wiki/FIDO---U2F-usage) or Linux OpenSSH 8.4+ with a FIDO-enabled helper and libfido2. Conflicting clients, Git or WSL paths, an unavailable provider or unsupported algorithms stop the walkthrough. A listed algorithm alone cannot establish device compatibility. PowerFlow leaves PATH and the SSH client installation alone.

**Test existing** lists plain security-key public files by filename, type and SHA256 fingerprint. Select one or specify a matching pair relative to `~/.ssh`, including a subfolder. Check the fingerprint. OpenSSH can ask for the handle’s file passphrase. PowerFlow compares the public key derived from the handle with the selected public file, ignoring comments. A partial or mismatched pair needs review.

**Create** asks for a short label, such as `work-laptop`. Check both proposed paths. Existing files, links and unsafe names are refused. The walkthrough prefers `ed25519-sk` on supported firmware and offers `ecdsa-sk` when available. Review the selected algorithm, storage mode and paths before approving creation. Verification and touch stay enabled. Enter any optional file passphrase in OpenSSH. This is separate from your FIDO PIN.

- **This computer and my YubiKey** is the default. Keep a protected backup of `~/.ssh/work-laptop-sk`. Signing needs this private handle and the key. An empty stored-passkey list is normal.
- **Carry it on my YubiKey** creates a resident credential with a unique application identifier. It consumes a slot and lets another compatible computer retrieve a handle later. The walkthrough requires firmware 5.2.3 or newer and a configured PIN. See [Yubico’s SSH guide](https://developers.yubico.com/SSH/Securing_SSH_with_FIDO2.html).

Only the public file, such as `~/.ssh/work-laptop-sk.pub`, is for sharing. The optional [OpenSSH signing test](https://man.openbsd.org/ssh-keygen) uses a fresh random challenge, an isolated agent socket and only the selected public key as an allowed signer. Success requires both a signature and its verification on this computer. No server connection, key distribution, agent enrolment or SSH policy change occurs.

If you skip the test or it fails, keep both files. Run `yubi ssh` and choose **Test existing**. If creation stops after a touch, the key may already contain a credential. Inspect the reported private staging directory and any published files before trying again. PowerFlow never overwrites an existing pair or retries an uncertain enrolment.

## Forgotten PIN and reset

If you know the current PIN, use `yubi pin`. Otherwise start with `yubi reset --dry-run` and verify another way into each affected account.

> **This permanently erases the FIDO PIN and passkeys stored on this key. Existing FIDO2 and U2F sign-ins using this key will stop working, including hardware-backed SSH keys even if no SSH credentials appear in the stored list.** Make sure you have another way into every affected account. You will need to register the key again to use it with those accounts. If you know the current PIN, use `yubi pin` instead.

A preview cannot list every account or prove recovery access. The guided reset accepts only recognized ordinary USB models with a verifiable identity and the reviewed [ykman 5.9.2 reinsertion check](https://github.com/Yubico/yubikey-manager/blob/5.9.2/ykman/device.py). Unknown models, [Bio or shared PIN configurations](https://docs.yubico.com/hardware/yubikey/yk-tech-manual/yk5-bio-specifics.html), FIPS and blocked resets need model-specific guidance.

`yubi reset` keeps [Yubico’s own confirmation and physical instructions](https://github.com/Yubico/yubikey-manager/blob/5.9.2/ykman/_cli/fido.py#L210-L328). Reinsert the same key only when asked. Follow the touch or hold prompt. A new PIN is a separate choice after successful reset and fresh verification. If the outcome is uncertain, stop and check `yubi status`. A software rollback cannot recover erased credentials.

[Offline acceptance evidence and physical test limits](plan/v5.8.0/verification.md)
