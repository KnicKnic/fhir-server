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
    /// Represents a vector search request using an externally computed query embedding.
    /// </summary>
    public sealed class VectorSearchRequest
    {
        /// <summary>
        /// Initializes a new instance of the <see cref="VectorSearchRequest"/> class.
        /// </summary>
        /// <param name="resourceType">The FHIR resource type name.</param>
        /// <param name="searchParameterUri">The search parameter canonical URI.</param>
        /// <param name="embeddingModelId">The embedding model id.</param>
        /// <param name="embedding">The externally computed query embedding.</param>
        /// <param name="k">The maximum number of nearest neighbors to return.</param>
        /// <param name="minScore">The optional minimum similarity score.</param>
        public VectorSearchRequest(string resourceType, Uri searchParameterUri, int embeddingModelId, IReadOnlyList<float> embedding, int k, decimal? minScore = null)
        {
            ResourceType = EnsureArg.IsNotNullOrWhiteSpace(resourceType, nameof(resourceType));
            SearchParameterUri = EnsureArg.IsNotNull(searchParameterUri, nameof(searchParameterUri));
            EmbeddingModelId = EnsureArg.IsGt(embeddingModelId, 0, nameof(embeddingModelId));
            Embedding = EnsureArg.IsNotNull(embedding, nameof(embedding));
            K = EnsureArg.IsGt(k, 0, nameof(k));
            MinScore = minScore;
        }

        /// <summary>
        /// Gets the FHIR resource type name.
        /// </summary>
        public string ResourceType { get; }

        /// <summary>
        /// Gets the search parameter canonical URI.
        /// </summary>
        public Uri SearchParameterUri { get; }

        /// <summary>
        /// Gets the embedding model id.
        /// </summary>
        public int EmbeddingModelId { get; }

        /// <summary>
        /// Gets the externally computed query embedding.
        /// </summary>
        public IReadOnlyList<float> Embedding { get; }

        /// <summary>
        /// Gets the maximum number of nearest neighbors to return.
        /// </summary>
        public int K { get; }

        /// <summary>
        /// Gets the optional minimum similarity score.
        /// </summary>
        public decimal? MinScore { get; }
    }
}
