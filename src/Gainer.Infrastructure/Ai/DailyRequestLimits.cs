namespace Gainer.Infrastructure.Ai;

/// <summary>Allowed limits of the AI quotas, shared by the quotas and the readiness checks.</summary>
internal static class DailyRequestLimits
{
    private const int MaximumDailyRequestsPerUser = 1_000;
    private const int MaximumConcurrency = 32;

    /// <summary>Returns the first violated limit without the configured value, or <see langword="null"/>.</summary>
    public static string? FindError(string sectionName, int dailyRequestsPerUser, int maximumConcurrentRequests)
    {
        if (dailyRequestsPerUser is < 1 or > MaximumDailyRequestsPerUser)
            return $"{sectionName} daily request limit is invalid.";
        if (maximumConcurrentRequests is < 1 or > MaximumConcurrency)
            return $"{sectionName} concurrency limit is invalid.";
        return null;
    }
}
