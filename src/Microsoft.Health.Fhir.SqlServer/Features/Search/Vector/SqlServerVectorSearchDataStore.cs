// -------------------------------------------------------------------------------------------------
// Copyright (c) Microsoft Corporation. All rights reserved.
// Licensed under the MIT License (MIT). See LICENSE in the repo root for license information.
// -------------------------------------------------------------------------------------------------

using System;
using System.Collections.Generic;
using System.Data;
using System.Globalization;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using EnsureThat;
using Microsoft.Data.SqlClient;
using Microsoft.Extensions.Logging;
using Microsoft.Health.Fhir.Core.Features.Persistence;
using Microsoft.Health.Fhir.Core.Features.Search.Vector;
using Microsoft.Health.Fhir.SqlServer.Features.Storage;
using Newtonsoft.Json;

namespace Microsoft.Health.Fhir.SqlServer.Features.Search.Vector
{
    internal sealed class SqlServerVectorSearchDataStore : IVectorSearchDataStore
    {
        private readonly ISqlRetryService _sqlRetryService;
        private readonly ILogger<SqlServerVectorSearchDataStore> _logger;

        public SqlServerVectorSearchDataStore(ISqlRetryService sqlRetryService, ILogger<SqlServerVectorSearchDataStore> logger)
        {
            _sqlRetryService = EnsureArg.IsNotNull(sqlRetryService, nameof(sqlRetryService));
            _logger = EnsureArg.IsNotNull(logger, nameof(logger));
        }

        public async Task<int> UpsertEmbeddingModelAsync(VectorEmbeddingModel model, CancellationToken cancellationToken)
        {
            EnsureArg.IsNotNull(model, nameof(model));

            using var cmd = new SqlCommand { CommandText = "dbo.UpsertEmbeddingModel", CommandType = CommandType.StoredProcedure };
            cmd.Parameters.AddWithValue("@ModelName", model.ModelName);
            cmd.Parameters.AddWithValue("@ModelVersion", model.ModelVersion);
            cmd.Parameters.AddWithValue("@Dimension", model.Dimension);
            cmd.Parameters.AddWithValue("@DistanceMetric", model.DistanceMetric);

            return await cmd.ExecuteScalarAsync<int>(_sqlRetryService, _logger, cancellationToken);
        }

        public async Task UpsertVectorSearchParamsAsync(IReadOnlyCollection<VectorSearchParamEmbedding> embeddings, CancellationToken cancellationToken)
        {
            EnsureArg.IsNotNull(embeddings, nameof(embeddings));

            if (embeddings.Count == 0)
            {
                return;
            }

            string embeddingsJson = JsonConvert.SerializeObject(embeddings.Select(embedding => new
            {
                ResourceType = embedding.ResourceType,
                ResourceId = embedding.ResourceId,
                SearchParamUri = embedding.SearchParameterUri.OriginalString,
                EmbeddingModelId = embedding.EmbeddingModelId,
                ChunkOrdinal = embedding.ChunkOrdinal,
                Embedding = SerializeEmbedding(embedding.Embedding),
                SourceTextHash = SerializeSourceTextHash(embedding.SourceTextHash),
            }));

            using var cmd = new SqlCommand { CommandText = "dbo.UpsertVectorSearchParams", CommandType = CommandType.StoredProcedure };
            cmd.Parameters.Add("@Vectors", SqlDbType.NVarChar, -1).Value = embeddingsJson;

            await cmd.ExecuteNonQueryAsync(_sqlRetryService, _logger, cancellationToken);
        }

        public async Task DeleteVectorSearchParamsAsync(string resourceType, string resourceId, string searchParameterUri, CancellationToken cancellationToken)
        {
            EnsureArg.IsNotNullOrWhiteSpace(resourceType, nameof(resourceType));
            EnsureArg.IsNotNullOrWhiteSpace(resourceId, nameof(resourceId));
            EnsureArg.IsNotNullOrWhiteSpace(searchParameterUri, nameof(searchParameterUri));

            using var cmd = new SqlCommand { CommandText = "dbo.DeleteVectorSearchParams", CommandType = CommandType.StoredProcedure };
            cmd.Parameters.AddWithValue("@ResourceType", resourceType);
            cmd.Parameters.AddWithValue("@ResourceId", resourceId);
            cmd.Parameters.AddWithValue("@SearchParamUri", searchParameterUri);

            await cmd.ExecuteNonQueryAsync(_sqlRetryService, _logger, cancellationToken);
        }

        public async Task<IReadOnlyList<VectorSearchResult>> SearchAsync(VectorSearchRequest request, CancellationToken cancellationToken)
        {
            EnsureArg.IsNotNull(request, nameof(request));

            using var cmd = new SqlCommand { CommandText = "dbo.SearchVectorSearchParams", CommandType = CommandType.StoredProcedure };
            cmd.Parameters.AddWithValue("@ResourceType", request.ResourceType);
            cmd.Parameters.AddWithValue("@SearchParamUri", request.SearchParameterUri.OriginalString);
            cmd.Parameters.AddWithValue("@EmbeddingModelId", request.EmbeddingModelId);
            cmd.Parameters.Add("@Embedding", SqlDbType.NVarChar, -1).Value = SerializeEmbedding(request.Embedding);
            cmd.Parameters.AddWithValue("@K", request.K);
            var minScoreParameter = cmd.Parameters.Add("@MinScore", SqlDbType.Decimal);
            minScoreParameter.Precision = 18;
            minScoreParameter.Scale = 9;
            minScoreParameter.Value = (object)request.MinScore ?? DBNull.Value;

            return await cmd.ExecuteReaderAsync(
                _sqlRetryService,
                reader => new VectorSearchResult(
                    new ResourceKey(reader.GetString(0), reader.GetString(1)),
                    reader.GetInt64(2),
                    reader.GetDecimal(3),
                    reader.GetInt16(4)),
                _logger,
                cancellationToken,
                isReadOnly: true);
        }

        private static string SerializeEmbedding(IReadOnlyList<float> embedding)
        {
            EnsureArg.IsNotNull(embedding, nameof(embedding));

            if (embedding.Count == 0)
            {
                throw new ArgumentException("Embedding must contain at least one dimension.", nameof(embedding));
            }

            return "[" + string.Join(",", embedding.Select(value => value.ToString("R", CultureInfo.InvariantCulture))) + "]";
        }

        private static string SerializeSourceTextHash(IReadOnlyList<byte> sourceTextHash)
        {
            if (sourceTextHash == null)
            {
                return null;
            }

            if (sourceTextHash.Count != 32)
            {
                throw new ArgumentException("Source text hash must be a SHA-256 hash.", nameof(sourceTextHash));
            }

            return Convert.ToHexString(sourceTextHash.ToArray());
        }
    }
}
