using Gainer.Api.Composition;
using Gainer.Api.Security;
using Gainer.Core.Access;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Gainer.Api.Controllers;

/// <summary>
/// Lets the signed-in person ask for the deletion of their own account (App Store Guideline 5.1.1(v)). The account is
/// locked at once; the operator deletes it afterwards. There is no MCP tool for it.
/// </summary>
[ApiController]
[Authorize]
[AllowWithoutHealthConsent]
[Route(ApiConstants.Version1Route + "/account/deletion-request")]
[ResponseCache(Location = ResponseCacheLocation.None, NoStore = true)]
public sealed class AccountDeletionRequestController(IAccountDeletionRequests requests) : ControllerBase
{
    /// <summary>
    /// Deactivates the account of the session, ends its app and connector sessions and marks it with reason
    /// <c>deletion_requested</c>. Refused for the last active admin.
    /// </summary>
    [HttpPost]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict, "application/problem+json")]
    public async Task<IActionResult> Create(CancellationToken cancellationToken = default)
    {
        AccountDeletionRequestResult result = await requests.RequestAsync(
            AccountDeletionRequestReason.DeletionRequested,
            cancellationToken);
        return ToResult(this, result);
    }

    /// <summary>Shared answer of the deletion request and the consent revocation.</summary>
    internal static IActionResult ToResult(ControllerBase controller, AccountDeletionRequestResult result) => result switch
    {
        AccountDeletionRequestResult.Requested => controller.NoContent(),
        AccountDeletionRequestResult.LastAccountOperator => SyncProblemResults.Create(
            controller.HttpContext,
            StatusCodes.Status409Conflict,
            "last_account_operator",
            "At least one active admin must remain."),
        _ => throw new InvalidOperationException("Unknown deletion request result."),
    };
}
