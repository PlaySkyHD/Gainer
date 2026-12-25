using System.ComponentModel;
using Gainer.Core.Insights;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>Recovery values per day with the comparison the app shows in its check-in tab.</summary>
[McpServerToolType]
public sealed class GainerRecoveryTools(IRecoveryQueries recovery, TimeProvider timeProvider)
{
    private const int DefaultDays = 7;
    private const int MaximumDays = 31;

    [McpServerTool(Name = "get_recovery", Title = "Erholung", ReadOnly = true, Idempotent = true, OpenWorld = false,
        UseStructuredContent = true)]
    [Description("Sleep, resting heart rate and HRV per local day, oldest first, each compared with the user's own " +
        "average as in the app. The values come from Apple Health when the app opens; sleep entered in a check-in wins " +
        "(source CheckIn, else AppleHealth) and is the time from going to bed to getting up in the night before the " +
        "day. hrvSdnnMs is SDNN of the Apple Watch, the mean during that sleep. Guided measurements stay in " +
        "list_check_ins: they may be RMSSD from a chest strap, which must never be compared with SDNN. Rules " +
        "(recovery-baseline-v1): average = mean of the values of the 28 days before the day, at least 14 needed, " +
        "otherwise status InsufficientData; difference = value minus the rounded average. AboveAverage or BelowAverage " +
        "only when the value is at least one sample standard deviation and at least 30 minutes of sleep, 3 bpm or 10 % " +
        "HRV away from the average, otherwise WithinUsual. NoValue means no data that day, never zero. A higher " +
        "resting heart rate and a lower HRV are the unfavourable directions. When both occur on the same day, " +
        "get_training_analysis holds the weight instead of raising it. The distances and the window are conservative " +
        "Gainer heuristics. There is deliberately no combined readiness score; do not invent one, and do not read " +
        "illness from the values: this is no medical assessment. Defaults to the last 7 days; at most 31 days.")]
    public async Task<RecoveryResult> GetRecovery(
        [Description("First local day (YYYY-MM-DD); default 6 days before through.")] DateOnly? from = null,
        [Description("Last local day (YYYY-MM-DD); default today.")] DateOnly? through = null,
        CancellationToken cancellationToken = default)
    {
        (DateOnly start, DateOnly end) = McpDates.Range(timeProvider, from, through, DefaultDays, MaximumDays);
        IReadOnlyList<RecoveryAssessment> days = await recovery.GetAssessmentsAsync(start, end, cancellationToken);
        return new RecoveryResult(
            InsightAlgorithmVersions.RecoveryBaseline,
            RecoveryBaseline.WindowDays,
            RecoveryBaseline.MinimumDays,
            start,
            end,
            days.Select(ToResult).ToList());
    }

    private static RecoveryDayResult ToResult(RecoveryAssessment day) => new(
        day.Date, day.Sleep, SleepSourceOf(day), day.RestingHeartRate, day.HrvSdnn);

    private static RecoverySleepSource? SleepSourceOf(RecoveryAssessment day)
    {
        if (day.Sleep.Value is null) return null;
        return day.SleepFromCheckIn ? RecoverySleepSource.CheckIn : RecoverySleepSource.AppleHealth;
    }
}

public enum RecoverySleepSource
{
    CheckIn,
    AppleHealth,
}

public sealed record RecoveryResult(
    string AlgorithmVersion,
    int ComparisonWindowDays,
    int MinimumDays,
    DateOnly From,
    DateOnly Through,
    IReadOnlyList<RecoveryDayResult> Days);

/// <summary>Sleep in minutes, resting heart rate in bpm, HRV (SDNN) in ms.</summary>
public sealed record RecoveryDayResult(
    DateOnly Date,
    RecoveryComparison SleepMinutes,
    RecoverySleepSource? SleepSource,
    RecoveryComparison RestingHeartRateBpm,
    RecoveryComparison HrvSdnnMs);
