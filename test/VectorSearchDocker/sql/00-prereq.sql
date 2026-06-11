IF DB_ID('VectorSmoke') IS NULL
BEGIN
    CREATE DATABASE VectorSmoke;
END
GO

USE VectorSmoke;
GO

IF NOT EXISTS (SELECT * FROM sys.partition_functions WHERE name = 'PartitionFunction_ResourceTypeId')
BEGIN
    CREATE PARTITION FUNCTION PartitionFunction_ResourceTypeId(SMALLINT)
        AS RANGE RIGHT
        FOR VALUES (1, 2, 3, 4, 5);
END
GO

IF NOT EXISTS (SELECT * FROM sys.partition_schemes WHERE name = 'PartitionScheme_ResourceTypeId')
BEGIN
    CREATE PARTITION SCHEME PartitionScheme_ResourceTypeId
        AS PARTITION PartitionFunction_ResourceTypeId
        ALL TO ([PRIMARY]);
END
GO

IF OBJECT_ID('dbo.ResourceType', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.ResourceType
    (
        ResourceTypeId SMALLINT     NOT NULL,
        Name           VARCHAR(128) NOT NULL,
        CONSTRAINT PKC_ResourceType PRIMARY KEY CLUSTERED (ResourceTypeId),
        CONSTRAINT UQ_ResourceType_Name UNIQUE (Name)
    );
END
GO

IF OBJECT_ID('dbo.SearchParam', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.SearchParam
    (
        SearchParamId SMALLINT     NOT NULL,
        Uri           VARCHAR(256) NOT NULL,
        CONSTRAINT PKC_SearchParam PRIMARY KEY CLUSTERED (SearchParamId),
        CONSTRAINT UQ_SearchParam_Uri UNIQUE (Uri)
    );
END
GO

IF OBJECT_ID('dbo.Resource', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.Resource
    (
        ResourceTypeId      SMALLINT    NOT NULL,
        ResourceSurrogateId BIGINT      NOT NULL,
        ResourceId          VARCHAR(64) NOT NULL,
        IsHistory           BIT         NOT NULL CONSTRAINT DF_Resource_IsHistory DEFAULT 0,
        IsDeleted           BIT         NOT NULL CONSTRAINT DF_Resource_IsDeleted DEFAULT 0,
        CONSTRAINT PKC_Resource PRIMARY KEY CLUSTERED (ResourceTypeId, ResourceSurrogateId),
        CONSTRAINT UQ_Resource_Current UNIQUE (ResourceTypeId, ResourceId, IsHistory, IsDeleted)
    ) ON PartitionScheme_ResourceTypeId(ResourceTypeId);
END
GO

IF NOT EXISTS (SELECT * FROM dbo.ResourceType WHERE ResourceTypeId = 1)
BEGIN
    INSERT INTO dbo.ResourceType (ResourceTypeId, Name)
    VALUES (1, 'Observation');
END
GO

IF NOT EXISTS (SELECT * FROM dbo.SearchParam WHERE SearchParamId = 1)
BEGIN
    INSERT INTO dbo.SearchParam (SearchParamId, Uri)
    VALUES (1, 'http://example.org/fhir/SearchParameter/observation-vector-note');
END
GO

DELETE FROM dbo.Resource;
INSERT INTO dbo.Resource (ResourceTypeId, ResourceSurrogateId, ResourceId, IsHistory, IsDeleted)
VALUES (1, 1001, 'obs-vector-near', 0, 0),
       (1, 1002, 'obs-vector-far', 0, 0);
GO