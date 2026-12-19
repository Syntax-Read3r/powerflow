# Guest SSH is a separate typed execution channel from the Proxmox management transport.
. (Join-Path $PSScriptRoot '../../common/guest-ssh.ps1')
function Get-PmxGuestSshTrust { param([string]$Alias) Get-PmxGuestSshTrustCore -Alias $Alias }
function Invoke-PmxGuestSsh {
    param([string]$Alias, $Server, [string]$Trust, [string]$Operation, [string]$Operand, [int]$Lines = 50, [string]$Uuid, $Plan, [switch]$Apply, [switch]$AllowPrompt)
    Invoke-PmxGuestSshCore @PSBoundParameters
}
function Save-PmxGuestLinksAtomic { param([string]$Expected, [string]$Content) Save-PmxGuestLinksAtomicCore @PSBoundParameters }
