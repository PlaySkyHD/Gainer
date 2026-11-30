using System.ComponentModel;
using Gainer.Core.Integrations;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>The Strava connection, read only.</summary>
[McpServerToolType]
public sealed class GainerAccountTools(IStravaIntegrationService strava)
{
    [McpServerTool(Name = "get_strava_status", Title = "Strava", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("Whether Strava is connected, the athlete name, whether it needs reconnecting and whether cardio " +
        "and strength workouts are exported.")]
    public async Task<StravaStatus> GetStravaStatus(CancellationToken cancellationToken = default) =>
        await strava.GetStatusAsync(cancellationToken);
}
