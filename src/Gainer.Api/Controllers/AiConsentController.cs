using Gainer.Api.Composition;
using Gainer.Api.Errors;
using Gainer.Contracts.Privacy;
using Gainer.Core.Ai;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Gainer.Api.Controllers;

/// <summary>Consent of the signed-in account to send photos and texts to OpenAI.</summary>
[ApiController]
[Authorize]
[Route(ApiConstants.Version1Route + "/account/ai-consent")]
[ResponseCache(Location = ResponseCacheLocation.None, NoStore = true)]
public sealed class AiConsentController(IAiConsents consents) : ControllerBase
{
    /// <summary>Returns the stored consent and the version of the notice the app must show.</summary>
    [HttpGet]
    [ProducesResponseType<AiConsentResponse>(StatusCodes.Status200OK)]
    public async Task<ActionResult<AiConsentResponse>> Get(CancellationToken cancellationToken = default) =>
        Ok(ToResponse(await consents.GetAsync(cancellationToken)));

    /// <summary>Grants or renews consent to the current notice; idempotent.</summary>
    [HttpPut]
    [ProducesResponseType<AiConsentResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status422UnprocessableEntity)]
    public async Task<ActionResult<AiConsentResponse>> Grant(
        [FromBody] GrantAiConsentRequest request,
        CancellationToken cancellationToken = default)
    {
        try
        {
            return Ok(ToResponse(await consents.GrantAsync(request.Version, cancellationToken)));
        }
        catch (AiConsentVersionMismatchException)
        {
            return AiConsentProblems.VersionMismatch(HttpContext, AiConsentVersionMismatchException.Code);
        }
    }

    /// <summary>Revokes the consent; idempotent.</summary>
    [HttpDelete]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    public async Task<IActionResult> Revoke(CancellationToken cancellationToken = default)
    {
        await consents.RevokeAsync(cancellationToken);
        return NoContent();
    }

    private static AiConsentResponse ToResponse(AiConsentStatus status) => new(
        status.IsGranted,
        status.Version,
        status.GrantedAtUtc is { } grantedAt ? new DateTimeOffset(grantedAt, TimeSpan.Zero) : null,
        AiConsentPolicy.CurrentVersion);
}
