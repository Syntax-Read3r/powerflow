. "$repo/components/projects/create-next.ps1"
$script:DB_PASSWORD='SENTINEL-$(example)"$'
$script:DB_USERNAME='SENTINEL-username'
$root=[IO.Directory]::CreateTempSubdirectory('pf-generator-').FullName
Push-Location -LiteralPath $root
try {
    # A simulated cancellation must not become the runner's process status.
    $beforeCancel=$global:LASTEXITCODE
    try {
        & {
            function node { $global:LASTEXITCODE=0; 'v20.0.0' }
            function npm { throw 'Unexpected npm' }
            function npx { throw 'Unexpected npx' }
            function fzf { $global:LASTEXITCODE=130 }
            Assert-Core (((create-next 6>&1) -join ' ') -match 'cancelled') 'cancelled creation before npx'
            function fzf { $global:LASTEXITCODE=0; 'test-project' }
            function npx { $global:LASTEXITCODE=0 }
            Assert-Core (((create-next 6>&1) -join ' ') -match 'incomplete.*package.json') 'generator returned no project'
            $null=New-Item -ItemType Directory -Path 'test-project'
            function npx { throw 'Attempted overwrite' }
            Assert-Core (((create-next 6>&1) -join ' ') -match 'already exists') 'existing project retained'
        }
    } finally { $global:LASTEXITCODE=$beforeCancel }
    $out=(Write-PFProjectTemplates 'demo-app' *>&1) -join ' '
    Assert-Core ($out -notmatch 'SENTINEL') 'no credential in diagnostics'
    foreach ($entry in (Get-PFProjectTemplates 'demo-app').Keys) {
        $text=Get-Content -Raw -LiteralPath $entry
        Assert-Core ($text -notmatch 'SENTINEL|postgresql://|(?m)^NEXTAUTH_SECRET=.+\S') 'no literal credentials'
        if ($entry -like 'docker-compose*') {
            Assert-Core ($text.Contains('POSTGRES_PASSWORD:?') -and $text.Contains('.env.docker')) 'Compose secret reference'
        }
        if ($entry -like '*.github*') {
            Assert-Core (!$text.Contains("`r") -and $text.Contains('Configure CI_$variable')) 'portable CI database validation'
            Assert-Core ($text.Contains('secrets.CI_POSTGRES_PASSWORD') -and $text.Contains('secrets.CI_DATABASE_URL') -and $text.Contains('demo-app:latest')) 'CI references'
        }
    }
    foreach ($path in '.gitignore','.dockerignore') {
        Assert-Core ((Get-Content $path) -contains '.env*') 'ignore project secrets'
    }
    if (Get-Command git -CommandType Application -ErrorAction Ignore) {
        git init --quiet
        foreach ($name in '.env.local','.env.docker') {
            git check-ignore -q -- $name
            Assert-Core ($LASTEXITCODE -eq 0) 'local environment ignored'
        }
        # Ask Git which environment files it can stage. A successful check
        # returns zero and the example must be the only visible file.
        $visible=@(git ls-files --others --exclude-standard -- '.env*')
        Assert-Core ($LASTEXITCODE -eq 0 -and $visible.Count -eq 1 -and $visible[0] -ceq '.env.example') 'example trackable'
    }
    Set-Content .env.local 'existing'
    $failed=$false
    try { Write-PFProjectTemplates 'demo-app' } catch { $failed=$true }
    Assert-Core ($failed -and (Get-Content .env.local) -eq 'existing') 'existing environment retained'
} finally {
    Pop-Location
    Remove-Item -LiteralPath $root -Recurse -Force
}
