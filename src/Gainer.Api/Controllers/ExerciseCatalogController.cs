using System.ComponentModel;
using Gainer.Api.Composition;
using Gainer.Contracts.Sync;
using Gainer.Contracts.Training;
using Gainer.Core.Training;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Gainer.Api.Controllers;

[ApiController]
[Authorize]
[Route(ApiConstants.Version1Route + "/exercises")]
[ResponseCache(Location = ResponseCacheLocation.None, NoStore = true)]
public sealed class ExerciseCatalogController(IExerciseCatalogQueries queries) : ControllerBase
{
    /// <summary>
    /// Lists catalog and own exercises. Without a protocol version in <paramref name="page"/> or below
    /// <see cref="SyncProtocol.TimedSetsVersion"/> the newer exercise types appear as the closest former type.
    /// </summary>
    [HttpGet]
    [ProducesResponseType<ExerciseCatalogResponse>(StatusCodes.Status200OK)]
    public async Task<ActionResult<ExerciseCatalogResponse>> Search(
        [FromQuery] string? search,
        [FromQuery] string? targetMuscle,
        [FromQuery] string? muscleGroup,
        [FromQuery] string? equipment,
        [FromQuery] ExerciseCatalogPageRequest page,
        CancellationToken cancellationToken = default)
    {
        int offset = page.Offset ?? 0;
        int limit = page.Limit ?? ExerciseCatalogPageRequest.DefaultLimit;
        if (offset < 0 || limit is < 1 or > 100 ||
            search?.Length > 100 || targetMuscle?.Length > 100 ||
            muscleGroup?.Length > 100 || equipment?.Length > 100)
        {
            ModelState.AddModelError("filter", "The catalog filter is outside the supported range.");
            return ValidationProblem(ModelState);
        }

        ExerciseCatalogPage result = await queries.SearchAsync(
            new ExerciseCatalogFilter(search, targetMuscle, muscleGroup, equipment, offset, limit),
            cancellationToken);
        bool knowsTimedSets = page.ProtocolVersion >= SyncProtocol.TimedSetsVersion;
        return Ok(new ExerciseCatalogResponse(
            result.Items.Select(item => new ExerciseCatalogItemResponse(
                item.Id,
                item.Name,
                item.Description,
                item.TargetMuscle,
                item.MuscleGroup,
                item.Equipment,
                item.IsCustom,
                item.CatalogVersion,
                item.Version,
                ExerciseTypes.ToStorageValue(
                    knowsTimedSets ? item.ExerciseType : ExerciseTypes.BeforeTimedSets(item.ExerciseType)),
                item.Notes,
                item.BodyweightFactor,
                item.WeightFactor,
                item.PrimaryMuscles,
                item.SecondaryMuscles,
                item.EnglishName)).ToList(),
            result.Offset,
            result.Limit,
            result.Total));
    }
}

/// <summary>Page of the catalog and the sync protocol the app speaks; all three are plain query parameters.</summary>
public sealed class ExerciseCatalogPageRequest
{
    public const int DefaultLimit = 50;

    [FromQuery(Name = "offset")]
    [DefaultValue(0)]
    public int? Offset { get; init; }

    [FromQuery(Name = "limit")]
    [DefaultValue(DefaultLimit)]
    public int? Limit { get; init; }

    [FromQuery(Name = "protocolVersion")]
    public int? ProtocolVersion { get; init; }
}
