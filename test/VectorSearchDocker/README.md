# Vector Search Docker Smoke Test

This folder contains an isolated Docker Compose smoke test for the SQL vector-search DB extension added in schema version 114.

The default path starts SQL Server 2025, creates a minimal FHIR-like schema, applies `src/Microsoft.Health.Fhir.SqlServer/Features/Schema/Migrations/114.diff.sql`, writes externally computed vector rows, and verifies nearest-neighbor ordering through `dbo.SearchVectorSearchParams`.

The sample data load and query SQL are split so they can also be run independently:

- `sql/01-load-vector-data.sql` inserts sample resources and externally computed vector rows.
- `sql/02-query-vector-data.sql` runs a nearest-neighbor query and validates ranking.

## Run

```powershell
./test/VectorSearchDocker/run-vector-search-docker-test.ps1
```

Useful options:

```powershell
./test/VectorSearchDocker/run-vector-search-docker-test.ps1 -KeepRunning
./test/VectorSearchDocker/run-vector-search-docker-test.ps1 -StartFhir -KeepRunning
```

After running with `-KeepRunning`, rerun the load/query pieces directly:

```powershell
./test/VectorSearchDocker/invoke-vector-sql-file.ps1 -SqlFile 01-load-vector-data.sql
./test/VectorSearchDocker/invoke-vector-sql-file.ps1 -SqlFile 02-query-vector-data.sql
```

VS Code tasks are also available:

- `vector-search-docker-test`
- `vector-search-load-data`
- `vector-search-query-data`
- `vector-search-fhir-query`
- `vector-search-fhir-setup-data`

Environment overrides:

```powershell
$env:MSSQL_IMAGE = 'mcr.microsoft.com/mssql/server:2025-latest'
$env:SAPASSWORD = 'Str0ng!Passw0rd2025'
$env:SQL_PORT = '14335'
$env:FHIR_PORT = '8080'
```

The `fhir-api` service is behind the `fhir` compose profile because the vector smoke test only needs SQL Server 2025 vector support. Use `-StartFhir` when you also want the local R4 FHIR container running against the same SQL container.

## FHIR REST Query Shape

The FHIR-facing query shape is:

```http
GET /Observation?clinicalNote:similar=<url-encoded-json-vector>&_vectorModelId=1&subject=Patient/123&_count=20
```

The `:similar` value must be an externally computed embedding JSON array. The FHIR server does not turn `Patient short of breath` into a vector inline. Your external vectorizer should produce the vector first, then call FHIR with the vector payload.

For a quick local call against a running FHIR API, use:

```powershell
./test/VectorSearchDocker/invoke-fhir-similar-search.ps1 `
	-BaseUrl http://localhost:8080 `
	-ResourceType Observation `
	-SearchParameter clinicalNote `
	-EmbeddingModelId 1 `
	-Subject Patient/123 `
	-Count 20
```

You can pass a real external embedding explicitly:

```powershell
./test/VectorSearchDocker/invoke-fhir-similar-search.ps1 -VectorJson '[0.12,0.34,...]'
```

The FHIR API must have a `SearchParameter` named `clinicalNote` and callback-loaded vector rows for that search parameter/model before this query can return vector-ranked results.

To set up real FHIR resources and vector rows against a running FHIR API:

```powershell
./test/VectorSearchDocker/run-vector-search-docker-test.ps1 -StartFhir -KeepRunning
./test/VectorSearchDocker/setup-fhir-vector-data.ps1
./test/VectorSearchDocker/invoke-fhir-similar-search.ps1
```

That issues the equivalent of:

```http
GET /Observation?clinicalNote:similar=<json-vector>&_vectorModelId=1&subject=Patient/123&_count=20
```

## Stop

```powershell
docker compose -f test/VectorSearchDocker/docker-compose.yml -p fhir-vector-search-test down -v
```