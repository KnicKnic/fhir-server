[CmdletBinding()]
param(
    [string]$SaPassword = $(if ($env:SAPASSWORD) { $env:SAPASSWORD } else { 'Str0ng!Passw0rd2025' }),
    [string]$SqlPort = $(if ($env:SQL_PORT) { $env:SQL_PORT } else { '14335' }),
    [string]$SqlImage = $(if ($env:MSSQL_IMAGE) { $env:MSSQL_IMAGE } else { 'mcr.microsoft.com/mssql/server:2025-latest' }),
    [switch]$StartFhir,
    [switch]$KeepRunning
)

$ErrorActionPreference = 'Stop'

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$composeFile = Join-Path $scriptRoot 'docker-compose.yml'
$projectName = 'fhir-vector-search-test'

$env:SAPASSWORD = $SaPassword
$env:SQL_PORT = $SqlPort
$env:MSSQL_IMAGE = $SqlImage

$sqlCmd = 'SQLCMD=/opt/mssql-tools18/bin/sqlcmd; SQLCMD_OPTS="-C"; if [ ! -x "$SQLCMD" ]; then SQLCMD=/opt/mssql-tools/bin/sqlcmd; SQLCMD_OPTS=""; fi; "$SQLCMD" -S localhost -U sa -P "$MSSQL_SA_PASSWORD" $SQLCMD_OPTS'

docker info *> $null
if ($LASTEXITCODE -ne 0) {
    throw 'Docker is installed, but the Docker engine is not reachable. Start Docker Desktop with Linux containers enabled, then rerun this script.'
}

function Invoke-DockerCompose {
    param([Parameter(Mandatory = $true)][string[]]$Arguments)

    & docker compose -f $composeFile -p $projectName @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "docker compose $($Arguments -join ' ') failed with exit code $LASTEXITCODE."
    }
}

function Invoke-SqlFile {
    param(
        [Parameter(Mandatory = $true)][string]$Database,
        [Parameter(Mandatory = $true)][string]$Path
    )

    $command = "$sqlCmd -b -d $Database -i $Path"
    Invoke-DockerCompose @('exec', '-T', 'sql2025', 'bash', '-lc', $command)
}

function Wait-ForSql {
    $deadline = (Get-Date).AddMinutes(5)
    $command = "$sqlCmd -Q ""SELECT 1"""

    while ((Get-Date) -lt $deadline) {
        & docker compose -f $composeFile -p $projectName @('exec', '-T', 'sql2025', 'bash', '-lc', $command) *> $null
        if ($LASTEXITCODE -eq 0) {
            return
        }

        Start-Sleep -Seconds 5
    }

    throw 'SQL Server did not become ready within 5 minutes.'
}

Write-Host "Starting SQL Server vector smoke-test container: $SqlImage"
Invoke-DockerCompose @('up', '--detach', 'sql2025')
Wait-ForSql

Write-Host 'Preparing minimal FHIR-like SQL prerequisites...'
Invoke-SqlFile -Database master -Path /work/sql/00-prereq.sql

Write-Host 'Applying vector-search migration 114.diff.sql...'
Invoke-SqlFile -Database VectorSmoke -Path /work/migrations/114.diff.sql

Write-Host 'Loading vector sample data...'
Invoke-SqlFile -Database VectorSmoke -Path /work/sql/01-load-vector-data.sql

Write-Host 'Running vector sample query...'
Invoke-SqlFile -Database VectorSmoke -Path /work/sql/02-query-vector-data.sql

if ($StartFhir) {
    Write-Host 'Starting optional local FHIR API profile...'
    Invoke-DockerCompose @('--profile', 'fhir', 'up', '--detach', '--build', 'fhir-api')
    $fhirPort = if ($env:FHIR_PORT) { $env:FHIR_PORT } else { '8080' }
    Write-Host "FHIR metadata endpoint: http://localhost:$fhirPort/metadata"
}

if (-not $KeepRunning) {
    Write-Host 'Stopping Docker test environment...'
    Invoke-DockerCompose @('down', '-v')
}
else {
    Write-Host 'Docker test environment left running.'
    Write-Host "SQL Server: localhost,$SqlPort"
    Write-Host 'Stop it with: docker compose -f test/VectorSearchDocker/docker-compose.yml -p fhir-vector-search-test down -v'
}