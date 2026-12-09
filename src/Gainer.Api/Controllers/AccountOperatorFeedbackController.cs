using Gainer.Api.Composition;
using Gainer.Api.Security;
using Gainer.Contracts.Feedback;
using Gainer.Core.Feedback;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Gainer.Api.Controllers;

/// <summary>
/// Lets admins review the feedback of all accounts with the sender's email. Feedback is a message to the operators,
/// not fitness data; nothing else of an account leaves these endpoints. There is no MCP tool for it.
/// </summary>
[ApiController]
[AllowWithoutHealthConsent]
[Authorize(Policy = AccountOperatorAuthorization.PolicyName)]
[Route(ApiConstants.Version1Route + "/account-operator/feedback")]
[ResponseCache(Location = ResponseCacheLocation.None, NoStore = true)]
public sealed class AccountOperatorFeedbackController(IFeedbackReviewService review) : ControllerBase
{
    /// <summary>Lists feedback of one status, newest first: <c>new</c> (default), <c>seen</c> or <c>done</c>.</summary>
    [HttpGet]
    [ProducesResponseType<FeedbackListResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status400BadRequest, "application/problem+json")]
    public async Task<IActionResult> List([FromQuery] string? status, CancellationToken cancellationToken)
    {
        FeedbackListFilter? filter = (status ?? "new").Trim().ToLowerInvariant() switch
        {
            "new" => FeedbackListFilter.New,
            "seen" => FeedbackListFilter.Seen,
            "done" => FeedbackListFilter.Done,
            _ => null,
        };
        if (filter is not { } known)
        {
            return SyncProblemResults.Create(
                HttpContext, StatusCodes.Status400BadRequest, FeedbackException.Invalid, "status must be new, seen or done.");
        }

        FeedbackList list = await review.ListAsync(known, cancellationToken);
        return Ok(new FeedbackListResponse(
            list.NewCount,
            list.Items.Select(item => new FeedbackSummaryResponse(
                item.Id,
                FeedbackRules.ToWire(item.Category),
                item.Area,
                FeedbackRules.ToWire(item.Source),
                item.Client,
                new DateTimeOffset(item.CreatedAtUtc),
                FeedbackRules.ToWire(item.Status),
                item.Email,
                item.Preview)).ToList()));
    }

    /// <summary>Returns the full feedback; opening a new one marks it as seen.</summary>
    [HttpGet("{id:guid}")]
    [ProducesResponseType<FeedbackDetailResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound, "application/problem+json")]
    public async Task<IActionResult> Get(Guid id, CancellationToken cancellationToken)
    {
        FeedbackDetail? detail = await review.OpenAsync(id, cancellationToken);
        return detail is null
            ? Missing()
            : Ok(new FeedbackDetailResponse(
                detail.Id,
                FeedbackRules.ToWire(detail.Category),
                detail.Area,
                FeedbackRules.ToWire(detail.Source),
                detail.Client,
                new DateTimeOffset(detail.CreatedAtUtc),
                new DateTimeOffset(detail.StatusChangedAtUtc),
                FeedbackRules.ToWire(detail.Status),
                detail.Email,
                detail.Text));
    }

    /// <summary>Sets <c>adopted</c> or <c>discarded</c>; only from new or seen.</summary>
    [HttpPost("{id:guid}/status")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status400BadRequest, "application/problem+json")]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound, "application/problem+json")]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict, "application/problem+json")]
    public async Task<IActionResult> SetStatus(
        Guid id, SetFeedbackStatusRequest request, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(request);
        FeedbackStatus? target = request.Status?.Trim().ToLowerInvariant() switch
        {
            "adopted" => FeedbackStatus.Adopted,
            "discarded" => FeedbackStatus.Discarded,
            _ => null,
        };
        if (target is not { } status)
        {
            return SyncProblemResults.Create(
                HttpContext, StatusCodes.Status400BadRequest, FeedbackException.Invalid, "status must be adopted or discarded.");
        }

        FeedbackStatusChange result = await review.FinishAsync(id, status, cancellationToken);
        return result switch
        {
            FeedbackStatusChange.Changed => NoContent(),
            FeedbackStatusChange.NotFound => Missing(),
            _ => SyncProblemResults.Create(
                HttpContext,
                StatusCodes.Status409Conflict,
                "feedback_status_final",
                "The feedback was already adopted or discarded."),
        };
    }

    private ObjectResult Missing() => SyncProblemResults.Create(
        HttpContext, StatusCodes.Status404NotFound, "feedback_not_found", "The feedback does not exist.");
}
