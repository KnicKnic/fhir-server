// -------------------------------------------------------------------------------------------------
// Copyright (c) Microsoft Corporation. All rights reserved.
// Licensed under the MIT License (MIT). See LICENSE in the repo root for license information.
// -------------------------------------------------------------------------------------------------

using System;
using System.Collections.Generic;
using EnsureThat;

namespace Microsoft.Health.Fhir.Core.Features.Search.Vector
{
    /// <summary>
    /// Represents an externally computed embedding for a resource search parameter.
    /// </summary>
    public sealed class VectorSearchParamEmbedding
    {
        /// <summary>
        /// Initializes a new instance of the <see cref="VectorSearchParamEmbedding"/> class.
        /// </summary>
        /// <param name="resourceType">The FHIR resource type name.</param>
        /// <param name="resourceId">The resource id.</param>
        /// <param name="searchParameterUri">The search parameter canonical URI.</param>
        /// <param name="embeddingModelId">The embedding model id.</param>
        /// <param name="chunkOrdinal">The source chunk ordinal.</param>
        /// <param name="embedding">The embedding values.</param>
        /// <param name="sourceTextHash">The optional SHA-256 hash of the embedded source text.</param>
        public VectorSearchParamEmbedding(string resourceType, string resourceId, Uri searchParameterUri, int embeddingModelId, short chunkOrdinal, IReadOnlyList<float> embedding, IReadOnlyList<byte> sourceTextHash = null)
        {
            ResourceType = EnsureArg.IsNotNullOrWhiteSpace(resourceType, nameof(resourceType));
            ResourceId = EnsureArg.IsNotNullOrWhiteSpace(resourceId, nameof(resourceId));
            SearchParameterUri = EnsureArg.IsNotNull(searchParameterUri, nameof(searchParameterUri));
            EmbeddingModelId = EnsureArg.IsGt(embeddingModelId, 0, nameof(embeddingModelId));
            ChunkOrdinal = EnsureArg.IsGte(chunkOrdinal, (short)0, nameof(chunkOrdinal));
            Embedding = EnsureArg.IsNotNull(embedding, nameof(embedding));
            SourceTextHash = sourceTextHash;
        }

        /// <summary>
        /// Gets the FHIR resource type name.
        /// </summary>
        public string ResourceType { get; }

        /// <summary>
        /// Gets the resource id.
        /// </summary>
        public string ResourceId { get; }

        /// <summary>
        /// Gets the search parameter canonical URI.
        /// </summary>
        public Uri SearchParameterUri { get; }

        /// <summary>
        /// Gets the embedding model id.
        /// </summary>
        public int EmbeddingModelId { get; }

        /// <summary>
        /// Gets the source chunk ordinal.
        /// </summary>
        public short ChunkOrdinal { get; }

        /// <summary>
        /// Gets the embedding values.
        /// </summary>
        public IReadOnlyList<float> Embedding { get; }

        /// <summary>
        /// Gets the optional SHA-256 hash of the embedded source text.
        /// </summary>
        public IReadOnlyList<byte> SourceTextHash { get; }
    }
}
