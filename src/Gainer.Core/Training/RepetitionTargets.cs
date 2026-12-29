using System.Text.Json.Serialization;

namespace Gainer.Core.Training;

/// <summary>Kinds of a plan entry's repetition target, written as in the app.</summary>
public static class RepetitionTargetTypes
{
    public const string None = "none";
    public const string Range = "range";
}

/// <summary>
/// The repetitions a plan entry aims at (#1349), from–to for every working set. In a save, a missing target keeps the
/// stored one of the entry, while <see cref="None"/> removes it; stored and delivered entries without target carry null.
/// </summary>
public sealed record RepetitionTarget(string Type)
{
    public const int Minimum = 1;
    public const int Maximum = 100;

    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public int? Low { get; init; }

    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public int? High { get; init; }

    public static RepetitionTarget None { get; } = new(RepetitionTargetTypes.None);

    public static RepetitionTarget Range(int low, int high) => new(RepetitionTargetTypes.Range) { Low = low, High = high };

    /// <summary>The stored form: null instead of <see cref="None"/>.</summary>
    public RepetitionTarget? OrNull() => Type == RepetitionTargetTypes.None ? null : this;

    /// <summary>True when the type is known and exactly its values are set and within the bounds.</summary>
    public bool IsValid() => Type switch
    {
        RepetitionTargetTypes.None => Low is null && High is null,
        RepetitionTargetTypes.Range => Low >= Minimum && Low <= High && High <= Maximum,
        _ => false,
    };

    /// <summary>German text, e.g. "Ziel 8–10 Wdh.", with equal bounds "Ziel 8 Wdh.", as in the app.</summary>
    public string Label() => Low == High ? $"Ziel {Low} Wdh." : $"Ziel {Low}–{High} Wdh.";
}
