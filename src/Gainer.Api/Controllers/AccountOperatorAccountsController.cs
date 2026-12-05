using Gainer.Api.Composition;
using Gainer.Api.Security;
using Gainer.Contracts.Security;
using Gainer.Core.Access;
using Gainer.Core.Security;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Gainer.Api.Controllers;

/// <summary>Manages account availability and the admin role without exposing fitness data.</summary>
[ApiController]
[AllowWithoutHealthConsent]
[Authorize(Policy = AccountOperatorAuthorization.PolicyName)]
[Route(ApiConstants.Version1Route + "/account-operator/accounts")]
[ResponseCache(Location = ResponseCacheLocation.None, NoStore = true)]
public sealed class AccountOperatorAccountsController(
    IAccountStatusService accounts,
    IAccountDeletionService deletion,
    IAccountDirectoryService directory,
    IUserContext userContext) : ControllerBase
{
    /// <summary>Lists the Identity metadata required for account management, accounts marked for deletion first.</summary>
    [HttpGet]
    [ProducesResponseType<IReadOnlyList<AccountSummaryResponse>>(StatusCodes.Status200OK)]
    public async Task<ActionResult<IReadOnlyList<AccountSummaryResponse>>> List(
        CancellationToken cancellationToken)
    {
        IReadOnlyList<AccountIdentitySummary> items = await directory.ListAsync(cancellationToken);
        return Ok(items.Select(item => new AccountSummaryResponse(
            item.AccountId,
            item.Email,
            item.IsActive,
            item.IsAccountOperator,
            StatusName(item.Status),
            item.DeletionRequestedAt,
            item.DeletionRequestReason is { } reason ? AccountDeletionRequestReasons.Name(reason) : null)));
    }

    /// <summary>Counts accounts marked for deletion, for the hint the app shows to admins.</summary>
    [HttpGet("deletion-requests/count")]
    [ProducesResponseType<DeletionRequestCountResponse>(StatusCodes.Status200OK)]
    public async Task<ActionResult<DeletionRequestCountResponse>> CountDeletionRequests(
        CancellationToken cancellationToken) =>
        Ok(new DeletionRequestCountResponse(await directory.CountDeletionRequestsAsync(cancellationToken)));

    /// <summary>Activates or deactivates an account and revokes its existing sessions.</summary>
    [HttpPut("{accountId:guid}/status")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound, "application/problem+json")]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict, "application/problem+json")]
    public async Task<IActionResult> SetStatus(
        Guid accountId,
        SetAccountStatusRequest request,
        CancellationToken cancellationToken)
    {
        // An admin who deactivates their own account would lock themselves out.
        if (!request.IsActive && userContext.UserId == accountId)
        {
            return SyncProblemResults.Create(
                HttpContext,
                StatusCodes.Status409Conflict,
                "operator_self_deactivation",
                "An operator cannot deactivate their own account.");
        }

        AccountChangeResult result = await accounts.SetActiveAsync(accountId, request.IsActive, cancellationToken);
        return ToResult(result);
    }

    /// <summary>Grants or revokes the admin role of an active account.</summary>
    [HttpPut("{accountId:guid}/role")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound, "application/problem+json")]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict, "application/problem+json")]
    public async Task<IActionResult> SetRole(
        Guid accountId,
        SetAccountRoleRequest request,
        CancellationToken cancellationToken)
    {
        AccountChangeResult result = await accounts.SetAccountOperatorAsync(
            accountId,
            request.IsAccountOperator,
            cancellationToken);
        return ToResult(result);
    }

    /// <summary>
    /// Deletes a deactivated account with all of its data. Only status codes leave the API; the admin never sees the
    /// account's fitness data.
    /// </summary>
    [HttpDelete("{accountId:guid}")]
    [ProducesResponseType(StatusCodes.Status204NoContent)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status404NotFound, "application/problem+json")]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status409Conflict, "application/problem+json")]
    public async Task<IActionResult> Delete(Guid accountId, CancellationToken cancellationToken)
    {
        if (userContext.UserId == accountId)
        {
            return SyncProblemResults.Create(
                HttpContext,
                StatusCodes.Status409Conflict,
                "operator_self_deletion",
                "An operator cannot delete their own account.");
        }

        AccountDeletionResult result = await deletion.DeleteAsync(accountId, cancellationToken);
        return result switch
        {
            AccountDeletionResult.Deleted => NoContent(),
            AccountDeletionResult.NotFound => NotFound(),
            AccountDeletionResult.NotDeactivated => SyncProblemResults.Create(
                HttpContext,
                StatusCodes.Status409Conflict,
                "account_not_deactivated",
                "Only a deactivated account can be deleted."),
            _ => throw new InvalidOperationException("Unknown account deletion result."),
        };
    }

    private IActionResult ToResult(AccountChangeResult result) => result switch
    {
        AccountChangeResult.Changed => NoContent(),
        AccountChangeResult.NotFound => NotFound(),
        AccountChangeResult.AccountNotActive => SyncProblemResults.Create(
            HttpContext,
            StatusCodes.Status409Conflict,
            "account_not_active",
            "Only active accounts can become or stop being an admin."),
        AccountChangeResult.LastAccountOperator => SyncProblemResults.Create(
            HttpContext,
            StatusCodes.Status409Conflict,
            "last_account_operator",
            "At least one active admin must remain."),
        _ => throw new InvalidOperationException("Unknown account change result."),
    };

    private static string StatusName(AccountLifecycleStatus status) => status switch
    {
        AccountLifecycleStatus.Active => "active",
        AccountLifecycleStatus.Pending => "pending",
        AccountLifecycleStatus.Deactivated => "deactivated",
        _ => throw new InvalidOperationException("Unknown account status."),
    };
}
