using Gainer.Api.Composition;
using Gainer.Api.Errors;
using Gainer.Api.Security;
using Gainer.Contracts.Privacy;
using Gainer.Core.Access;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Gainer.Api.Controllers;

/// <summary>
/// Explicit consent of the signed-in account to the processing of its health data. Only the person grants or revokes
/// it in the app; there is no MCP tool for it.
/// </summary>
[ApiController]
[Authorize]
[AllowWithoutHealthConsent]
[Route(ApiConstants.Version1Route + "/account/health-consent")]
[ResponseCache(Location = ResponseCacheLocation.None, NoStore = true)]
public sealed class HealthConsentController(IHealthConsents consents) : ControllerBase
{
    /// <summary>Returns the stored consent and the version of the notice the app must show.</summary>
    [HttpGet]
    [ProducesResponseType<HealthConsentResponse>(StatusCodes.Status200OK)]
    public async Task<ActionResult<HealthConsentResponse>> Get(CancellationToken cancellationToken = default) =>
        Ok(ToResponse(await consents.GetAsync(cancellationToken)));

    /// <summary>Grants or renews consent to the current notice; idempotent.</summary>
    [HttpPut]
    [ProducesResponseType<HealthConsentResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status422UnprocessableEntity, "application/problem+json")]
    public async Task<ActionResult<HealthConsentResponse>> Grant(
        [FromBody] GrantHealthConsentRequest request,
        CancellationToken cancellationToken = default)
    {
        try
        {
            return Ok(ToResponse(await consents.GrantAsync(request.Version, cancellationToken)));
        }
        catch (HealthConsentVersionMismatchException)
        {
            return HealthConsentProblems.VersionMismatch(HttpContext, HealthConsentVersionMismatchException.Code);
        }
    }

    /// <summary>
    /// Revokes the consent: the account is deactivated at once, its app and connector sessions end, and the admin
    /// sees it marked for deletion with reason <c>consent_withdrawn</c>. Refused for the last active admin.
    /// </summary>
    [HttpDelete]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict, "application/problem+json")]
    public async Task<IActionResult> Revoke(CancellationToken cancellationToken = default)
    {
        AccountDeletionRequestResult result = await consents.RevokeAsync(cancellationToken);
        return AccountDeletionRequestController.ToResult(this, result);
    }

    private static HealthConsentResponse ToResponse(HealthConsentStatus status) => new(
        status.IsGranted,
        status.Version,
        ToOffset(status.GrantedAtUtc),
        ToOffset(status.RevokedAtUtc),
        HealthConsentPolicy.CurrentVersion);

    private static DateTimeOffset? ToOffset(DateTime? utc) =>
        utc is { } value ? new DateTimeOffset(DateTime.SpecifyKind(value, DateTimeKind.Utc)) : null;
}
