using System.ComponentModel;
using Gainer.Core.BodyTracking;
using Gainer.Core.Profile;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>
/// Personal data, body goals and daily check-ins (weight, steps, sleep, resting heart rate, HRV, body fat, lean mass).
/// </summary>
[McpServerToolType]
public sealed class GainerBodyTools(IBodyTrackingQueries body, IUserProfileQueries profiles, TimeProvider timeProvider)
{
    private const int MaximumCheckInDays = 366;

    [McpServerTool(Name = "get_profile", Title = "Persönliche Daten", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("The user's personal data as stored in Gainer: birth date and the age it gives today, height in cm, " +
        "sex for the calorie formulas (Male or Female), maximum and resting heart rate in bpm and the weight unit the " +
        "app shows (Kg or Lb). Every value may be empty; empty means not entered, never estimate it. " +
        "missingForCalculator lists the values the calorie calculator still needs.")]
    public async Task<ProfileResult> GetProfile(CancellationToken cancellationToken = default) =>
        ProfileResult.From(await profiles.GetAsync(cancellationToken), McpDates.Today(timeProvider));

    [McpServerTool(Name = "get_body_goals", Title = "Ziele", ReadOnly = true, Idempotent = true, OpenWorld = false,
        UseStructuredContent = true)]
    [Description("The active body goal (bulk, maintain or cut with start and target weight in kg and target date) " +
        "and all earlier, ended goals, newest first.")]
    public async Task<BodyGoalsResult> GetBodyGoals(CancellationToken cancellationToken = default) => new(
        await body.GetActiveGoalAsync(cancellationToken) is { } active ? Goal(active) : null,
        (await body.GetGoalHistoryAsync(cancellationToken)).Select(Goal).ToList());

    private static BodyGoalResult Goal(BodyGoalSnapshot goal) => new(
        goal.Kind, goal.StartWeightKg, goal.TargetWeightKg, goal.StartDate, goal.TargetDate, goal.EndedAtUtc);

    [McpServerTool(Name = "list_check_ins", Title = "Check-ins", ReadOnly = true, Idempotent = true, OpenWorld = false,
        UseStructuredContent = true)]
    [Description("Daily check-ins in a range of local days, oldest first: body weight in kg, logged calories and macros, " +
        "steps, sleep minutes, resting heart rate (bpm), resting HRV (RMSSD in ms), body fat in percent and lean body " +
        "mass in kg (both usually from a smart scale via Apple Health). Days without a check-in are missing, not zero; " +
        "a value the day did not measure is null, never zero. Defaults to the last 30 days; at most 366 days.")]
    public async Task<CheckInListResult> ListCheckIns(
        [Description("First local day (YYYY-MM-DD); default 30 days before through.")] DateOnly? from = null,
        [Description("Last local day (YYYY-MM-DD); default today.")] DateOnly? through = null,
        CancellationToken cancellationToken = default)
    {
        (DateOnly start, DateOnly end) = McpDates.Range(timeProvider, from, through, 30, MaximumCheckInDays);
        IReadOnlyList<DailyCheckInSnapshot> items = await body.GetCheckInsBetweenAsync(start, end, cancellationToken);
        return new CheckInListResult(start, end, items
            .Select(item => new CheckInResult(
                item.LocalDate,
                item.Values.WeightKg,
                item.Values.CaloriesKcal,
                item.Values.ProteinGrams,
                item.Values.CarbohydrateGrams,
                item.Values.FatGrams,
                item.Values.Steps,
                item.Values.SleepMinutes,
                item.Values.RestingHeartRateBpm,
                item.Values.RestingHrvMs,
                item.Values.BodyFatPercent,
                item.Values.LeanBodyMassKg))
            .ToList());
    }
}

/// <summary>The personal data; <see cref="Saved"/> is false before anything was entered.</summary>
public sealed record ProfileResult(
    bool Saved,
    DateOnly? BirthDate,
    int? AgeYears,
    decimal? HeightCm,
    ProfileSex? Sex,
    int? MaxHeartRateBpm,
    int? RestingHeartRateBpm,
    ProfileWeightUnit? WeightUnit,
    IReadOnlyList<string> MissingForCalculator)
{
    public static ProfileResult From(UserProfileSnapshot? profile, DateOnly today)
    {
        UserProfileValues values = profile?.Values ?? new UserProfileValues();
        return new ProfileResult(
            profile is not null,
            values.BirthDate,
            values.BirthDate is { } birthDate ? UserProfileAge.On(birthDate, today) : null,
            values.HeightCm,
            values.Sex,
            values.MaxHeartRateBpm,
            values.RestingHeartRateBpm,
            values.WeightUnit,
            UserProfileFieldRules.MissingRequired(values));
    }
}

public sealed record BodyGoalsResult(BodyGoalResult? Active, IReadOnlyList<BodyGoalResult> History);

public sealed record BodyGoalResult(
    BodyGoalKind Kind,
    decimal StartWeightKg,
    decimal TargetWeightKg,
    DateOnly StartDate,
    DateOnly? TargetDate,
    DateTime? EndedAtUtc);

public sealed record CheckInListResult(DateOnly From, DateOnly Through, IReadOnlyList<CheckInResult> CheckIns);

public sealed record CheckInResult(
    DateOnly Date,
    decimal WeightKg,
    decimal? CaloriesKcal,
    decimal? ProteinGrams,
    decimal? CarbohydrateGrams,
    decimal? FatGrams,
    int? Steps,
    int? SleepMinutes,
    int? RestingHeartRateBpm,
    int? RestingHrvMs,
    decimal? BodyFatPercent,
    decimal? LeanBodyMassKg);
