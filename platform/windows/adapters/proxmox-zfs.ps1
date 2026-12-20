# ZFS mirror operations are local to the Proxmox host. Never relay via SSH.
function Stop-PmxZfsUnsupported {
    throw 'ZFS mirror inspection and planning require local PowerShell on a Proxmox node. Connect with srv first.'
}

function Get-ProxmoxZfsContext { Stop-PmxZfsUnsupported }
function Test-ProxmoxZfsApplyEnabled { return $false }
function Invoke-ProxmoxZfsAdd { param([string[]]$Tokens) Stop-PmxZfsUnsupported }
function Sync-ProxmoxZfsDevices { Stop-PmxZfsUnsupported }
function Invoke-ProxmoxZfsPreview { param([string[]]$Tokens) Stop-PmxZfsUnsupported }
function Get-ProxmoxZfsSnapshot { param([string]$Pool) Stop-PmxZfsUnsupported }
function Get-ProxmoxZfsCandidates { param($Snapshot) Stop-PmxZfsUnsupported }
function Save-ProxmoxZfsPlan { param($Plan) Stop-PmxZfsUnsupported }
function Read-ProxmoxZfsPlan { param([string]$Id) Stop-PmxZfsUnsupported }
function Write-ProxmoxZfsEvent { param([string]$Id,[string]$Outcome) Stop-PmxZfsUnsupported }
function Enter-ProxmoxZfsLocks { param($Plan) Stop-PmxZfsUnsupported }
function Exit-ProxmoxZfsLocks { param($Lock) Stop-PmxZfsUnsupported }
