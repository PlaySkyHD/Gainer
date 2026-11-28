using Gainer.Core.Insights;
using ModelContextProtocol;

namespace Gainer.Api.Mcp;

/// <summary>Period arguments of the statistics tools, case-insensitive; null or blank means threeMonths.</summary>
internal static class McpPeriods
{
    public static TrendPeriod Parse(string? period, bool allowAll)
    {
        TrendPeriod? parsed = (period ?? string.Empty).Trim().ToLowerInvariant() switch
        {
            "" or "threemonths" => TrendPeriod.ThreeMonths,
            "fourweeks" => TrendPeriod.FourWeeks,
            "year" => TrendPeriod.Year,
            "all" when allowAll => TrendPeriod.All,
            _ => null,
        };
        return parsed ?? throw new McpException(allowAll
            ? "period must be fourWeeks, threeMonths, year or all."
            : "period must be fourWeeks, threeMonths or year.");
    }
}
