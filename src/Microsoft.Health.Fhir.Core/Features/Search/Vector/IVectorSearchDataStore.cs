// -------------------------------------------------------------------------------------------------
// Copyright (c) Microsoft Corporation. All rights reserved.
// Licensed under the MIT License (MIT). See LICENSE in the repo root for license information.
// -------------------------------------------------------------------------------------------------

using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;

namespace Microsoft.Health.Fhir.Core.Features.Search.Vector
{
    /// <summary>
    /// Persists and queries externally computed vector embeddings for FHIR resources.
    /// </summary>
    public interface IVectorSearchDataStore
    {
        /// <summary>
        /// Creates or returns an embedding model row.
        /// </summary>
        /// <param name="model">The embedding model metadata.</param>
        /// <param name="cancellationToken">The cancellation token.</param>
        /// <returns>The embedding model identifier.</returns>
        Task<int> UpsertEmbeddingModelAsync(VectorEmbeddingModel model, CancellationToken cancellationToken);

        /// <summary>
        /// Replaces vector search rows for the supplied resource/search-parameter/model combinations.
        /// </summary>
        /// <param name="embeddings">The externally computed embeddings.</param>
        /// <param name="cancellationToken">The cancellation token.</param>
        /// <returns>A task representing the asynchronous operation.</returns>
        Task UpsertVectorSearchParamsAsync(IReadOnlyCollection<VectorSearchParamEmbedding> embeddings, CancellationToken cancellationToken);

        /// <summary>
        /// Deletes vector rows for a resource and search parameter.
        /// </summary>
        /// <param name="resourceType">The FHIR resource type name.</param>
        /// <param name="resourceId">The resource id.</param>
        /// <param name="searchParameterUri">The search parameter canonical URI.</param>
        /// <param name="cancellationToken">The cancellation token.</param>
        /// <returns>A task representing the asynchronous operation.</returns>
        Task DeleteVectorSearchParamsAsync(string resourceType, string resourceId, string searchParameterUri, CancellationToken cancellationToken);

        /// <summary>
        /// Searches resources using an externally computed query embedding.
        /// </summary>
        /// <param name="request">The vector search request.</param>
        /// <param name="cancellationToken">The cancellation token.</param>
        /// <returns>The matching resource keys and scores.</returns>
        Task<IReadOnlyList<VectorSearchResult>> SearchAsync(VectorSearchRequest request, CancellationToken cancellationToken);
    }
}
