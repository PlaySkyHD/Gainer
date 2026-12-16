namespace Gainer.Core.Nutrition;

/// <summary>MET of one activity per intensity.</summary>
public sealed record EnergyMet(double Light, double Moderate, double High)
{
    public double For(EnergyIntensity intensity) => intensity switch
    {
        EnergyIntensity.Light => Light,
        EnergyIntensity.Moderate => Moderate,
        EnergyIntensity.High => High,
        _ => throw new ArgumentOutOfRangeException(nameof(intensity), intensity, null),
    };
}

/// <summary>
/// Session kinds of the energy calculator with their MET values. The calculator keeps its own list because it knows
/// more kinds than the recorded cardio sessions. Codes in parentheses: 2024 Adult Compendium of Physical Activities.
/// </summary>
public static class EnergyActivityKinds
{
    public const string Strength = "strength";
    public const string IndoorCycling = "IndoorCycling";
    public const string Running = "Running";
    public const string Walking = "Walking";
    public const string Hiking = "Hiking";
    public const string OutdoorCycling = "OutdoorCycling";
    public const string Rowing = "Rowing";
    public const string Elliptical = "Elliptical";
    public const string SkiErgometer = "SkiErgometer";
    public const string StairStepper = "StairStepper";
    public const string Treadmill = "Treadmill";

    private static readonly EnergyMet RowingMet = new(
        Light: 5.0, // 02071
        Moderate: 7.3, // 02070
        High: 11.0); // 02073

    private static readonly EnergyMet EllipticalMet = new(
        Light: 5.0, // Näherung, kein Compendium-Code
        Moderate: 7.0, // Näherung, kein Compendium-Code
        High: 9.0); // Näherung, kein Compendium-Code

    public static IReadOnlyDictionary<string, EnergyMet> Met { get; } = new Dictionary<string, EnergyMet>(StringComparer.Ordinal)
    {
        [Strength] = new(
            Light: 3.5, // 02054
            Moderate: 5.0, // 02052
            High: 6.0), // 02050
        [IndoorCycling] = new(
            Light: 4.0, // 01214
            Moderate: 6.8, // 01224
            High: 10.3), // 01232
        [Running] = new(
            Light: 8.5, // 12030
            Moderate: 9.3, // 12050
            High: 11.8), // 12080
        [Walking] = new(
            Light: 3.0, // 17170
            Moderate: 3.8, // 17190
            High: 4.8), // 17200
        [Hiking] = new(
            Light: 3.8, // 17081
            Moderate: 5.3, // 17082
            High: 6.0), // 17080
        [OutdoorCycling] = new(
            Light: 4.3, // 01015
            Moderate: 7.0, // 01016
            High: 9.0), // 01017
        [Rowing] = RowingMet,
        [Elliptical] = EllipticalMet,
        [SkiErgometer] = RowingMet, // Näherung, kein Compendium-Code (wie Rowing)
        [StairStepper] = EllipticalMet, // Näherung, kein Compendium-Code (wie Elliptical)
        [Treadmill] = new(
            Light: 3.8, // 17190
            Moderate: 4.8, // 17200
            High: 8.5), // 12030
    }.AsReadOnly();
}
