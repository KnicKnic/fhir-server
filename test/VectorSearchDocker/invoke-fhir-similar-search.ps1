[CmdletBinding()]
param(
    [string]$BaseUrl = $(if ($env:FHIR_BASE_URL) { $env:FHIR_BASE_URL } else { 'http://localhost:8080' }),
    [string]$ResourceType = 'Observation',
    [string]$SearchParameter = 'clinicalNote',
    [string]$SearchParameterUri = 'http://example.org/fhir/SearchParameter/observation-clinical-note-vector',
    [int]$EmbeddingModelId = 1,
    [string]$Subject = 'Patient/123',
    [int]$Count = 20,
    [string]$VectorJson
)

$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($VectorJson)) {
    $values = New-Object System.Collections.Generic.List[string]
    for ($i = 0; $i -lt 1536; $i++) {
        if ($i -eq 0) {
            $values.Add('1')
        }
        else {
            $values.Add('0')
        }
    }

    $VectorJson = '[' + ($values -join ',') + ']'
}

$queryParts = @(
    "$([System.Net.WebUtility]::UrlEncode("$SearchParameter`:similar"))=$([System.Net.WebUtility]::UrlEncode($VectorJson))",
    "_vectorModelId=$($EmbeddingModelId.ToString([System.Globalization.CultureInfo]::InvariantCulture))",
    "_vectorSearchParameterUri=$([System.Net.WebUtility]::UrlEncode($SearchParameterUri))",
    "subject=$([System.Net.WebUtility]::UrlEncode($Subject))",
    "_count=$($Count.ToString([System.Globalization.CultureInfo]::InvariantCulture))"
)

$uri = "$($BaseUrl.TrimEnd('/'))/$ResourceType`?$($queryParts -join '&')"
Write-Host "GET $uri"

Invoke-RestMethod -Method Get -Uri $uri