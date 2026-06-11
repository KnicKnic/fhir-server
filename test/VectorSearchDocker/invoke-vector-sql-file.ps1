[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$SqlFile,

    [string]$Database = 'VectorSmoke'
)

$ErrorActionPreference = 'Stop'

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$composeFile = Join-Path $scriptRoot 'docker-compose.yml'
$projectName = 'fhir-vector-search-test'
$containerSqlFile = if ($SqlFile.StartsWith('/')) { $SqlFile } else { "/work/sql/$SqlFile" }
$sqlCmd = 'SQLCMD=/opt/mssql-tools18/bin/sqlcmd; SQLCMD_OPTS="-C"; if [ ! -x "$SQLCMD" ]; then SQLCMD=/opt/mssql-tools/bin/sqlcmd; SQLCMD_OPTS=""; fi; "$SQLCMD" -S localhost -U sa -P "$MSSQL_SA_PASSWORD" $SQLCMD_OPTS'

docker info *> $null
if ($LASTEXITCODE -ne 0) {
    throw 'Docker is installed, but the Docker engine is not reachable. Start Docker Desktop with Linux containers enabled, then rerun this script.'
}

& docker compose -f $composeFile -p $projectName @('ps', '--status', 'running', 'sql2025') *> $null
if ($LASTEXITCODE -ne 0) {
    throw 'The sql2025 container is not running. Start it with ./test/VectorSearchDocker/run-vector-search-docker-test.ps1 -KeepRunning first.'
}

$command = "$sqlCmd -b -d $Database -i $containerSqlFile"
& docker compose -f $composeFile -p $projectName @('exec', '-T', 'sql2025', 'bash', '-lc', $command)
if ($LASTEXITCODE -ne 0) {
    throw "sqlcmd failed with exit code $LASTEXITCODE for $containerSqlFile."
}