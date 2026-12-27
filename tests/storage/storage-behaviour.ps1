$ErrorActionPreference = 'Stop'

function Assert-True([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw "FAIL: $Message" }
}
function Assert-Equal($Expected, $Actual, [string]$Message) {
    if ("$Expected" -cne "$Actual") { throw "FAIL: $Message`n  expected: $Expected`n  actual:   $Actual" }
}

$root = (Resolve-Path (Join-Path $PSScriptRoot '..' '..')).Path
$componentPath = Join-Path $root 'components/system/storage.ps1'
$assertions = 0

$script:Registered = @()
function Register-PFCommand {
    param([string]$Name, [string]$Synopsis, [string]$Section, [string]$Example,
          [string[]]$Aliases, [string]$Platform)
    $script:Registered += [pscustomobject]@{ Name = $Name; Section = $Section
        Synopsis = $Synopsis; Example = $Example }
}
$script:PowerFlowOS = 'windows'

. (Join-Path $root 'platform/windows/adapters/apps.ps1')
# educate.ps1 is SOURCED, not stubbed. storage.ps1 registers --educate topics at load time,
# and the profile loads educate.ps1 before it — so stubbing Register-PFEducation here would
# let a broken topic (a missing Term, a malformed Lines array) pass a test that the real
# runtime would reject. Sourcing it also lets the assertions below read the registry back.
. (Join-Path $root 'components/shared/educate.ps1')
. (Join-Path $root 'components/shared/volumes.ps1')
. "$root/components/shared/terminal.ps1"
. $componentPath

# ---------------------------------------------------------------------------------
# Size formatting. The unit has to shift, because a storage table is read by eye and
# "1,863.0 GiB" is measurably worse than "1.8 TiB" for the one judgement being made.
# ---------------------------------------------------------------------------------
Assert-Equal '1.8 TiB' (Format-StorageSize 2000000000000) 'terabyte-scale should render as TB'
Assert-Equal '85.1 GiB' (Format-StorageSize 91400000000)  'gigabyte-scale should render as GB'
Assert-Equal '512 MiB'  (Format-StorageSize 536870912)    'megabyte-scale should render as MB'
Assert-Equal '4 KiB'    (Format-StorageSize 4096)         'kilobyte-scale should render as KB'
Assert-Equal '512 B'   (Format-StorageSize 512)          'byte-scale should render as B'
Assert-Equal '0 B'     (Format-StorageSize 0)            'zero should render, not blank'
$assertions += 6

# The unit boundaries are exact, which is where an off-by-one would hide.
Assert-Equal '1.0 TiB' (Format-StorageSize 1TB) 'exactly 1TB should be TB, not 1024 GiB'
Assert-Equal '1.0 GiB' (Format-StorageSize 1GB) 'exactly 1GB should be GB, not 1024 MiB'
Assert-True ((Format-StorageSize (1GB - 1)) -like '*MiB') 'one byte under 1GB should still be MB'
$assertions += 3

# ---------------------------------------------------------------------------------
# The bar. Fixed width regardless of input, including out-of-range values — a bar that
# grows past its column would break the table the way the dkr status column did.
# ---------------------------------------------------------------------------------
foreach ($fraction in @(0, 0.001, 0.5, 0.999, 1, 1.5, -0.2)) {
    $bar = Format-StorageBar -UsedFraction $fraction
    Assert-Equal 18 $bar.Length "the bar must be exactly 18 wide for fraction $fraction"
    $assertions++
}
Assert-Equal ('.' * 18) (Format-StorageBar -UsedFraction 0) 'an empty volume should show an empty bar'
Assert-Equal ('#' * 18) (Format-StorageBar -UsedFraction 1) 'a full volume should show a full bar'
$assertions += 2

# ---------------------------------------------------------------------------------
# Headroom colouring. A percentage alone is the wrong signal: 10% of a 4 TiB disk is
# 400 GiB and fine, while 10% of a 128 GiB SSD is trouble. BOTH a ratio and an absolute
# floor must be crossed before it warns.
# ---------------------------------------------------------------------------------
Assert-Equal 'Red' (Get-StorageColour -UsedFraction 0.96 -FreeBytes 5GB) `
    'nearly full with almost no headroom should be red'
Assert-Equal 'Green' (Get-StorageColour -UsedFraction 0.93 -FreeBytes 400GB) `
    '93% of a very large disk still has 400GB of headroom and must NOT alarm'
Assert-Equal 'Green' (Get-StorageColour -UsedFraction 0.20 -FreeBytes 10GB) `
    'a small but mostly empty volume is not a problem'
Assert-Equal 'Yellow' (Get-StorageColour -UsedFraction 0.87 -FreeBytes 30GB) `
    'getting tight on both measures should warn'
$assertions += 4

# ---------------------------------------------------------------------------------
# `storage` must NOT have a param() block. With one, PowerShell binds -a as a parameter
# NAME, and its PREFIX matching makes a single-letter switch ambiguous with every longer
# parameter sharing that letter — which is precisely why the volume is positional.
# ---------------------------------------------------------------------------------
$componentText = Get-Content -LiteralPath $componentPath -Raw
$storageBody = [regex]::Match($componentText, '(?ms)^function storage \{.*?^\}').Value
Assert-True ($storageBody.Length -gt 0) 'could not locate the storage function body'
Assert-True ($storageBody -notmatch '(?m)^\s*param\s*\(') 'storage must hand-parse $args, not declare param()'
$assertions += 2

# The volume must never be reachable as a flag — that is the decision this command exists
# to embody, and a later edit adding -D would silently undo it.
Assert-True ($componentText -notmatch "'-[A-Za-z]:'") 'a drive letter must not appear as a flag literal'
Assert-True ($storageBody -notmatch "\-in @\('-[c-fC-F]'") 'drive letters must not be parsed as flags'
$assertions += 2

# ---------------------------------------------------------------------------------
# Architecture — a component may not reach an OS API or a native binary directly.
# ---------------------------------------------------------------------------------
$code = @($componentText -split "`n" | Where-Object { $_ -notmatch '^\s*#' }) -join "`n"
Assert-True ($code -notmatch '\$env:(TEMP|USERPROFILE|LOCALAPPDATA|APPDATA|SystemRoot|SystemDrive)') `
    'the component must not read environment variables directly - that is the adapter''s job'
Assert-True ($code -notmatch 'Get-Volume|Get-PSDrive|Get-CimInstance|DriveInfo') `
    'the component must not enumerate volumes itself - it must call Get-StorageVolume'
# Branching on the OS is the same violation in a subtler form: it means the component holds
# platform knowledge even when it only uses it to print a string.
Assert-True ($code -notmatch '\$script:PowerFlowOS') `
    'the component must not branch on the OS - ask the adapter (Get-StorageNativeCommand)'
Assert-True ($code -notmatch '&\s*findmnt|&\s*df\b|&\s*lsblk|&\s*docker\b') `
    'the component must not invoke a native binary'
$assertions += 3

# ---------------------------------------------------------------------------------
# Automatic variables as locals — the bug class this repo has hit five or more times.
# ---------------------------------------------------------------------------------
foreach ($file in @($componentPath,
                    (Join-Path $root 'platform/windows/adapters/apps.ps1'),
                    (Join-Path $root 'platform/linux/adapters/apps.ps1'))) {
    $text = Get-Content -LiteralPath $file -Raw
    foreach ($auto in @('args', 'input', 'matches', 'PSItem', 'this')) {
        Assert-True ($text -notmatch "(?m)^\s*\`$$auto\s*=") `
            "$(Split-Path $file -Leaf) assigns to the automatic variable `$$auto"
        $assertions++
    }
}

# ---------------------------------------------------------------------------------
# The verbs must not collide with volume resolution, and vice versa. `storage apps` has to
# reach the verb even on a machine where some volume is labelled "apps".
# ---------------------------------------------------------------------------------
Assert-True ($storageBody -match "switch \(\`$verb\.ToLowerInvariant\(\)\)") `
    'verbs should be dispatched before falling through to volume resolution'
$verbSwitchIndex = $storageBody.IndexOf('switch ($verb.ToLowerInvariant())')
$resolveIndex    = $storageBody.IndexOf('Resolve-StorageVolume')
Assert-True ($verbSwitchIndex -ge 0 -and $resolveIndex -gt $verbSwitchIndex) `
    'volume resolution must come AFTER verb dispatch, or a verb could be eaten as a volume name'
$assertions += 2

# It must delegate rather than reimplement: two size-band browsers would drift apart.
Assert-True ($code -match 'installed-apps') 'storage apps should delegate to installed-apps'
Assert-True ($code -match 'disk-big') 'storage big should delegate to disk-big'
$assertions += 2

# ---------------------------------------------------------------------------------
# Help registration — CI fails the release on an unregistered kebab-named command.
# ---------------------------------------------------------------------------------
foreach ($expected in @('storage', 'storage apps', 'storage big', 'storage docker')) {
    $entry = $script:Registered | Where-Object { $_.Name -eq $expected }
    Assert-True ($null -ne $entry) "'$expected' is not registered for pwsh-h"
    Assert-Equal '🗄️ DISK RECLAIM' $entry.Section "'$expected' is in the wrong help section"
    Assert-True ([bool]$entry.Synopsis) "'$expected' has no synopsis"
    $assertions += 3
}

# The bootloader must load it, and AFTER apps.ps1 whose commands it delegates to.
$profileText = Get-Content -LiteralPath (Join-Path $root 'Microsoft.PowerShell_profile.ps1') -Raw
$appsAt    = $profileText.IndexOf('components\system\apps.ps1')
$storageAt = $profileText.IndexOf('components\system\storage.ps1')
Assert-True ($storageAt -gt 0) 'storage.ps1 is not loaded by the bootloader'
Assert-True ($appsAt -gt 0 -and $storageAt -gt $appsAt) `
    'storage.ps1 must load AFTER system/apps.ps1 - it delegates to installed-apps and disk-big'
$assertions += 2

# ---------------------------------------------------------------------------------
# PF-FEAT-006 — `storage report`, the grouped view
# ---------------------------------------------------------------------------------
# It replaces five commands (lsblk, fdisk, swapon, free, cat /etc/fstab), one of which
# wanted a password. The contract that makes that a real replacement rather than a
# convenience wrapper: it composes ADAPTER calls, so both platforms render the same view
# and no external binary has to be installed.
$component = Get-Content -LiteralPath $componentPath -Raw
$tokens = $null
$null = [System.Management.Automation.Language.Parser]::ParseFile($componentPath, [ref]$tokens, [ref]$null)
$code = (($tokens | Where-Object { $_.Kind -ne 'Comment' } | ForEach-Object { $_.Text }) -join ' ')

Assert-True ($component -match '(?m)^function Show-StorageReport') 'storage report needs a view function'
Assert-True (@($script:Registered | Where-Object { $_.Name -eq 'storage report' }).Count -eq 1) `
    'storage report must be registered for pwsh-h'
$assertions += 2

# It must go through the adapters, never shell out. A component that runs `free` or `lsblk`
# itself has broken the platform boundary AND made the view depend on procps being present.
foreach ($call in @('Get-StorageMemory', 'Get-StorageLayout', 'Get-StorageVolume')) {
    Assert-True ($code -match $call) "Show-StorageReport should compose $call"
    $assertions++
}
foreach ($native in @('free -h', 'swapon --show', 'fdisk -l', '/proc/meminfo')) {
    Assert-True ($code -notmatch [regex]::Escape($native)) `
        "the component must not invoke '$native' itself - that is the adapter's job"
    $assertions++
}

# ---------------------------------------------------------------------------------
# PF-FEAT-007 — --educate
# ---------------------------------------------------------------------------------
# The flag is stripped BEFORE the verb switch. storage hand-parses its arguments, so an
# unrecognised token falls through and is reported as "no volume or command matching
# '--educate'" — the unbindable-token failure the flag convention exists to prevent.
Assert-True ($code -match 'Split-PFEducateFlag') '--educate must be split out before parsing'
# Whitespace-tolerant: $code is rebuilt by joining tokens with a space, so
# `switch ($verb.ToLowerInvariant())` comes back as `switch ( $verb . ToLowerInvariant ( ) )`
# and an exact-spacing IndexOf silently finds nothing — reporting a position failure that is
# really a harness artefact.
$splitAt = $code.IndexOf('Split-PFEducateFlag')
$switchAt = [regex]::Match($code, 'switch\s*\(\s*\$verb').Index
Assert-True ($splitAt -ge 0 -and $splitAt -lt $switchAt) `
    '--educate must be stripped BEFORE the verb switch, or it reads as a volume name'
$assertions += 2

# Every topic the component asks to print must exist, or --educate silently does nothing.
$printed = @([regex]::Matches($code, "Write-PFEducation -Topic '([^']+)'") | ForEach-Object { $_.Groups[1].Value })
Assert-True ($printed.Count -ge 2) 'at least the overview and report views should teach'
foreach ($topic in $printed) {
    Assert-True (Test-PFEducationTopic -Topic $topic) "the topic '$topic' is printed but never registered"
    $assertions++
}
$assertions++

# The lesson's shape is the contract: an analogy gives the reader somewhere to put the facts,
# and each line decodes something actually on screen. A topic that drifts into general theory
# has become documentation, which belongs in `lesson`.
foreach ($topic in (Get-PFEducationTopics)) {
    $entry = $script:PF_Education[$topic]
    Assert-True ([bool]$entry.Analogy) "topic '$topic' should open with an analogy"
    Assert-True (@($entry.Lines).Count -ge 3) "topic '$topic' should decode at least three things"
    foreach ($line in $entry.Lines) {
        Assert-True ([bool]$line.Term) "every line in '$topic' needs a Term"
        Assert-True ([bool]$line.Means) "every line in '$topic' needs a Means"
        Assert-True ($line.Means.Trim().EndsWith('.')) `
            "'$($line.Term)' in '$topic' should be one sentence ending in a full stop"
        Assert-True ($line.Means.Length -le 130) `
            "'$($line.Term)' in '$topic' is $($line.Means.Length) chars - keep it scannable"
        $assertions += 4
    }
    $assertions += 2
}

$storageFixture = Join-Path ([IO.Path]::GetTempPath()) ('powerflow-storage-' + [guid]::NewGuid())
$fixtureLibrary = Join-Path $storageFixture 'Library [test]'
$fixtureChild = Join-Path $fixtureLibrary 'Large Game'
try {
    [IO.Directory]::CreateDirectory($fixtureChild) | Out-Null
    [IO.File]::WriteAllBytes((Join-Path $fixtureChild 'nested.bin'), [byte[]]::new(4096))
    [IO.File]::WriteAllBytes((Join-Path $fixtureLibrary 'small.bin'), [byte[]]::new(512))

    $script:measured=0
    $measureReal=(Get-Command Measure-FolderSize).ScriptBlock
    function Measure-FolderSize($Path,[switch]$Detailed,$Boundary) { $script:measured++; & $measureReal -Path $Path -Detailed:$Detailed -Boundary $Boundary }
    Push-Location -LiteralPath $storageFixture
    try { $folderTable = (storage './Library [test]' --show-native 6>&1) -join "`n" }
    finally { Pop-Location }
    Assert-True ($folderTable -match 'Measured total: 4 KiB' -and
        $folderTable -match '(?s)4 KiB\s+\S+\s+dir\s+Large Game.*512 B\s+\S+\s+file small\.bin') `
        'folder target should size and sort immediate children, including nested bytes in their parent row'
    Assert-True ($script:measured -eq 1) 'Size each directory once'
    Assert-True ($folderTable -notmatch '\bnested\.bin\b') 'nested files must not get a separate row'
    $drilled = (storage $fixtureChild 6>&1) -join "`n"
    Assert-True ($drilled -match 'file nested\.bin') 'an absolute child path should drill into that folder'
    $fileTarget = (storage (Join-Path $fixtureLibrary 'small.bin') 6>&1) -join "`n"
    Assert-True ($fileTarget -match 'No volume, folder or command') 'file targets should be rejected'
    & {
        function Get-StorageVolume { [pscustomobject]@{ Name='D:'; Root=$storageFixture; Label='Sample'; SizeBytes=10MB; FreeBytes=1MB } }
        $null=[IO.Directory]::CreateDirectory((Join-Path $storageFixture 'Outside'))
        $script:measured=0
        $inside=(storage d 'Library [test]' 6>&1) -join ' '
        Assert-True ($inside -match 'Large Game' -and $inside -notmatch 'Outside' -and $inside -match 'Next' -and $inside -match 'Up' -and $script:measured -eq 1) 'volume relative selection measured only requested directory'
        $script:measured=0
        foreach ($bad in 'missing','../Outside','/absolute','C:\outside','Library [test]/small.bin','') {
            $null=storage d $bad 6>&1
        }
        $null=storage d too many 6>&1
        Assert-True ($script:measured -eq 0) 'invalid folder never measures the root'
        $null=[IO.Directory]::CreateDirectory((Join-Path $storageFixture 'apps'))
        foreach ($i in 1..21) { [IO.File]::WriteAllBytes((Join-Path $storageFixture "apps/file-$i"),[byte[]]::new(1024)) }
        $top=(storage Sample apps 6>&1) -join ' '
        Assert-True ($top -match '21 KiB' -and $top -match '1 omitted' -and [regex]::Matches($top,'file-\d+').Count -eq 20) 'all items in denominator before top 20'
    }
    & {
        $platform=if ($IsWindows) { 'windows' } else { 'linux' }
        . "$root/platform/$platform/adapters/apps.ps1"
        $bounds=Get-StorageBoundary
        $name="O'Brien [data] O$([char]0x2019)Neil"
        $deep=Join-Path $fixtureChild "$name/fourth"
        [void][IO.Directory]::CreateDirectory($deep)
        [IO.File]::WriteAllBytes("$deep/.hidden",[byte[]]::new(8))
        $relative="Library [test]/Large Game/$name/fourth"
        $path=if ($IsWindows) { $relative.ToUpperInvariant().Replace('/','\') } else { $relative }
        $resolved=Resolve-PFStorageDirectory $storageFixture "$path/" $bounds
        Assert-True ($resolved.Relative -ceq $relative -and $resolved.Path -ceq $deep) 'actual spelling across four levels'
        $full=Measure-FolderSize $fixtureChild -Boundary $bounds -Detailed
        Assert-True ($full.Bytes -eq 4104 -and $full.Complete) 'logical bytes including hidden entries'
        function Get-PFTerminalCapabilities { @{Width=40;Color=$false;Unicode=$false} }
        $view=(Show-StorageChildren -Root $fixtureChild -Selector 'sample disk' -Relative 'Library [test]/Large Game' -Boundary $bounds 6>&1) -join "`n"
        foreach ($label in 'Next','Up') {
            $line=($view -split "`n" | Where-Object { $_.TrimStart().StartsWith($label) }).Trim().Substring($label.Length).Trim()
            $parsed=[Management.Automation.Language.Parser]::ParseInput($line,[ref]$null,[ref]$null)
            $words=$parsed.EndBlock.Statements[0].PipelineElements[0].CommandElements
            $wanted=if ($label -eq 'Next') { "Library [test]/Large Game/$name" } else { 'Library [test]' }
            Assert-True ($words.Count -eq 3 -and $words[0].Value -ceq 'storage' -and $words[1].Value -ceq 'sample disk' -and $words[2].Value -ceq $wanted) "literal hint $label"
            $folder=Resolve-PFStorageDirectory $storageFixture $words[2].Value $bounds
            $expected=if ($label -eq 'Next') { Split-Path -LiteralPath $deep } else { $fixtureLibrary }
            Assert-True ($folder.Path -ceq $expected) "copied $label reaches the same folder"
        }
        function Get-StorageVolume { [pscustomobject]@{ Name=$storageFixture; Root=$storageFixture; Label='sample disk'; SizeBytes=10MB; FreeBytes=1MB } }
        $preview=(storage 'sample disk' $relative --educate --show-native 6>&1) -join "`n"
        $native=Get-StorageNativeCommand -Operation measure -Root $deep
        Assert-True ($preview.Contains($native) -and $preview -match 'Partial\s+totals' -and $preview -match '\.hidden') 'narrow native command preserves the full path beside education'
        if ($IsWindows) {
            $parseErrors=$null
            $cmd=[Management.Automation.Language.Parser]::ParseInput($native,[ref]$null,[ref]$parseErrors)
            Assert-True (!$parseErrors -and $cmd.EndBlock.Statements[0].PipelineElements[0].CommandElements[2].Value -ceq $deep) 'Windows native literal path'
        } else {
            Assert-True ($native.Contains($deep.Replace("'","'\''"))) 'Linux native shell quoting'
        }
        function Get-PFTerminalCapabilities { @{Width=120;Color=$false;Unicode=$true} }
        $wide=(storage 'sample disk' $relative --show-native 6>&1) -join "`n"
        Assert-True ($wide.Contains($native) -and $wide -match '8 B' -and $wide -notmatch 'Partial\s+totals') 'wide storage output with native and without education'
        & {
            function Get-StorageVolume { throw 'help should not probe volumes' }
            function Get-StorageBoundary { throw 'help should not scan mounts' }
            $help=(storage --help 6>&1) -join ' '
            Assert-True ($help -match 'relative-folder') 'storage help does not require a volume'
        }
        & {
            function Get-StorageVolume {
                foreach ($disk in 'one','two') { [pscustomobject]@{ Name=$disk; Label='shared'; Root=$storageFixture } }
            }
            function Measure-FolderSize { throw 'Ambiguous selection measured a directory' }
            $warning=(storage shared 'Library [test]' 6>&1) -join ' '
            Assert-True ($warning -match 'unique volume') 'ambiguous label does not scan'
        }
        $control=[IO.Directory]::CreateDirectory((Join-Path $storageFixture "ambiguous$([char]0x2028)line"))
        $suppressed=(Show-StorageChildren -Root $control.FullName -ShowNative -Boundary $bounds 6>&1) -join ' '
        Assert-True ($suppressed -match 'Native preview hidden' -and $suppressed -notmatch 'Next|Up|Get-ChildItem|du -shx') 'suppress unsafe pasted paths'
        if ($IsLinux) {
            $refused=$false
            try { $null=Resolve-PFStorageDirectory $storageFixture $relative.ToUpperInvariant() $bounds } catch { $refused=$true }
            Assert-True $refused 'Linux path case'
            [void][IO.Directory]::CreateSymbolicLink("$deep/cycle",$fixtureChild)
            $partial=Measure-FolderSize $fixtureChild -Boundary $bounds -Detailed
            Assert-True (!$partial.Complete -and $partial.Skipped -eq 1 -and $partial.Bytes -eq 4104) 'skip a real symlink cycle'
        }
        if ($IsWindows) {
            $link=Join-Path $storageFixture 'redirect'
            $junction=New-Item -ItemType Junction -Path $link -Target (Join-Path $storageFixture 'Outside') -ErrorAction Stop
            try {
                $refused=$false
                try { $null=Resolve-PFStorageDirectory $storageFixture 'redirect' $bounds } catch { $refused=$true }
                Assert-True $refused 'junction target refused before measuring'
                $partial=Measure-FolderSize $storageFixture -Boundary $bounds -Detailed
                Assert-True (!$partial.Complete -and $partial.Skipped -eq 1) 'skip a real Windows junction'
            } finally {
                if ($junction.LinkType -eq 'Junction') { Remove-Item -LiteralPath $link -Force }
            }
        }
        $gone=[IO.Directory]::CreateDirectory((Join-Path $fixtureChild 'gone'))
        $gone.Delete()
        $missing=Measure-FolderSize $gone.FullName -Boundary $bounds -Detailed
        Assert-True (!$missing.Complete -and $missing.Skipped -eq 1 -and !$missing.Bytes) 'a vanished folder is not reported as empty'
        [void]$bounds.Mounts.Add($deep)
        $partial=Measure-FolderSize $fixtureChild -Boundary $bounds -Detailed
        Assert-True (!$partial.Complete -and $partial.Bytes -eq 4096) 'nested mount excluded'
        $refused=$false
        try { $null=Resolve-PFStorageDirectory $storageFixture $relative $bounds } catch { $refused=$true }
        Assert-True $refused 'mount crossing refused before measuring'
    }
    $assertions += 22
    if ($IsWindows -or $IsLinux) { $assertions+=2 }
}
finally { if ([IO.Directory]::Exists($storageFixture)) { [IO.Directory]::Delete($storageFixture, $true) } }

Write-Host "  storage behaviour: $assertions assertions passed" -ForegroundColor Green

& {
    function Get-PFTerminalCapabilities { @{Width=40;Color=$false;Unicode=$false} }
    foreach ($free in $null,-1,9GB,'bad') {
        function Get-StorageVolume { @{Name='partial';SizeBytes=8GB;FreeBytes=$free} }
        $partial=(Show-StorageOverview 6>&1) -join ' '
        Assert-True ($partial -match 'Unknown used' -and $partial -notmatch '100.0%|###') 'Missing or conflicting free space'
    }
    function Get-StorageVolume { @{Name=('mount-'+'a'*46+'-tail');SizeBytes=8GB;FreeBytes=2GB} }
    function Get-StorageMemory { @{Supported=$true;TotalBytes=4GB;SwapLabel='swap';CacheBytes=1GB} }
    function Get-StorageLayout { @{Supported=$false;Reason='not supported'} }
    function Get-StorageNativeCommand { '$(throw "must not execute")' }
    $report=@(Show-StorageReport -ShowNative 6>&1)
    foreach ($item in $report) { Assert-True ((Get-PFCells "$item") -le 40) "Storage width [$item]" }
    $text=$report -join ' '
    Assert-True ($text -match '-tail' -and $text -match 'Unknown available' -and $text -match 'must not execute') 'Storage view retained identity and inert preview'
    function Get-HomePath { $storageFixture }
    . "$root/components/system/health.ps1"
    $lines=@(Write-HealthRow 'Disk' "test`e[31m model`nname" 'check device' 'pc-whoami' 6>&1)
    Assert-True (($lines -join ' ') -notmatch '\x1b|\n' -and ($lines -join ' ') -match 'check device.*pc-whoami') 'Health warning, hint and sanitised display'
}
