using Gainer.Core.Nutrition;
using Gainer.Core.Profile;

namespace Gainer.Core.Training;

/// <summary>Methods of the active energy of a training unit (workout or cardio session), in order of precedence.</summary>
public static class UnitEnergyMethods
{
    public const string Manual = "manual";
    public const string Watch = "watch";
    public const string Imported = "imported";
    public const string Power = "power";
    public const string HeartRate = "heartRate";
    public const string Speed = "speed";
    public const string Met = "met";

    public const int MaximumLength = 16;

    public static IReadOnlyList<string> Known { get; } = [Manual, Watch, Imported, Power, HeartRate, Speed, Met];

    public static bool IsKnown(string? value) => value is not null && Known.Contains(value, StringComparer.Ordinal);

    /// <summary>True for the methods <see cref="UnitEnergy"/> estimates; the others are measured or entered.</summary>
    public static bool IsEstimate(string? value) => value is Power or HeartRate or Speed or Met;

    /// <summary>
    /// True for measured or entered energy; a share page without body weight treats every other method as an
    /// estimate, even one it does not know (#943).
    /// </summary>
    public static bool IsMeasured(string? value) => value is Manual or Watch or Imported;
}

/// <summary>Energy, method and algorithm of a unit; all null without energy.</summary>
public sealed record UnitEnergyValue(decimal? EnergyKcal, string? Method, string? Algorithm)
{
    public static UnitEnergyValue None { get; } = new(null, null, null);
}

/// <summary>Body values for the estimate: weight from the latest check-in, sex, age and height from the profile.</summary>
public sealed record UnitEnergyPerson(double? WeightKg, ProfileSex? Sex, int? AgeYears, double? HeightCm);

/// <summary>
/// Cardio values for the estimate; the heart rate series starts at the session start. <paramref name="InclinePercent"/>
/// is the average treadmill incline in percent (null without one).
/// </summary>
public sealed record UnitEnergyCardio(
    double? AveragePowerWatts,
    double? DistanceKm,
    int SampleIntervalSeconds,
    IReadOnlyList<int> HeartRateBpm,
    IReadOnlyList<CardioPauseValues>? Pauses,
    double? InclinePercent = null);

/// <summary>
/// Input of <see cref="UnitEnergy.Resolve"/>: <paramref name="Kind"/> is <see cref="UnitEnergy.StrengthKind"/> or a
/// cardio activity type, <paramref name="ActiveSeconds"/> the time without pauses and <paramref name="Current"/> the
/// stored energy.
/// </summary>
public sealed record UnitEnergyInput(
    string Kind,
    double ActiveSeconds,
    UnitEnergyPerson Person,
    UnitEnergyCardio? Cardio = null,
    UnitEnergyValue? Current = null);

/// <summary>
/// Active energy of a training unit <c>unit-energy-v1</c>, a pure function. The app computes the same in
/// unit_energy.dart; both are checked against contracts/fixtures/unit-energy.json. It calculates in double like Dart,
/// in the same order of operations, and rounds only the result (half away from zero), capped at 20,000 kcal. The net
/// rule is the one of the energy calculator: hours · max(0, gross per hour − basal metabolic rate / 24).
/// </summary>
public static class UnitEnergy
{
    public const string AlgorithmVersion = "unit-energy-v1";
    public const string StrengthKind = "strength";
    public const int MaximumAlgorithmLength = 32;

    /// <summary>Upper bound of a unit's energy, as for cardio sessions.</summary>
    public const int MaximumKcal = 20_000;

    /// <summary>
    /// The stored energy when it is entered, measured or imported; otherwise the first estimate that applies, or
    /// none without body weight or active time.
    /// </summary>
    public static UnitEnergyValue Resolve(UnitEnergyInput input)
    {
        ArgumentNullException.ThrowIfNull(input);
        if (input.Current is { EnergyKcal: { } kcal, Method: { } method } && !UnitEnergyMethods.IsEstimate(method) &&
            UnitEnergyMethods.IsKnown(method))
        {
            return new UnitEnergyValue(kcal, method, null);
        }
        return Estimate(input);
    }

    private static UnitEnergyValue Estimate(UnitEnergyInput input)
    {
        if (input.Person.WeightKg is not { } weightKg || !(weightKg > 0) || !(input.ActiveSeconds > 0))
        {
            return UnitEnergyValue.None;
        }

        double hours = input.ActiveSeconds / 3600;
        double basalPerHour = BasalPerHour(input.Person, weightKg);
        (double grossPerHour, string method) = Gross(input, weightKg);
        double net = hours * Math.Max(0, grossPerHour - basalPerHour);
        int kcal = Math.Min(MaximumKcal, (int)Math.Round(net, MidpointRounding.AwayFromZero));
        return new UnitEnergyValue(kcal, method, AlgorithmVersion);
    }

    /// <summary>Mifflin-St Jeor (Mifflin 1990) per hour; without sex, age or height 1 kcal per kg and hour (1 MET).</summary>
    private static double BasalPerHour(UnitEnergyPerson person, double weightKg)
    {
        if (person is not { Sex: { } sex, AgeYears: { } age, HeightCm: { } height })
        {
            return weightKg;
        }
        double basal = (10 * weightKg) + (6.25 * height) - (5 * age) + (sex == ProfileSex.Male ? 5 : -161);
        return basal / 24;
    }

    private static (double GrossPerHour, string Method) Gross(UnitEnergyInput input, double weightKg)
    {
        if (input.Kind != StrengthKind && input.Cardio is { } cardio)
        {
            if (PowerPerHour(input.Kind, cardio, weightKg) is { } power) return (power, UnitEnergyMethods.Power);
            if (HeartRatePerHour(input, cardio, weightKg) is { } heartRate) return (heartRate, UnitEnergyMethods.HeartRate);
            if (SpeedPerHour(input, cardio, weightKg) is { } speed) return (speed, UnitEnergyMethods.Speed);
        }
        return (MetFor(input.Kind) * weightKg, UnitEnergyMethods.Met);
    }

    /// <summary>
    /// ACSM leg ergometry (ACSM's Guidelines for Exercise Testing and Prescription, 11th ed. 2021, metabolic
    /// calculations): VO2 = 1.8 · work rate (kg·m·min⁻¹) / kg + 7 ml·kg⁻¹·min⁻¹, valid for 300 to 1,200 kg·m·min⁻¹,
    /// i.e. 50 to 200 W. Only the indoor bike; rowing and ski ergometers have no ACSM equation.
    /// </summary>
    private static double? PowerPerHour(string kind, UnitEnergyCardio cardio, double weightKg)
    {
        if (kind != CardioActivityTypes.IndoorCycling || cardio.AveragePowerWatts is not { } watts ||
            watts is < 50 or > 200)
        {
            return null;
        }
        double vo2 = (1.8 * (watts * 6.12) / weightKg) + 7;
        return OxygenPerHour(vo2, weightKg);
    }

    /// <summary>
    /// Keytel et al. 2005 (J Sports Sci 23(3):289–297, doi 10.1080/02640410470001730089), equation without VO2max in
    /// kJ·min⁻¹: men −55.0969 + 0.6309·HR + 0.1988·kg + 0.2017·age, women −20.4022 + 0.4472·HR − 0.1263·kg + 0.074·age.
    /// Negative values count as 0; missing values count with the mean of the valid ones. Needs sex, age and heart rate
    /// in at least 80 % of the active time; never for strength workouts (outside the steady exercise the study tested).
    /// </summary>
    private static double? HeartRatePerHour(UnitEnergyInput input, UnitEnergyCardio cardio, double weightKg)
    {
        if (input.Person is not { Sex: { } sex, AgeYears: { } age } || cardio.SampleIntervalSeconds <= 0)
        {
            return null;
        }

        double sum = 0;
        int valid = 0;
        for (int i = 0; i < cardio.HeartRateBpm.Count; i++)
        {
            int bpm = cardio.HeartRateBpm[i];
            if (bpm <= 0 || CardioPauses.IsPaused(cardio.Pauses, i * cardio.SampleIntervalSeconds)) continue;
            double kilojoulesPerMinute = sex == ProfileSex.Male
                ? -55.0969 + (0.6309 * bpm) + (0.1988 * weightKg) + (0.2017 * age)
                : -20.4022 + (0.4472 * bpm) - (0.1263 * weightKg) + (0.074 * age);
            sum += Math.Max(0, kilojoulesPerMinute);
            valid++;
        }

        // At least 80 % of the active time, compared without division: valid · interval · 5 ≥ active · 4.
        if (valid == 0 || (double)valid * cardio.SampleIntervalSeconds * 5 < input.ActiveSeconds * 4)
        {
            return null;
        }
        return sum / valid / 4.184 * 60;
    }

    /// <summary>
    /// ACSM walking (50 to 100 m·min⁻¹, VO2 = 0.1·v + 1.8·v·G + 3.5) and running (from 134 m·min⁻¹,
    /// VO2 = 0.2·v + 0.9·v·G + 3.5), speed v from the distance over the active time; in between and outside no estimate.
    /// The grade G is the incline / 100 on the treadmill (0 without one) and 0 for walking and running outdoors.
    /// </summary>
    private static double? SpeedPerHour(UnitEnergyInput input, UnitEnergyCardio cardio, double weightKg)
    {
        if (input.Kind is not (CardioActivityTypes.Walking or CardioActivityTypes.Running or CardioActivityTypes.Treadmill) ||
            cardio.DistanceKm is not { } distanceKm || !(distanceKm > 0))
        {
            return null;
        }
        double grade = input.Kind == CardioActivityTypes.Treadmill && cardio.InclinePercent is { } incline ? incline / 100 : 0;
        double metersPerMinute = distanceKm * 1000 / (input.ActiveSeconds / 60);
        double? vo2 = metersPerMinute switch
        {
            >= 50 and <= 100 => (0.1 * metersPerMinute) + (1.8 * metersPerMinute * grade) + 3.5,
            >= 134 => (0.2 * metersPerMinute) + (0.9 * metersPerMinute * grade) + 3.5,
            _ => null,
        };
        return vo2 is { } oxygen ? OxygenPerHour(oxygen, weightKg) : null;
    }

    /// <summary>Gross kcal per hour of an oxygen uptake in ml·kg⁻¹·min⁻¹ at 5 kcal per litre.</summary>
    private static double OxygenPerHour(double vo2, double weightKg) => vo2 * weightKg / 1000 * 5 * 60;

    /// <summary>
    /// Strength 3.5 MET (2024 Compendium 02054, multiple exercises, 8–15 repetitions); cardio the moderate MET of the
    /// energy calculator (Herrmann et al. 2024, doi 10.1016/j.jshs.2023.10.010).
    /// </summary>
    private static double MetFor(string kind)
    {
        if (kind == StrengthKind || !EnergyActivityKinds.Met.TryGetValue(kind, out EnergyMet? met))
        {
            return EnergyActivityKinds.Met[EnergyActivityKinds.Strength].Light;
        }
        return met.Moderate;
    }
}

/// <summary>Checks the energy fields a client sends with a workout or cardio session (#820).</summary>
public static class UnitEnergyValidation
{
    public const string EnergyKcalKey = "EnergyKcal";
    public const string EnergyMethodKey = "EnergyMethod";
    public const string EnergyAlgorithmKey = "EnergyAlgorithm";

    /// <summary>
    /// Energy 0 to 20,000, a known method that comes only with energy and an algorithm of at most 32 characters that
    /// every estimate carries. Energy without method (an outbox entry from before the update) gets
    /// <paramref name="impliedMethod"/>, like the migration; the algorithm stays only with estimates. Errors go to
    /// <paramref name="errors"/>.
    /// </summary>
    public static UnitEnergyValue Normalize(
        UnitEnergyValue value, string impliedMethod, IDictionary<string, string> errors)
    {
        ArgumentNullException.ThrowIfNull(value);
        ArgumentNullException.ThrowIfNull(errors);
        if (value.EnergyKcal is < 0m or > UnitEnergy.MaximumKcal)
        {
            errors[EnergyKcalKey] = $"The energy must be between 0 and {UnitEnergy.MaximumKcal} kcal.";
        }
        if (value.Method is { } method && !UnitEnergyMethods.IsKnown(method))
        {
            errors[EnergyMethodKey] = "The energy method is unknown.";
        }
        else if (value.Method is not null && value.EnergyKcal is null)
        {
            errors[EnergyMethodKey] = "An energy method needs an energy.";
        }
        if (value.Algorithm?.Length > UnitEnergy.MaximumAlgorithmLength)
        {
            errors[EnergyAlgorithmKey] = $"The energy algorithm cannot exceed {UnitEnergy.MaximumAlgorithmLength} characters.";
        }
        else if (value.Method is { } estimated && UnitEnergyMethods.IsEstimate(estimated) &&
                 string.IsNullOrWhiteSpace(value.Algorithm))
        {
            errors[EnergyAlgorithmKey] = "An estimated energy needs its algorithm.";
        }

        if (value.EnergyKcal is null) return UnitEnergyValue.None;
        string resolved = value.Method ?? impliedMethod;
        return new UnitEnergyValue(
            value.EnergyKcal, resolved, UnitEnergyMethods.IsEstimate(resolved) ? NormalizeAlgorithm(value.Algorithm) : null);
    }

    private static string? NormalizeAlgorithm(string? algorithm) =>
        string.IsNullOrWhiteSpace(algorithm) ? null : algorithm.Trim();
}
