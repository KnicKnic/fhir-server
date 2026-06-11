// -------------------------------------------------------------------------------------------------
// Copyright (c) Microsoft Corporation. All rights reserved.
// Licensed under the MIT License (MIT). See LICENSE in the repo root for license information.
// -------------------------------------------------------------------------------------------------

using EnsureThat;

namespace Microsoft.Health.Fhir.Core.Features.Search.Vector
{
    /// <summary>
    /// Describes an embedding model used to produce vector rows.
    /// </summary>
    public sealed class VectorEmbeddingModel
    {
        /// <summary>
        /// Initializes a new instance of the <see cref="VectorEmbeddingModel"/> class.
        /// </summary>
        /// <param name="modelName">The model name.</param>
        /// <param name="modelVersion">The model version.</param>
        /// <param name="dimension">The embedding dimension.</param>
        /// <param name="distanceMetric">The vector distance metric.</param>
        public VectorEmbeddingModel(string modelName, string modelVersion, int dimension, string distanceMetric)
        {
            ModelName = EnsureArg.IsNotNullOrWhiteSpace(modelName, nameof(modelName));
            ModelVersion = EnsureArg.IsNotNullOrWhiteSpace(modelVersion, nameof(modelVersion));
            Dimension = EnsureArg.IsGt(dimension, 0, nameof(dimension));
            DistanceMetric = EnsureArg.IsNotNullOrWhiteSpace(distanceMetric, nameof(distanceMetric));
        }

        /// <summary>
        /// Gets the model name.
        /// </summary>
        public string ModelName { get; }

        /// <summary>
        /// Gets the model version.
        /// </summary>
        public string ModelVersion { get; }

        /// <summary>
        /// Gets the embedding dimension.
        /// </summary>
        public int Dimension { get; }

        /// <summary>
        /// Gets the vector distance metric.
        /// </summary>
        public string DistanceMetric { get; }
    }
}
