using Gainer.Api.Composition;
using Gainer.Api.Errors;
using Gainer.Api.Security;
using Gainer.Contracts.Security;
using Gainer.Core.Access;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace Gainer.Api.Controllers;

/// <summary>Activates a pending account through a single-use invitation.</summary>
[ApiController]
[AllowAnonymous]
[Route(ApiConstants.Version1Route + "/auth/invitations")]
[ResponseCache(Location = ResponseCacheLocation.None, NoStore = true)]
public sealed class InvitationAcceptanceController(
    IAccountInvitationService invitations,
    UserManager<AppUser> userManager,
    DeviceSignIn deviceSignIn) : ControllerBase
{
    /// <summary>
    /// Consumes an invitation and sets the invited account's initial password. With <c>startSession</c> the answer
    /// carries the token pair of a new device session, so the app is signed in right away.
    /// </summary>
    [HttpPost("accept")]
    [EnableRateLimiting(ApiConstants.InvitationAcceptRateLimitPolicy)]
    [ProducesResponseType<TokenResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status400BadRequest, "application/problem+json")]
    public async Task<IActionResult> Accept(
        AcceptInvitationRequest request,
        CancellationToken cancellationToken)
    {
        AccountInvitationAcceptance acceptance = await invitations.AcceptAsync(
            request.Token,
            request.Password,
            cancellationToken);
        if (acceptance is not { Result: AccountInvitationAcceptanceResult.Accepted, AccountId: Guid accountId })
        {
            return InvalidInvitation(acceptance.Result);
        }

        if (!request.StartSession)
        {
            return NoContent();
        }

        AppUser user = await userManager.FindByIdAsync(accountId.ToString())
            ?? throw new InvalidOperationException("The accepted account no longer exists.");
        return Ok(await deviceSignIn.StartAsync(user, request.DeviceName, cancellationToken));
    }

    private ObjectResult InvalidInvitation(AccountInvitationAcceptanceResult result)
    {
        var problem = new ProblemDetails
        {
            Status = StatusCodes.Status400BadRequest,
            Title = result == AccountInvitationAcceptanceResult.InvalidPassword
                ? "The password does not meet the account requirements."
                : "The invitation is invalid.",
            Type = ProblemDetailsConfiguration.GetTypeUri(StatusCodes.Status400BadRequest),
        };
        ProblemDetailsConfiguration.AddStableExtensions(HttpContext, problem);
        problem.Extensions["code"] = result == AccountInvitationAcceptanceResult.InvalidPassword
            ? "password_invalid"
            : "invalid_invitation";
        return new ObjectResult(problem)
        {
            StatusCode = StatusCodes.Status400BadRequest,
            ContentTypes = { "application/problem+json" },
        };
    }
}
