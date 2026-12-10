using Gainer.Core.BodyTracking;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;

namespace Gainer.Api.Mcp;

/// <summary>
/// Why the app would suggest recalculating today's calculated target: the reason, the age of the target and the change
/// that triggered it. The app can hide the hint for 14 days on the device; that is not part of this result.
/// </summary>
/// <param name="TargetEffectiveFrom">
/// First day of the calculated target phase; a version that only switches the activity adjustment continues it.
/// </param>
public sealed record RecalculationHintResult(
    RecalculationReason Reason,
    DateOnly TargetEffectiveFrom,
    int AgeDays,
    double? WeightChangeKg,
    int? ExpenditureChangeKcal,
    EnergyDailyActivityLevel? DailyActivityLevel);

/// <summary>
/// Checks the target that applies today with the same data as the app (active body goal, check-ins, personal data and
/// activity suggestions of the signed-in user) and <see cref="RecalculationHints"/>.
/// </summary>
public sealed class RecalculationHintReader(
    IUserProfileQueries profiles,
    IBodyTrackingQueries bodyTracking,
    IActivitySuggestionQueries activities,
    TimeProvider timeProvider)
{
    public async Task<RecalculationHintResult?> ReadAsync(
        NutritionTargetScheduleSnapshot? schedule,
        CancellationToken cancellationToken)
    {
        DateOnly today = McpDates.Today(timeProvider);
        // The suggestions read every workout, so only when there can be a hint.
        if (schedule?.GetEffective(today) is not { Origin: NutritionTargetOrigin.Calculated } target
            || await bodyTracking.GetActiveGoalAsync(cancellationToken) is not { } goal)
        {
            return null;
        }

        IReadOnlyList<DailyCheckInSnapshot> recent = await bodyTracking.GetCheckInsBetweenAsync(
            today.AddDays(1 - RecalculationHints.WeightWindowDays), today, cancellationToken);
        DailyCheckInSnapshot? latest = await bodyTracking.GetLatestCheckInAsync(today, cancellationToken);
        UserProfileValues profile = (await profiles.GetAsync(cancellationToken))?.Values ?? new UserProfileValues();
        // Switching the activity adjustment continues the phase; the age counts from its first day, as in the app.
        DateOnly since = RecalculationHints.CalculatedSince(schedule, target);
        var state = new RecalculationState(
            today,
            new RecalculationTarget(since, target.Origin, target.Derivation),
            new EnergyBodyGoalSnapshot(
                goal.GoalId, goal.Kind, goal.StartWeightKg, goal.TargetWeightKg, goal.StartDate, goal.TargetDate),
            [.. recent.Concat(latest is null ? [] : [latest]).Select(Weight)],
            await activities.GetAsync(today, McpDates.TimeZone, cancellationToken),
            new RecalculationPerson(Sex(profile.Sex), profile.BirthDate, (double?)profile.HeightCm));
        return RecalculationHints.Evaluate(state) is { } hint
            ? new RecalculationHintResult(
                hint.Reason,
                since,
                hint.AgeDays,
                hint.WeightChangeKg,
                hint.ExpenditureChangeKcal,
                hint.DailyActivityLevel)
            : null;
    }

    private static RecalculationWeight Weight(DailyCheckInSnapshot checkIn) =>
        new(checkIn.LocalDate, (double)checkIn.Values.WeightKg);

    private static EnergySex? Sex(ProfileSex? sex) => sex switch
    {
        ProfileSex.Male => EnergySex.Male,
        ProfileSex.Female => EnergySex.Female,
        _ => null,
    };
}
