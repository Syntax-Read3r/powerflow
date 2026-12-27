# One response drives both the human port explanation and the original JSON.
$ErrorActionPreference='Stop'
$repo=(Resolve-Path "$PSScriptRoot/../..").Path
function Register-PFCommand {}
. "$repo/components/shared/terminal.ps1"
. "$repo/platform/common/container.ps1"
. "$repo/components/containers/containers.ps1"
$script:probes=0
function Invoke-PFContainerEngine {
    $script:probes++
    $script:LASTEXITCODE=0
    '[{"Config":{"Image":"demo"},"State":{"Status":"running","ExitCode":0},"NetworkSettings":'+$map+'}]'
}
foreach ($name in 'docker','podman') {
    $engine=@{Name=$name;Binary=$name}
    $container=@{Name='demo'}
    foreach ($case in @(
        @('{"Ports":{"80/tcp":null,"90/tcp":[{"HostPort":"8080"}]}}','80/tcp \(unbound\)','8080 -> 90/tcp'),
        @('{"Ports":{}}','None reported',''),
        @('{}','Unknown','')
    )) {
        $map=$case[0]
        $before=$script:probes
        $text=(Show-ContainerInspect $engine $container 6>&1) -join ' '
        if ($text -notmatch $case[1] -or $text -notmatch $case[2] -or $text -match '0 · clean') { throw "Port display $text" }
        $raw=Show-ContainerInspect $engine $container -Json 6>&1
        if ($raw -match 'PowerFlow|PortDisplay|unbound|Unknown' -or (($raw | ConvertFrom-Json).Ports -join ',') -cne $case[2]) { throw 'JSON port contract changed' }
        if ($script:probes -ne $before+2) { throw 'Extra inspect probe' }
    }
}
Write-Host 'Container inspect ports, JSON and call counts passed.'
