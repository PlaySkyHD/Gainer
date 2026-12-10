using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using Gainer.Core.Profile;
using Gainer.Core.Training;

namespace Gainer.Api.Mcp;

/// <summary>
/// Estimates the energy of a workout a connected assistant logs or corrects, like the app (#820): profile, age on the
/// local start day and the latest check-in weight on or before that day (Europe/Berlin).
/// </summary>
public sealed class WorkoutEnergy(IUserProfileQueries profiles, IBodyTrackingQueries bodyTracking)
{
    /// <summary>
    /// Resolves the energy of a workout from <paramref name="startedAtUtc"/> to <paramref name="endedAtUtc"/>.
    /// <paramref name="current"/> keeps energy entered by hand, from the watch or imported; an estimate or missing
    /// energy is calculated anew. Without weight the result has no energy.
    /// </summary>
    public async Task<UnitEnergyValue> ResolveAsync(
        DateTime startedAtUtc, DateTime endedAtUtc, UnitEnergyValue? current, CancellationToken cancellationToken)
    {
        DateOnly day = LocalDays.DateOf(startedAtUtc, McpDates.TimeZone);
        UserProfileValues profile = (await profiles.GetAsync(cancellationToken))?.Values ?? new UserProfileValues();
        DailyCheckInSnapshot? checkIn = await bodyTracking.GetLatestCheckInAsync(day, cancellationToken);
        var person = new UnitEnergyPerson(
            (double?)checkIn?.Values.WeightKg,
            profile.Sex,
            profile.BirthDate is { } birthDate ? UserProfileAge.On(birthDate, day) : null,
            (double?)profile.HeightCm);
        return UnitEnergy.Resolve(new UnitEnergyInput(
            UnitEnergy.StrengthKind, (endedAtUtc - startedAtUtc).TotalSeconds, person, Current: current));
    }
}
