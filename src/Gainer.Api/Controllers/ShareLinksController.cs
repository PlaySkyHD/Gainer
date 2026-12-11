using Gainer.Api.Composition;
using Gainer.Api.Sharing;
using Gainer.Contracts.Sharing;
using Gainer.Core.Sharing;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace Gainer.Api.Controllers;

/// <summary>
/// The user's own share links: create a read-only snapshot under a public link, list the active links and end one.
/// The user comes from the session; nobody else, operators included, sees or ends a link.
/// </summary>
[ApiController]
[Authorize]
[Route(ApiConstants.Version1Route + "/share-links")]
[ResponseCache(Location = ResponseCacheLocation.None, NoStore = true)]
public sealed class ShareLinksController(ShareLinkService service, IShareLinkStore store) : ControllerBase
{
    [HttpPost]
    [EnableRateLimiting(ApiConstants.ShareLinkCreateRateLimitPolicy)]
    [ProducesResponseType<ShareLinkCreatedResponse>(StatusCodes.Status201Created)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status400BadRequest, "application/problem+json")]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound, "application/problem+json")]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict, "application/problem+json")]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status429TooManyRequests, "application/problem+json")]
    public async Task<IActionResult> Create(CreateShareLinkRequest request, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(request);
        if (!ShareLinkRules.TryParseKind(request.Kind, out ShareLinkKind kind))
        {
            return Refused(StatusCodes.Status400BadRequest, ShareLinkException.Invalid, "kind must be workout, day, week, month or cardio.");
        }

        try
        {
            CreatedShareLink created = await service.CreateAsync(
                new ShareLinkRequest(
                    kind,
                    request.WorkoutId,
                    request.LocalDate,
                    request.ExpiresInDays,
                    new ShareLinkInclude(
                        request.IncludeNotes, request.IncludeBodyWeight, request.IncludeMeals, request.IncludeHeartRate),
                    request.DisplayName,
                    request.CardioSessionId),
                cancellationToken);
            return StatusCode(
                StatusCodes.Status201Created,
                new ShareLinkCreatedResponse(created.Id, ShareLinkRules.PathOf(created.Token), created.Title, created.ExpiresAtUtc));
        }
        catch (ShareLinkException exception)
        {
            return Refused(StatusOf(exception.Code), exception.Code, exception.Message);
        }
    }

    [HttpGet]
    [ProducesResponseType<ShareLinkListResponse>(StatusCodes.Status200OK)]
    public async Task<ShareLinkListResponse> List(CancellationToken cancellationToken)
    {
        IReadOnlyList<ShareLinkSummary> links = await store.ListAsync(cancellationToken);
        return new ShareLinkListResponse(links.Select(ToResponse).ToArray());
    }

    [HttpDelete("{id:guid}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound, "application/problem+json")]
    public async Task<IActionResult> Revoke(Guid id, CancellationToken cancellationToken) =>
        await store.RevokeAsync(id, cancellationToken)
            ? NoContent()
            : Refused(StatusCodes.Status404NotFound, ShareLinkException.NotFound, "The share link was not found.");

    internal static int StatusOf(string code) => code switch
    {
        ShareLinkException.NotFound or ShareLinkException.EmptyDay or ShareLinkException.EmptyPeriod =>
            StatusCodes.Status404NotFound,
        ShareLinkException.LimitReached => StatusCodes.Status409Conflict,
        ShareLinkCreateLimiter.RateLimited => StatusCodes.Status429TooManyRequests,
        _ => StatusCodes.Status400BadRequest,
    };

    private static ShareLinkResponse ToResponse(ShareLinkSummary link) => new()
    {
        Id = link.Id,
        Kind = ShareLinkRules.ToWire(link.Target.Kind),
        WorkoutId = link.Target.WorkoutId,
        LocalDate = link.Target.LocalDate,
        CardioSessionId = link.Target.CardioSessionId,
        Title = link.Title,
        IncludeNotes = link.Include.Notes,
        IncludeBodyWeight = link.Include.BodyWeight,
        IncludeMeals = link.Include.Meals,
        IncludeHeartRate = link.Include.HeartRate,
        DisplayName = link.DisplayName,
        CreatedAt = link.CreatedAtUtc,
        ExpiresAt = link.ExpiresAtUtc,
    };

    private ObjectResult Refused(int status, string code, string title) =>
        SyncProblemResults.Create(HttpContext, status, code, title);
}
