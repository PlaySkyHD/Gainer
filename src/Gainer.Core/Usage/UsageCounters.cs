namespace Gainer.Core.Usage;

/// <summary>How often one function was used with one outcome since the last report.</summary>
public sealed record UsageCount(string Area, string Name, string Outcome, long Count, long TotalMilliseconds);

/// <summary>
/// Counts used functions in memory, without the account that used them. The caller passes only names from a fixed set,
/// never text a client sent.
/// </summary>
public sealed class UsageCounters
{
    public const string AssistantArea = "mcp";
    public const string SyncArea = "sync";
    public const string StravaArea = "strava";
    public const string StravaExport = "export";

    public const string Ok = "ok";
    public const string Error = "error";
    public const string Conflict = "conflict";
    public const string Invalid = "invalid";
    public const string Failed = "failed";

    /// <summary>Stands for a name outside the fixed set.</summary>
    public const string UnknownName = "unknown";

    private readonly Lock gate = new();
    private Dictionary<(string Area, string Name, string Outcome), (long Count, double Milliseconds)> counts = [];

    public void Add(string area, string name, string outcome, TimeSpan duration = default)
    {
        lock (gate)
        {
            (long count, double milliseconds) = counts.GetValueOrDefault((area, name, outcome));
            counts[(area, name, outcome)] = (count + 1, milliseconds + duration.TotalMilliseconds);
        }
    }

    /// <summary>Returns the counts since the last call, ordered by name, and starts again at zero.</summary>
    public IReadOnlyList<UsageCount> Take()
    {
        Dictionary<(string Area, string Name, string Outcome), (long Count, double Milliseconds)> taken;
        lock (gate)
        {
            taken = counts;
            counts = [];
        }

        return
        [
            .. taken
                .OrderBy(item => item.Key)
                .Select(item => new UsageCount(
                    item.Key.Area,
                    item.Key.Name,
                    item.Key.Outcome,
                    item.Value.Count,
                    (long)Math.Round(item.Value.Milliseconds))),
        ];
    }
}
