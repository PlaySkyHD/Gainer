using System.Security.Claims;
using Gainer.Api.Security;
using Gainer.Core.Access;

namespace Gainer.Api.Mcp;

/// <summary>The name of the connected app, as the user sees it under connected apps in Gainer.</summary>
internal static class ConnectorClientNames
{
    /// <summary>
    /// The name of the connector session of <paramref name="user"/>, cut to <paramref name="maximumLength"/>; null without
    /// a session claim or for a session that no longer exists.
    /// </summary>
    public static async Task<string?> NameAsync(
        IDeviceSessionService sessions,
        ClaimsPrincipal? user,
        Guid userId,
        int maximumLength,
        CancellationToken cancellationToken)
    {
        if (!Guid.TryParse(user?.FindFirstValue(GainerIdentityOptions.DeviceSessionClaimType), out Guid sessionId))
        {
            return null;
        }

        IReadOnlyList<ConnectorSessionSummary> connectors = await sessions.ListConnectorsAsync(userId, cancellationToken);
        string? name = connectors.FirstOrDefault(item => item.SessionId == sessionId)?.Name;
        return name is null || name.Length <= maximumLength ? name : name[..maximumLength];
    }
}
