namespace Gainer.Core.Values;

/// <summary>Represents repetitions in reserve between zero and ten.</summary>
public readonly record struct RepetitionsInReserve
{
    private RepetitionsInReserve(decimal value)
    {
        Value = value;
    }

    /// <summary>Gets the RIR value.</summary>
    public decimal Value { get; }

    /// <summary>Creates a valid RIR value.</summary>
    public static RepetitionsInReserve From(decimal value)
    {
        return TryCreate(value, out RepetitionsInReserve rir)
            ? rir
            : throw new ArgumentOutOfRangeException(nameof(value), "RIR must be between 0 and 10.");
    }

    /// <summary>Attempts to create a valid RIR value.</summary>
    public static bool TryCreate(decimal value, out RepetitionsInReserve rir)
    {
        const decimal minimum = 0m;
        const decimal maximum = 10m;
        bool isValid = value >= minimum && value <= maximum;
        rir = isValid ? new RepetitionsInReserve(value) : default;
        return isValid;
    }
}
