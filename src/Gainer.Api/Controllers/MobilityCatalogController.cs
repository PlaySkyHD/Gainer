using Gainer.Api.Composition;
using Gainer.Contracts.Training;
using Gainer.Core.Training;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Gainer.Api.Controllers;

[ApiController]
[Authorize]
[Route(ApiConstants.Version1Route + "/mobility-exercises")]
[ResponseCache(Location = ResponseCacheLocation.None, NoStore = true)]
public sealed class MobilityCatalogController(IMobilityCatalogQueries queries) : ControllerBase
{
    /// <summary>The whole static catalog of stretching, mobility and foam-rolling exercises, without paging.</summary>
    [HttpGet]
    [ProducesResponseType<MobilityExerciseCatalogResponse>(StatusCodes.Status200OK)]
    public async Task<ActionResult<MobilityExerciseCatalogResponse>> List(CancellationToken cancellationToken)
    {
        IReadOnlyList<MobilityCatalogItem> items = await queries.ListAsync(new MobilityCatalogFilter(), cancellationToken);
        return Ok(new MobilityExerciseCatalogResponse(items.Select(MobilityExerciseMapping.ToResponse).ToList()));
    }
}

internal static class MobilityExerciseMapping
{
    public static MobilityExerciseItemResponse ToResponse(MobilityCatalogItem item) => new(
        item.Id,
        item.Name,
        item.EnglishName,
        item.Instructions,
        MobilityExerciseKinds.ToStorageValue(item.Kind),
        item.Regions,
        item.Equipment,
        item.PerSide,
        item.DefaultDurationSeconds,
        item.CatalogVersion);
}
