using System.Security.Claims;
using Gainer.Core.Access;
using Microsoft.AspNetCore.Authorization;

namespace Gainer.Api.Security;

/// <summary>
/// Requires an active admin, checked against the database on every request. A role claim in the access token would
/// keep a revoked admin in for up to the token's lifetime, so it is not consulted.
/// </summary>
public sealed class AccountOperatorRequirement : IAuthorizationRequirement;

/// <summary>Grants <see cref="AccountOperatorRequirement"/> when the signed-in account is an active admin right now.</summary>
public sealed class AccountOperatorAuthorizationHandler(IAccountDirectoryService directory)
    : AuthorizationHandler<AccountOperatorRequirement>
{
    /// <inheritdoc />
    protected override async Task HandleRequirementAsync(
        AuthorizationHandlerContext context,
        AccountOperatorRequirement requirement)
    {
        if (!Guid.TryParse(context.User.FindFirstValue(ClaimTypes.NameIdentifier), out Guid accountId))
        {
            return;
        }

        CancellationToken cancellationToken = context.Resource is HttpContext http
            ? http.RequestAborted
            : CancellationToken.None;
        if (await directory.IsActiveAccountOperatorAsync(accountId, cancellationToken))
        {
            context.Succeed(requirement);
        }
    }
}
