SET NOCOUNT ON;

DECLARE @embeddingModelId INT;

SELECT @embeddingModelId = EmbeddingModelId
FROM dbo.EmbeddingModel
WHERE ModelName = N'vector-smoke-test'
  AND ModelVersion = N'2025-06-10'
  AND Dimension = 1536
  AND DistanceMetric = 'cosine';

IF @embeddingModelId IS NULL
BEGIN
    THROW 50433, 'Run 01-load-vector-data.sql before querying vector data.', 1;
END

DECLARE @i INT = 0;
DECLARE @queryEmbedding NVARCHAR(MAX) = N'[';

WHILE @i < 1536
BEGIN
    SET @queryEmbedding += CASE WHEN @i = 0 THEN N'' ELSE N',' END + CASE WHEN @i = 0 THEN N'1' ELSE N'0' END;
    SET @i += 1;
END

SET @queryEmbedding += N']';

DECLARE @results TABLE
(
    ResourceType         VARCHAR(128)   NOT NULL,
    ResourceId           VARCHAR(64)    NOT NULL,
    ResourceSurrogateId  BIGINT         NOT NULL,
    Score                DECIMAL(18, 9) NOT NULL,
    ChunkOrdinal         SMALLINT       NOT NULL
);

INSERT INTO @results
EXEC dbo.SearchVectorSearchParams
    @ResourceType = 'Observation',
    @SearchParamUri = 'http://example.org/fhir/SearchParameter/observation-vector-note',
    @EmbeddingModelId = @embeddingModelId,
    @Embedding = @queryEmbedding,
    @K = 3,
    @MinScore = NULL;

IF (SELECT COUNT(*) FROM @results) < 2
BEGIN
    THROW 50430, 'Expected at least two vector search results.', 1;
END

IF (SELECT TOP 1 ResourceId FROM @results ORDER BY Score DESC, ResourceSurrogateId, ChunkOrdinal) <> 'obs-vector-near'
BEGIN
    THROW 50431, 'Expected obs-vector-near to rank first.', 1;
END

SELECT ResourceId, Score, ChunkOrdinal
FROM @results
ORDER BY Score DESC, ResourceSurrogateId, ChunkOrdinal;

PRINT 'Vector sample query completed.';
GO