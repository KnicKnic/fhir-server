// -------------------------------------------------------------------------------------------------
// Copyright (c) Microsoft Corporation. All rights reserved.
// Licensed under the MIT License (MIT). See LICENSE in the repo root for license information.
// -------------------------------------------------------------------------------------------------

using EnsureThat;
using Microsoft.Health.Fhir.Core.Features.Persistence;

namespace Microsoft.Health.Fhir.Core.Features.Search.Vector
{
    /// <summary>
    /// Represents a resource returned by vector search.
    /// </summary>
    public sealed class VectorSearchResult
    {
        /// <summary>
        /// Initializes a new instance of the <see cref="VectorSearchResult"/> class.
        /// </summary>
        /// <param name="resourceKey">The matching resource key.</param>
        /// <param name="resourceSurrogateId">The matching resource surrogate id.</param>
        /// <param name="score">The normalized similarity score.</param>
        /// <param name="chunkOrdinal">The matching source chunk ordinal.</param>
        public VectorSearchResult(ResourceKey resourceKey, long resourceSurrogateId, decimal score, short chunkOrdinal)
        {
            ResourceKey = EnsureArg.IsNotNull(resourceKey, nameof(resourceKey));
            ResourceSurrogateId = resourceSurrogateId;
            Score = score;
            ChunkOrdinal = chunkOrdinal;
        }

        /// <summary>
        /// Gets the matching resource key.
        /// </summary>
        public ResourceKey ResourceKey { get; }

        /// <summary>
        /// Gets the matching resource surrogate id.
        /// </summary>
        public long ResourceSurrogateId { get; }

        /// <summary>
        /// Gets the normalized similarity score.
        /// </summary>
        public decimal Score { get; }

        /// <summary>
        /// Gets the matching source chunk ordinal.
        /// </summary>
        public short ChunkOrdinal { get; }
    }
}
