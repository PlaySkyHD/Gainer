using Gainer.Api.Composition;
using Gainer.Contracts.Feedback;
using Gainer.Core.Feedback;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Gainer.Api.Controllers;

/// <summary>
/// Receives feedback from the app form. The user comes from the session; admins read it in account management. The
/// limit of 10 entries per 24 hours is shared with the MCP tool <c>submit_feedback</c>.
/// </summary>
[ApiController]
[Authorize]
[Route(ApiConstants.Version1Route + "/feedback")]
[ResponseCache(Location = ResponseCacheLocation.None, NoStore = true)]
public sealed class FeedbackController(IFeedbackService feedback) : ControllerBase
{
    [HttpPost]
    [ProducesResponseType<SubmitFeedbackResponse>(StatusCodes.Status201Created)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status400BadRequest, "application/problem+json")]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status429TooManyRequests, "application/problem+json")]
    public async Task<IActionResult> Submit(SubmitFeedbackRequest request, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(request);
        if (!FeedbackRules.TryParse(request.Category, out FeedbackCategory category))
        {
            return Refused(StatusCodes.Status400BadRequest, FeedbackException.Invalid, "The feedback category is unknown.");
        }

        try
        {
            Guid id = await feedback.SubmitAsync(
                new FeedbackSubmission(category, request.Area, request.Text ?? string.Empty, FeedbackSource.App, request.Client),
                cancellationToken);
            return StatusCode(StatusCodes.Status201Created, new SubmitFeedbackResponse(id));
        }
        catch (FeedbackException exception)
        {
            int status = exception.Code == FeedbackException.RateLimited
                ? StatusCodes.Status429TooManyRequests
                : StatusCodes.Status400BadRequest;
            return Refused(status, exception.Code, exception.Message);
        }
    }

    private ObjectResult Refused(int status, string code, string title) =>
        SyncProblemResults.Create(HttpContext, status, code, title);
}
