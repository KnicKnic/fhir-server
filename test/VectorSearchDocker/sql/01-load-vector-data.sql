SET NOCOUNT ON;

DECLARE @model TABLE (EmbeddingModelId INT NOT NULL);
DECLARE @embeddingModelId INT;

INSERT INTO @model
EXEC dbo.UpsertEmbeddingModel
    @ModelName = N'vector-smoke-test',
    @ModelVersion = N'2025-06-10',
    @Dimension = 1536,
    @DistanceMetric = 'cosine';

SELECT @embeddingModelId = EmbeddingModelId FROM @model;

IF @embeddingModelId IS NULL
BEGIN
    THROW 50432, 'Embedding model id was not returned.', 1;
END

IF NOT EXISTS (SELECT * FROM dbo.Resource WHERE ResourceTypeId = 1 AND ResourceId = 'obs-vector-near')
BEGIN
    INSERT INTO dbo.Resource (ResourceTypeId, ResourceSurrogateId, ResourceId, IsHistory, IsDeleted)
    VALUES (1, 1001, 'obs-vector-near', 0, 0);
END

IF NOT EXISTS (SELECT * FROM dbo.Resource WHERE ResourceTypeId = 1 AND ResourceId = 'obs-vector-far')
BEGIN
    INSERT INTO dbo.Resource (ResourceTypeId, ResourceSurrogateId, ResourceId, IsHistory, IsDeleted)
    VALUES (1, 1002, 'obs-vector-far', 0, 0);
END

DECLARE @i INT = 0;
DECLARE @nearEmbedding NVARCHAR(MAX) = N'[';
DECLARE @farEmbedding NVARCHAR(MAX) = N'[';
DECLARE @middleEmbedding NVARCHAR(MAX) = N'[';

WHILE @i < 1536
BEGIN
    SET @nearEmbedding += CASE WHEN @i = 0 THEN N'' ELSE N',' END + CASE WHEN @i = 0 THEN N'1' ELSE N'0' END;
    SET @farEmbedding += CASE WHEN @i = 0 THEN N'' ELSE N',' END + CASE WHEN @i = 1 THEN N'1' ELSE N'0' END;
    SET @middleEmbedding += CASE WHEN @i = 0 THEN N'' ELSE N',' END + CASE WHEN @i IN (0, 1) THEN N'0.5' ELSE N'0' END;
    SET @i += 1;
END

SET @nearEmbedding += N']';
SET @farEmbedding += N']';
SET @middleEmbedding += N']';

DECLARE @vectors NVARCHAR(MAX) =
(
    SELECT *
    FROM (VALUES
        ('Observation', 'obs-vector-near', 'http://example.org/fhir/SearchParameter/observation-vector-note', @embeddingModelId, CONVERT(SMALLINT, 0), @nearEmbedding, CONVERT(VARCHAR(64), '0000000000000000000000000000000000000000000000000000000000000001')),
        ('Observation', 'obs-vector-near', 'http://example.org/fhir/SearchParameter/observation-vector-note', @embeddingModelId, CONVERT(SMALLINT, 1), @middleEmbedding, CONVERT(VARCHAR(64), '0000000000000000000000000000000000000000000000000000000000000002')),
        ('Observation', 'obs-vector-far', 'http://example.org/fhir/SearchParameter/observation-vector-note', @embeddingModelId, CONVERT(SMALLINT, 0), @farEmbedding, CONVERT(VARCHAR(64), '0000000000000000000000000000000000000000000000000000000000000003'))
    ) v(ResourceType, ResourceId, SearchParamUri, EmbeddingModelId, ChunkOrdinal, Embedding, SourceTextHash)
    FOR JSON PATH
);

EXEC dbo.UpsertVectorSearchParams @Vectors = @vectors;

SELECT EmbeddingModelId = @embeddingModelId, LoadedVectorRows = COUNT(*)
FROM dbo.VectorSearchParam
WHERE EmbeddingModelId = @embeddingModelId;

PRINT 'Vector sample data load completed.';
GO