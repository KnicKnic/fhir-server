[CmdletBinding()]
param(
    [string]$BaseUrl = $(if ($env:FHIR_BASE_URL) { $env:FHIR_BASE_URL } else { 'http://localhost:8080' }),
    [string]$SearchParameterCode = 'clinicalNote',
    [string]$SearchParameterUri = 'http://example.org/fhir/SearchParameter/observation-clinical-note-vector'
)

$ErrorActionPreference = 'Stop'

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$base = $BaseUrl.TrimEnd('/')

function Invoke-FhirPutJson {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][object]$Body
    )

    $json = $Body | ConvertTo-Json -Depth 20
    Invoke-RestMethod -Method Put -Uri "$base/$Path" -ContentType 'application/fhir+json' -Body $json
}

Write-Host "Checking FHIR API at $base/metadata"
Invoke-RestMethod -Method Get -Uri "$base/metadata" | Out-Null

Write-Host "Creating vector SearchParameter '$SearchParameterCode'"
Invoke-FhirPutJson -Path 'SearchParameter/observation-clinical-note-vector' -Body @{
    resourceType = 'SearchParameter'
    id = 'observation-clinical-note-vector'
    url = $SearchParameterUri
    name = 'ObservationClinicalNoteVector'
    status = 'active'
    description = 'Clinical note vector search parameter for external-vectorization smoke tests.'
    code = $SearchParameterCode
    base = @('Observation')
    type = 'string'
    expression = 'Observation.note.text'
} | Out-Null

Write-Host 'Creating Patient/123 and Patient/456'
Invoke-FhirPutJson -Path 'Patient/123' -Body @{
    resourceType = 'Patient'
    id = '123'
    name = @(@{ family = 'Vector'; given = @('Near') })
} | Out-Null

Invoke-FhirPutJson -Path 'Patient/456' -Body @{
    resourceType = 'Patient'
    id = '456'
    name = @(@{ family = 'Vector'; given = @('Far') })
} | Out-Null

Write-Host 'Creating Observation resources with subject filters'
Invoke-FhirPutJson -Path 'Observation/obs-vector-near' -Body @{
    resourceType = 'Observation'
    id = 'obs-vector-near'
    status = 'final'
    code = @{ text = 'clinical note vector smoke test' }
    subject = @{ reference = 'Patient/123' }
    note = @(@{ text = 'Patient short of breath at rest.' })
} | Out-Null

Invoke-FhirPutJson -Path 'Observation/obs-vector-far' -Body @{
    resourceType = 'Observation'
    id = 'obs-vector-far'
    status = 'final'
    code = @{ text = 'clinical note vector smoke test' }
    subject = @{ reference = 'Patient/456' }
    note = @(@{ text = 'Patient reports ankle soreness.' })
} | Out-Null

Write-Host 'Applying vector schema and loading vector rows into the FHIR database'
& (Join-Path $scriptRoot 'invoke-vector-sql-file.ps1') -Database FHIR -SqlFile /work/migrations/114.diff.sql
& (Join-Path $scriptRoot 'invoke-vector-sql-file.ps1') -Database FHIR -SqlFile 03-load-fhir-vector-data.sql

Write-Host 'FHIR vector test data setup completed.'