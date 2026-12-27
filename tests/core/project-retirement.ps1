# Old receipts must still be readable. Only the shipped generator is retired.
Assert-Core (!(Test-Path "$repo/components/projects/create-next.ps1")) 'generator absent from package'
Assert-Core (Test-Path "$repo/components/navigation/projects.ps1") 'navigation preserved'
Assert-Core ((Get-Content "$repo/components/git/reset.ps1" -Raw) -match 'function git-next ') 'existing project maintenance preserved'
$profileText=Get-Content "$repo/Microsoft.PowerShell_profile.ps1" -Raw
Assert-Core ($profileText -notmatch '(?m)^\s*"components\\projects\\') 'no generator import'
Assert-Core ((Get-Content "$repo/platform/common/legacy-installation.json" -Raw).Contains('projects/create-next.ps1')) 'legacy ownership retained'
