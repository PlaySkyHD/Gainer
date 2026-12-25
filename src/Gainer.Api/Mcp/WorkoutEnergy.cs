using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using Gainer.Core.Profile;
using Gainer.Core.Training;

namespace Gainer.Api.Mcp;

/// <summary>
/// Estimates the energy of a workout or cardio session a connected assistant logs or corrects, like the app (#820):
/// profile, age on the local start day and the latest check-in weight on or before that day (Europe/Berlin).
/// </summary>
public sealed class WorkoutEnergy(
    IUserProfileQueries profiles, IBodyTrackingQueries bodyTracking, ICardioSessionQueries cardio)
{
    /// <summary>
    /// Resolves the energy of a workout from <paramref name="startedAtUtc"/> to <paramref name="endedAtUtc"/>.
    /// <paramref name="current"/> keeps energy entered by hand, from the watch or imported; an estimate or missing
    /// energy is calculated anew, without the active time of cardio sessions in the same period. Without weight the
    /// result has no energy.
    /// </summary>
    public async Task<UnitEnergyValue> ResolveAsync(
        DateTime startedAtUtc, DateTime endedAtUtc, UnitEnergyValue? current, CancellationToken cancellationToken)
    {
        UnitEnergyPerson person = await PersonAsync(startedAtUtc, cancellationToken);
        double activeSeconds = StrengthActiveTime.Seconds(
            startedAtUtc, endedAtUtc, await cardio.PeriodsAsync(startedAtUtc, endedAtUtc, cancellationToken));
        return UnitEnergy.Resolve(new UnitEnergyInput(UnitEnergy.StrengthKind, activeSeconds, person, Current: current));
    }

    /// <summary>
    /// Resolves the energy of a cardio session like the app's <c>resolvedEnergy</c>: its energy, method and algorithm
    /// are the current energy, the estimate uses the activity type, the active time without pauses, power, distance,
    /// incline and the heart rate series.
    /// </summary>
    public async Task<UnitEnergyValue> ResolveCardioAsync(CardioSessionValues session, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(session);
        UnitEnergyPerson person = await PersonAsync(session.StartedAtUtc, cancellationToken);
        double activeSeconds = CardioPauses.ActiveDuration(session.StartedAtUtc, session.EndedAtUtc, session.Pauses).TotalSeconds;
        var values = new UnitEnergyCardio(
            (double?)session.AveragePowerWatts,
            (double?)session.DistanceKm,
            session.SampleIntervalSeconds,
            session.HeartRateBpm,
            session.Pauses,
            (double?)session.InclinePercent);
        return UnitEnergy.Resolve(new UnitEnergyInput(
            session.ActivityType,
            activeSeconds,
            person,
            values,
            new UnitEnergyValue(session.EnergyKcal, session.EnergyMethod, session.EnergyAlgorithm)));
    }

    private async Task<UnitEnergyPerson> PersonAsync(DateTime startedAtUtc, CancellationToken cancellationToken)
    {
        DateOnly day = LocalDays.DateOf(startedAtUtc, McpDates.TimeZone);
        UserProfileValues profile = (await profiles.GetAsync(cancellationToken))?.Values ?? new UserProfileValues();
        DailyCheckInSnapshot? checkIn = await bodyTracking.GetLatestCheckInAsync(day, cancellationToken);
        return new UnitEnergyPerson(
            (double?)checkIn?.Values.WeightKg,
            profile.Sex,
            profile.BirthDate is { } birthDate ? UserProfileAge.On(birthDate, day) : null,
            (double?)profile.HeightCm);
    }
}
