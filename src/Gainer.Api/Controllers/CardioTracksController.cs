using Gainer.Api.Composition;
using Gainer.Api.Errors;
using Gainer.Contracts.Training;
using Gainer.Core.Training;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Gainer.Api.Controllers;

/// <summary>
/// The GPS track of a cardio session (#823), outside the sync payload: the app uploads it once after the session is
/// synced, other devices fetch it for the detail view. Only the user's own sessions are visible.
/// </summary>
[ApiController]
[Authorize]
[Route(ApiConstants.Version1Route + "/cardio-sessions/{sessionId:guid}/track")]
[ResponseCache(Location = ResponseCacheLocation.None, NoStore = true)]
public sealed class CardioTracksController(ICardioTrackStore tracks) : ControllerBase
{
    public const string TrackImmutableCode = "track_immutable";

    /// <summary>Stores the track; the same track again is accepted, a different one is refused.</summary>
    [HttpPut]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status400BadRequest, "application/problem+json")]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound, "application/problem+json")]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict, "application/problem+json")]
    public async Task<IActionResult> Put(
        Guid sessionId,
        [FromBody] CardioTrackRequest request,
        CancellationToken cancellationToken = default)
    {
        CardioTrackSaveResult result;
        try
        {
            result = await tracks.SaveAsync(
                sessionId,
                new CardioTrackValues(request.OffsetsMs, request.LatitudesE6, request.LongitudesE6, request.AltitudesDm),
                cancellationToken);
        }
        catch (CardioTrackValidationException exception)
        {
            return Problem(StatusCodes.Status400BadRequest, "validation_failed", exception.Message);
        }
        return result switch
        {
            CardioTrackSaveResult.Saved or CardioTrackSaveResult.Unchanged => NoContent(),
            CardioTrackSaveResult.Immutable => Problem(
                StatusCodes.Status409Conflict, TrackImmutableCode, "The session already has a different track."),
            CardioTrackSaveResult.NotRecorded => Problem(
                StatusCodes.Status400BadRequest, "validation_failed", "The session was saved without trackRecorded."),
            _ => Problem(StatusCodes.Status404NotFound, "resource_not_found", null),
        };
    }

    [HttpGet]
    [ProducesResponseType<CardioTrackResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound, "application/problem+json")]
    public async Task<ActionResult<CardioTrackResponse>> Get(Guid sessionId, CancellationToken cancellationToken = default)
    {
        CardioTrackValues? track = await tracks.GetAsync(sessionId, cancellationToken);
        if (track is null)
        {
            return Problem(StatusCodes.Status404NotFound, "resource_not_found", null);
        }
        return Ok(new CardioTrackResponse(track.OffsetsMs, track.LatitudesE6, track.LongitudesE6, track.AltitudesDm));
    }

    private ObjectResult Problem(int status, string code, string? detail)
    {
        var problem = new ProblemDetails
        {
            Status = status,
            Title = ProblemDetailsConfiguration.GetTitle(status),
            Type = ProblemDetailsConfiguration.GetTypeUri(status),
            Detail = detail,
        };
        ProblemDetailsConfiguration.AddStableExtensions(HttpContext, problem);
        problem.Extensions["code"] = code;
        return StatusCode(status, problem);
    }
}
