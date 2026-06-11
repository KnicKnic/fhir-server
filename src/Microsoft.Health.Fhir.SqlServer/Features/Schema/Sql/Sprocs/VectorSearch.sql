IF NOT EXISTS (SELECT * FROM sys.types WHERE name = 'vector')
BEGIN
    THROW 50414, 'Schema version 114 requires Azure SQL vector type support. Enable vector search only on an engine that supports VECTOR.', 1;
END
GO

IF OBJECT_ID('dbo.EmbeddingModel', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.EmbeddingModel
    (
        EmbeddingModelId INT IDENTITY(1, 1) NOT NULL,
        ModelName        NVARCHAR(128)      NOT NULL,
        ModelVersion     NVARCHAR(128)      NOT NULL,
        Dimension        INT                NOT NULL,
        DistanceMetric   VARCHAR(32)        NOT NULL,
        CreatedAt        DATETIME2(7)       NOT NULL CONSTRAINT DF_EmbeddingModel_CreatedAt DEFAULT SYSUTCDATETIME(),
        CONSTRAINT PKC_EmbeddingModel PRIMARY KEY CLUSTERED (EmbeddingModelId) WITH (DATA_COMPRESSION = PAGE),
        CONSTRAINT UQ_EmbeddingModel_ModelName_ModelVersion_Dimension_DistanceMetric UNIQUE (ModelName, ModelVersion, Dimension, DistanceMetric),
        CONSTRAINT CKC_EmbeddingModel_Dimension CHECK (Dimension > 0),
        CONSTRAINT CKC_EmbeddingModel_DistanceMetric CHECK (DistanceMetric IN ('cosine'))
    )
END
GO

IF OBJECT_ID('dbo.VectorSearchParam', 'U') IS NULL
BEGIN
    EXECUTE(N'
CREATE TABLE dbo.VectorSearchParam
(
    ResourceTypeId      SMALLINT     NOT NULL,
    ResourceSurrogateId BIGINT       NOT NULL,
    SearchParamId       SMALLINT     NOT NULL,
    EmbeddingModelId    INT          NOT NULL,
    ChunkOrdinal        SMALLINT     NOT NULL CONSTRAINT DF_VectorSearchParam_ChunkOrdinal DEFAULT 0,
    Embedding           VECTOR(1536) NOT NULL,
    SourceTextHash      BINARY(32)   NULL,
    LastUpdated         DATETIME2(7) NOT NULL CONSTRAINT DF_VectorSearchParam_LastUpdated DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PKC_VectorSearchParam PRIMARY KEY CLUSTERED (ResourceTypeId, ResourceSurrogateId, SearchParamId, EmbeddingModelId, ChunkOrdinal) WITH (DATA_COMPRESSION = PAGE) ON PartitionScheme_ResourceTypeId(ResourceTypeId),
    CONSTRAINT FK_VectorSearchParam_SearchParam_SearchParamId FOREIGN KEY (SearchParamId) REFERENCES dbo.SearchParam(SearchParamId),
    CONSTRAINT FK_VectorSearchParam_EmbeddingModel_EmbeddingModelId FOREIGN KEY (EmbeddingModelId) REFERENCES dbo.EmbeddingModel(EmbeddingModelId),
    CONSTRAINT CKC_VectorSearchParam_ChunkOrdinal CHECK (ChunkOrdinal >= 0)
) ON PartitionScheme_ResourceTypeId(ResourceTypeId)
');
END
GO

IF NOT EXISTS (SELECT * FROM sys.indexes WHERE object_id = OBJECT_ID('dbo.VectorSearchParam') AND name = 'IX_VectorSearchParam_SearchParam_Model_Resource')
BEGIN
    EXECUTE(N'
    CREATE NONCLUSTERED INDEX IX_VectorSearchParam_SearchParam_Model_Resource
    ON dbo.VectorSearchParam(ResourceTypeId, SearchParamId, EmbeddingModelId, ResourceSurrogateId)
    INCLUDE (ChunkOrdinal)
    WITH (DATA_COMPRESSION = PAGE)
    ON PartitionScheme_ResourceTypeId(ResourceTypeId)
');
END
GO

CREATE OR ALTER PROCEDURE dbo.UpsertEmbeddingModel
    @ModelName      NVARCHAR(128),
    @ModelVersion   NVARCHAR(128),
    @Dimension      INT,
    @DistanceMetric VARCHAR(32)
AS
SET NOCOUNT ON;

IF @Dimension <= 0
    THROW 50415, 'Embedding model dimension must be greater than zero.', 1;

IF @DistanceMetric <> 'cosine'
    THROW 50416, 'Only cosine vector distance is supported.', 1;

DECLARE @EmbeddingModelId INT;

SELECT @EmbeddingModelId = EmbeddingModelId
FROM dbo.EmbeddingModel
WHERE ModelName = @ModelName
  AND ModelVersion = @ModelVersion
  AND Dimension = @Dimension
  AND DistanceMetric = @DistanceMetric;

IF @EmbeddingModelId IS NULL
BEGIN
    INSERT INTO dbo.EmbeddingModel (ModelName, ModelVersion, Dimension, DistanceMetric)
    VALUES (@ModelName, @ModelVersion, @Dimension, @DistanceMetric);

    SET @EmbeddingModelId = SCOPE_IDENTITY();
END

SELECT @EmbeddingModelId;
GO

EXECUTE(N'
CREATE OR ALTER PROCEDURE dbo.UpsertVectorSearchParams
    @Vectors NVARCHAR(MAX)
AS
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @Input TABLE
(
    ResourceType     VARCHAR(128)  COLLATE Latin1_General_100_CS_AS NOT NULL,
    ResourceId       VARCHAR(64)   COLLATE Latin1_General_100_CS_AS NOT NULL,
    SearchParamUri   VARCHAR(256)  COLLATE Latin1_General_100_CS_AS NOT NULL,
    EmbeddingModelId INT           NOT NULL,
    ChunkOrdinal     SMALLINT      NOT NULL,
    Embedding         NVARCHAR(MAX) NOT NULL,
    SourceTextHash    VARCHAR(64)   NULL
);

INSERT INTO @Input (ResourceType, ResourceId, SearchParamUri, EmbeddingModelId, ChunkOrdinal, Embedding, SourceTextHash)
SELECT ResourceType, ResourceId, SearchParamUri, EmbeddingModelId, ChunkOrdinal, Embedding, SourceTextHash
FROM OPENJSON(@Vectors)
WITH
(
    ResourceType     VARCHAR(128)  ''$.ResourceType'',
    ResourceId       VARCHAR(64)   ''$.ResourceId'',
    SearchParamUri   VARCHAR(256)  ''$.SearchParamUri'',
    EmbeddingModelId INT           ''$.EmbeddingModelId'',
    ChunkOrdinal     SMALLINT      ''$.ChunkOrdinal'',
    Embedding         NVARCHAR(MAX) ''$.Embedding'',
    SourceTextHash    VARCHAR(64)   ''$.SourceTextHash''
);

IF EXISTS (SELECT * FROM @Input WHERE ChunkOrdinal < 0)
    THROW 50417, ''ChunkOrdinal must be greater than or equal to zero.'', 1;

IF EXISTS (SELECT * FROM @Input WHERE SourceTextHash IS NOT NULL AND LEN(SourceTextHash) <> 64)
    THROW 50418, ''SourceTextHash must be a 64-character SHA-256 hex string.'', 1;

IF EXISTS (
    SELECT *
    FROM @Input i
    JOIN dbo.EmbeddingModel em ON em.EmbeddingModelId = i.EmbeddingModelId
    WHERE em.Dimension <> 1536
)
    THROW 50419, ''EmbeddingModel.Dimension must be 1536 for this schema version.'', 1;

BEGIN TRANSACTION;

DELETE target
FROM dbo.VectorSearchParam target
JOIN (
    SELECT DISTINCT rt.ResourceTypeId, r.ResourceSurrogateId, sp.SearchParamId, i.EmbeddingModelId
    FROM @Input i
    JOIN dbo.ResourceType rt ON rt.Name = i.ResourceType
    JOIN dbo.SearchParam sp ON sp.Uri = i.SearchParamUri
    JOIN dbo.Resource r ON r.ResourceTypeId = rt.ResourceTypeId AND r.ResourceId = i.ResourceId
    WHERE r.IsHistory = 0 AND r.IsDeleted = 0
) keys
    ON target.ResourceTypeId = keys.ResourceTypeId
   AND target.ResourceSurrogateId = keys.ResourceSurrogateId
   AND target.SearchParamId = keys.SearchParamId
   AND target.EmbeddingModelId = keys.EmbeddingModelId;

INSERT INTO dbo.VectorSearchParam (ResourceTypeId, ResourceSurrogateId, SearchParamId, EmbeddingModelId, ChunkOrdinal, Embedding, SourceTextHash)
SELECT rt.ResourceTypeId,
       r.ResourceSurrogateId,
       sp.SearchParamId,
       i.EmbeddingModelId,
       i.ChunkOrdinal,
       CAST(i.Embedding AS VECTOR(1536)),
       CASE WHEN i.SourceTextHash IS NULL THEN NULL ELSE CONVERT(BINARY(32), i.SourceTextHash, 2) END
FROM @Input i
JOIN dbo.ResourceType rt ON rt.Name = i.ResourceType
JOIN dbo.SearchParam sp ON sp.Uri = i.SearchParamUri
JOIN dbo.EmbeddingModel em ON em.EmbeddingModelId = i.EmbeddingModelId
JOIN dbo.Resource r ON r.ResourceTypeId = rt.ResourceTypeId AND r.ResourceId = i.ResourceId
WHERE r.IsHistory = 0
  AND r.IsDeleted = 0
  AND em.Dimension = 1536;

COMMIT TRANSACTION;
');
GO

EXECUTE(N'
CREATE OR ALTER PROCEDURE dbo.DeleteVectorSearchParams
        @ResourceType    VARCHAR(128),
        @ResourceId      VARCHAR(64),
        @SearchParamUri  VARCHAR(256)
AS
SET NOCOUNT ON;

DELETE target
FROM dbo.VectorSearchParam target
JOIN dbo.ResourceType rt ON rt.ResourceTypeId = target.ResourceTypeId
JOIN dbo.SearchParam sp ON sp.SearchParamId = target.SearchParamId
JOIN dbo.Resource r ON r.ResourceTypeId = target.ResourceTypeId AND r.ResourceSurrogateId = target.ResourceSurrogateId
WHERE rt.Name = @ResourceType COLLATE Latin1_General_100_CS_AS
    AND r.ResourceId = @ResourceId COLLATE Latin1_General_100_CS_AS
    AND sp.Uri = @SearchParamUri COLLATE Latin1_General_100_CS_AS;
');
GO

EXECUTE(N'
CREATE OR ALTER PROCEDURE dbo.SearchVectorSearchParams
    @ResourceType      VARCHAR(128),
    @SearchParamUri    VARCHAR(256),
    @EmbeddingModelId  INT,
    @Embedding         NVARCHAR(MAX),
    @K                 INT,
    @MinScore          DECIMAL(18, 9) = NULL
AS
SET NOCOUNT ON;

IF @K <= 0
    THROW 50420, ''K must be greater than zero.'', 1;

DECLARE @QueryEmbedding VECTOR(1536) = CAST(@Embedding AS VECTOR(1536));

SELECT TOP (@K)
       rt.Name AS ResourceType,
       r.ResourceId,
       r.ResourceSurrogateId,
       CAST(1.0 - VECTOR_DISTANCE(''cosine'', v.Embedding, @QueryEmbedding) AS DECIMAL(18, 9)) AS Score,
       v.ChunkOrdinal
FROM dbo.VectorSearchParam v
JOIN dbo.Resource r ON r.ResourceTypeId = v.ResourceTypeId AND r.ResourceSurrogateId = v.ResourceSurrogateId
JOIN dbo.ResourceType rt ON rt.ResourceTypeId = v.ResourceTypeId
JOIN dbo.SearchParam sp ON sp.SearchParamId = v.SearchParamId
WHERE rt.Name = @ResourceType COLLATE Latin1_General_100_CS_AS
    AND sp.Uri = @SearchParamUri COLLATE Latin1_General_100_CS_AS
  AND v.EmbeddingModelId = @EmbeddingModelId
  AND r.IsHistory = 0
  AND r.IsDeleted = 0
  AND (@MinScore IS NULL OR 1.0 - VECTOR_DISTANCE(''cosine'', v.Embedding, @QueryEmbedding) >= @MinScore)
ORDER BY VECTOR_DISTANCE(''cosine'', v.Embedding, @QueryEmbedding), v.ResourceSurrogateId, v.ChunkOrdinal;
');
GO
