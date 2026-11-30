using System.Security.Claims;
using Microsoft.AspNetCore.Authorization;

namespace Gainer.Api.Security;

/// <summary>
/// Separates tokens of connected assistants from app tokens: a connector token opens only the MCP
/// endpoint, an app token everything else.
/// </summary>
public static class ConnectorAuthorization
{
    /// <summary>The policy of the MCP endpoint.</summary>
    public const string PolicyName = "Connector";

    /// <summary>Claim that marks an access token of a connected assistant.</summary>
    public const string ScopeClaimType = "gainer:scope";

    /// <summary>Value of <see cref="ScopeClaimType"/> for connector tokens.</summary>
    public const string ScopeClaimValue = "connector";

    /// <summary>OAuth scope to read; every connected assistant receives it.</summary>
    public const string ReadScope = "gainer:read";

    /// <summary>OAuth scope to log, change and delete data; granted only when the owner ticks it on the consent page.</summary>
    public const string WriteScope = "gainer:write";

    /// <summary>All scopes, as named in the metadata and in the challenge.</summary>
    public const string SupportedScopes = ReadScope + " " + WriteScope;

    /// <summary>Claim that marks a connector token whose owner allowed writing.</summary>
    public const string WriteClaimType = "gainer:connector_write";

    /// <summary>Value of <see cref="WriteClaimType"/>.</summary>
    public const string WriteClaimValue = "true";

    /// <summary>True when the principal carries a connector token.</summary>
    public static bool IsConnector(ClaimsPrincipal principal) =>
        principal.HasClaim(ScopeClaimType, ScopeClaimValue);

    /// <summary>True when the principal carries a connector token that may write.</summary>
    public static bool CanWrite(ClaimsPrincipal principal) =>
        IsConnector(principal) && principal.HasClaim(WriteClaimType, WriteClaimValue);

    /// <summary>The granted scopes, space separated as in an OAuth token response.</summary>
    public static string GrantedScopes(bool canWrite) => canWrite ? SupportedScopes : ReadScope;

    /// <summary>Requires an authenticated app token, i.e. no connector scope.</summary>
    public static AuthorizationPolicyBuilder RequireAppToken(this AuthorizationPolicyBuilder policy) =>
        policy.RequireAuthenticatedUser().RequireAssertion(context => !IsConnector(context.User));

    /// <summary>Requires an authenticated connector token.</summary>
    public static AuthorizationPolicyBuilder RequireConnectorToken(this AuthorizationPolicyBuilder policy) =>
        policy.RequireAuthenticatedUser().RequireClaim(ScopeClaimType, ScopeClaimValue);
}
