using System.ComponentModel;
using Gainer.Core.BodyTracking;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>
/// Personal data, body goals and daily check-ins (weight, steps, sleep, resting heart rate, HRV) with the daily
/// activity totals from Apple Health.
/// </summary>
[McpServerToolType]
public sealed class GainerBodyTools(
    IBodyTrackingQueries body,
    IDailyActivityQueries activity,
    IUserProfileQueries profiles,
    BodyGoalProgressReader progress,
    TimeProvider timeProvider)
{
    private const int MaximumCheckInDays = 366;

    [McpServerTool(Name = "get_profile", Title = "Persönliche Daten", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("The user's personal data as stored in Gainer: birth date and the age it gives today, height in cm, " +
        "sex for the calorie formulas (Male or Female), maximum and resting heart rate in bpm and the weight unit the " +
        "app shows (Kg or Lb). Every value may be empty; empty means not entered, never estimate it. caffeine holds the " +
        "settings of the caffeine curve as stored (half-life in h, bedtime HH:mm, tolerance in mg; empty when not " +
        "entered) and the values in effect (empty settings mean 5 h, 23:00 and 30 mg). " +
        "missingForCalculator lists the values the calorie calculator still needs.")]
    public async Task<ProfileResult> GetProfile(CancellationToken cancellationToken = default) =>
        ProfileResult.From(await profiles.GetAsync(cancellationToken), McpDates.Today(timeProvider));

    [McpServerTool(Name = "get_body_goals", Title = "Ziele", ReadOnly = true, Idempotent = true, OpenWorld = false,
        UseStructuredContent = true)]
    [Description("The active body goal (bulk, maintain or cut with start and target weight in kg and target date) " +
        "and all earlier, ended goals, newest first. progress: how far the active goal is as of today (current " +
        "weight from the last 30 days, remaining kg, achieved percent, weekly trend since the goal start and the " +
        "verdict OnTrack, TooSlow, WrongDirection, Reached or InsufficientData; computed like the app).")]
    public async Task<BodyGoalsResult> GetBodyGoals(CancellationToken cancellationToken = default) => new(
        await body.GetActiveGoalAsync(cancellationToken) is { } active ? Goal(active) : null,
        (await body.GetGoalHistoryAsync(cancellationToken)).Select(Goal).ToList(),
        await progress.ReadAsync(cancellationToken));

    private static BodyGoalResult Goal(BodyGoalSnapshot goal) => new(
        goal.Kind, goal.StartWeightKg, goal.TargetWeightKg, goal.StartDate, goal.TargetDate, goal.EndedAtUtc);

    [McpServerTool(Name = "list_check_ins", Title = "Check-ins", ReadOnly = true, Idempotent = true, OpenWorld = false,
        UseStructuredContent = true)]
    [Description("Daily check-ins in a range of local days, oldest first: body weight in kg, logged calories and macros, " +
        "steps, sleep minutes, resting heart rate (bpm), resting HRV in ms (RMSSD from a chest strap, or SDNN when " +
        "measured with the Apple Watch; not directly comparable, and the method is not marked per value), body " +
        "fat (percent), lean body " +
        "mass (kg, everything but fat, not muscle mass) and active energy in kcal. Sleep, resting heart rate and HRV " +
        "here are only what the check-in holds; the values Gainer takes from Apple Health on its own, with a comparison " +
        "to the own average, are in get_recovery. Steps and active energy come from " +
        "Apple Health per day, also on days without a weight; such days have weightKg null. When a check-in and " +
        "Apple Health both have steps, the higher value counts. Active energy is a wearable estimate; it changes a " +
        "day's calorie target only through the activity adjustment the user can switch on (get_nutrition_days), never " +
        "the calorie calculator. Days with neither a check-in nor Apple Health data are missing, not zero; a null " +
        "value means no data. Defaults to the last 30 days; at most 366 days.")]
    public async Task<CheckInListResult> ListCheckIns(
        [Description("First local day (YYYY-MM-DD); default 30 days before through.")] DateOnly? from = null,
        [Description("Last local day (YYYY-MM-DD); default today.")] DateOnly? through = null,
        CancellationToken cancellationToken = default)
    {
        (DateOnly start, DateOnly end) = McpDates.Range(timeProvider, from, through, 30, MaximumCheckInDays);
        IReadOnlyList<DailyCheckInSnapshot> checkIns = await body.GetCheckInsBetweenAsync(start, end, cancellationToken);
        IReadOnlyList<DailyActivityDaySnapshot> activityDays = await activity.GetDaysAsync(start, end, cancellationToken);
        Dictionary<DateOnly, DailyCheckInSnapshot> checkInsByDay = checkIns.ToDictionary(item => item.LocalDate);
        Dictionary<DateOnly, DailyActivityDaySnapshot> activityByDay = activityDays.ToDictionary(item => item.LocalDate);
        return new CheckInListResult(start, end, checkInsByDay.Keys
            .Union(activityByDay.Keys)
            .Order()
            .Select(day => Day(day, checkInsByDay.GetValueOrDefault(day), activityByDay.GetValueOrDefault(day)))
            .ToList());
    }

    private static CheckInResult Day(DateOnly day, DailyCheckInSnapshot? checkIn, DailyActivityDaySnapshot? activity)
    {
        DailyCheckInValues? values = checkIn?.Values;
        int? logged = values?.Steps;
        int? imported = activity?.Steps;
        // Steps are never negative, so 0 stands in for a missing source.
        int? steps = logged is null && imported is null ? null : Math.Max(logged ?? 0, imported ?? 0);
        return new CheckInResult(
            day,
            values?.WeightKg,
            values?.CaloriesKcal,
            values?.ProteinGrams,
            values?.CarbohydrateGrams,
            values?.FatGrams,
            steps,
            values?.SleepMinutes,
            values?.RestingHeartRateBpm,
            values?.RestingHrvMs,
            values?.BodyFatPercent,
            values?.LeanBodyMassKg,
            activity?.ActiveEnergyKcal);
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
    /// <summary>The caffeine settings as stored and in effect.</summary>
    public CaffeineSettingsResult Caffeine { get; init; } = CaffeineSettingsResult.From(null);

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
            UserProfileFieldRules.MissingRequired(values))
        {
            Caffeine = CaffeineSettingsResult.From(values.Caffeine),
        };
    }
}

/// <summary>
/// The caffeine settings: the stored values (null when not entered) and those in effect; bedtimes as "HH:mm".
/// </summary>
public sealed record CaffeineSettingsResult(
    decimal? HalfLifeHours,
    string? Bedtime,
    int? ToleranceMilligrams,
    decimal EffectiveHalfLifeHours,
    string EffectiveBedtime,
    int EffectiveToleranceMilligrams)
{
    public static CaffeineSettingsResult From(CaffeineSettingsValues? values)
    {
        EffectiveCaffeineSettings effective = CaffeineSettings.Effective(values);
        return new CaffeineSettingsResult(
            values?.HalfLifeHours,
            values?.Bedtime is { } bedtime ? NutritionMealTimes.Format(bedtime) : null,
            values?.ToleranceMilligrams,
            effective.HalfLifeHours,
            NutritionMealTimes.Format(effective.Bedtime),
            effective.ToleranceMilligrams);
    }
}

/// <summary>The active goal, the ended goals and the progress of the active goal as of today (null without one).</summary>
public sealed record BodyGoalsResult(
    BodyGoalResult? Active,
    IReadOnlyList<BodyGoalResult> History,
    BodyGoalProgressResult? Progress);

public sealed record BodyGoalResult(
    BodyGoalKind Kind,
    decimal StartWeightKg,
    decimal TargetWeightKg,
    DateOnly StartDate,
    DateOnly? TargetDate,
    DateTime? EndedAtUtc);

public sealed record CheckInListResult(DateOnly From, DateOnly Through, IReadOnlyList<CheckInResult> CheckIns);

/// <summary>
/// One local day: the check-in values (null without a check-in) and the Apple Health totals. Steps are the higher of
/// both sources.
/// </summary>
public sealed record CheckInResult(
    DateOnly Date,
    decimal? WeightKg,
    decimal? CaloriesKcal,
    decimal? ProteinGrams,
    decimal? CarbohydrateGrams,
    decimal? FatGrams,
    int? Steps,
    int? SleepMinutes,
    int? RestingHeartRateBpm,
    int? RestingHrvMs,
    decimal? BodyFatPercent,
    decimal? LeanBodyMassKg,
    int? ActiveEnergyKcal);
