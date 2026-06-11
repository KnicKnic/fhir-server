SET NOCOUNT ON;

DECLARE @searchParamUri VARCHAR(256) = 'http://example.org/fhir/SearchParameter/observation-clinical-note-vector';
DECLARE @model TABLE (EmbeddingModelId INT NOT NULL);
DECLARE @embeddingModelId INT;

IF NOT EXISTS (SELECT * FROM dbo.SearchParam WHERE Uri = @searchParamUri)
BEGIN
    THROW 50440, 'SearchParam row for clinicalNote was not found. Run setup-fhir-vector-data.ps1 after FHIR starts.', 1;
END

IF NOT EXISTS (
    SELECT *
    FROM dbo.ResourceType rt
    JOIN dbo.Resource r ON r.ResourceTypeId = rt.ResourceTypeId
    WHERE rt.Name = 'Observation'
      AND r.ResourceId IN ('obs-vector-near', 'obs-vector-far')
      AND r.IsHistory = 0
      AND r.IsDeleted = 0
)
BEGIN
    THROW 50441, 'Observation smoke-test resources were not found. Run setup-fhir-vector-data.ps1 after FHIR starts.', 1;
END

INSERT INTO @model
EXEC dbo.UpsertEmbeddingModel
    @ModelName = N'vector-smoke-test',
    @ModelVersion = N'2025-06-10',
    @Dimension = 1536,
    @DistanceMetric = 'cosine';

SELECT @embeddingModelId = EmbeddingModelId FROM @model;

DECLARE @i INT = 0;
DECLARE @nearEmbedding NVARCHAR(MAX) = N'[';
DECLARE @farEmbedding NVARCHAR(MAX) = N'[';

WHILE @i < 1536
BEGIN
    SET @nearEmbedding += CASE WHEN @i = 0 THEN N'' ELSE N',' END + CASE WHEN @i = 0 THEN N'1' ELSE N'0' END;
    SET @farEmbedding += CASE WHEN @i = 0 THEN N'' ELSE N',' END + CASE WHEN @i = 1 THEN N'1' ELSE N'0' END;
    SET @i += 1;
END

SET @nearEmbedding += N']';
SET @farEmbedding += N']';

DECLARE @vectors NVARCHAR(MAX) =
(
    SELECT *
    FROM (VALUES
        ('Observation', 'obs-vector-near', @searchParamUri, @embeddingModelId, CONVERT(SMALLINT, 0), @nearEmbedding, CONVERT(VARCHAR(64), '0000000000000000000000000000000000000000000000000000000000000101')),
        ('Observation', 'obs-vector-far', @searchParamUri, @embeddingModelId, CONVERT(SMALLINT, 0), @farEmbedding, CONVERT(VARCHAR(64), '0000000000000000000000000000000000000000000000000000000000000102'))
    ) v(ResourceType, ResourceId, SearchParamUri, EmbeddingModelId, ChunkOrdinal, Embedding, SourceTextHash)
    FOR JSON PATH
);

EXEC dbo.UpsertVectorSearchParams @Vectors = @vectors;

SELECT EmbeddingModelId = @embeddingModelId, LoadedVectorRows = COUNT(*)
FROM dbo.VectorSearchParam
WHERE EmbeddingModelId = @embeddingModelId;

PRINT 'FHIR database vector data load completed.';
GO