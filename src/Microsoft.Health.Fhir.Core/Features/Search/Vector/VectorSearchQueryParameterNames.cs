// -------------------------------------------------------------------------------------------------
// Copyright (c) Microsoft Corporation. All rights reserved.
// Licensed under the MIT License (MIT). See LICENSE in the repo root for license information.
// -------------------------------------------------------------------------------------------------

namespace Microsoft.Health.Fhir.Core.Features.Search.Vector
{
    /// <summary>
    /// Query parameter names used by vector search.
    /// </summary>
    public static class VectorSearchQueryParameterNames
    {
        /// <summary>
        /// The vector search modifier name.
        /// </summary>
        public const string SimilarModifier = "similar";

        /// <summary>
        /// The embedding model id parameter name.
        /// </summary>
        public const string VectorModelId = "_vectorModelId";

        /// <summary>
        /// The vector search parameter registry URI parameter name.
        /// </summary>
        public const string VectorSearchParameterUri = "_vectorSearchParameterUri";

        /// <summary>
        /// The candidate count parameter name.
        /// </summary>
        public const string VectorK = "_vectorK";

        /// <summary>
        /// The minimum score parameter name.
        /// </summary>
        public const string VectorMinScore = "_vectorMinScore";
    }
}
