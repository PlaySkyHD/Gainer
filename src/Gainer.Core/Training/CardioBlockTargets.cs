using System.Text.Json.Serialization;

namespace Gainer.Core.Training;

/// <summary>Kinds of a cardio block's target, written as in the app: a template phase's kinds plus <c>template</c>.</summary>
public static class CardioBlockTargetTypes
{
    public const string None = CardioTemplateTargetTypes.None;
    public const string Zone = CardioTemplateTargetTypes.Zone;
    public const string Bpm = CardioTemplateTargetTypes.Bpm;
    public const string Template = "template";
}

/// <summary>
/// What a cardio block aims at (#1186): a heart rate zone 1–5 that the phone resolves to bpm when the session starts, a
/// fixed bpm range, an interval template by its ID (built-in or own), or none. In a save, a missing target keeps the
/// stored one of the block, while <see cref="None"/> removes it; stored and delivered blocks without target carry null.
/// </summary>
public sealed record CardioBlockTarget(string Type)
{
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public int? Zone { get; init; }

    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public int? LowBpm { get; init; }

    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public int? HighBpm { get; init; }

    /// <summary>ID of a built-in template or the GUID of an own one; a weak reference, the template may be gone.</summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public string? TemplateId { get; init; }

    public static CardioBlockTarget None { get; } = new(CardioBlockTargetTypes.None);

    public static CardioBlockTarget ForZone(int zone) => new(CardioBlockTargetTypes.Zone) { Zone = zone };

    public static CardioBlockTarget ForBpm(int lowBpm, int highBpm) =>
        new(CardioBlockTargetTypes.Bpm) { LowBpm = lowBpm, HighBpm = highBpm };

    public static CardioBlockTarget ForTemplate(string templateId) =>
        new(CardioBlockTargetTypes.Template) { TemplateId = templateId };

    /// <summary>The stored form: null instead of <see cref="None"/>.</summary>
    public CardioBlockTarget? OrNull() => Type == CardioBlockTargetTypes.None ? null : this;

    /// <summary>True when the type is known and exactly its values are set and within the bounds of a template target.</summary>
    public bool IsValid()
    {
        bool noZone = Zone is null;
        bool noRange = LowBpm is null && HighBpm is null;
        bool noTemplate = TemplateId is null;
        return Type switch
        {
            CardioBlockTargetTypes.None => noZone && noRange && noTemplate,
            CardioBlockTargetTypes.Zone => noRange && noTemplate &&
                Zone is >= CardioTemplateLimits.MinZone and <= CardioTemplateLimits.MaxZone,
            CardioBlockTargetTypes.Bpm => noZone && noTemplate &&
                LowBpm >= CardioTemplateLimits.MinBpm && LowBpm < HighBpm && HighBpm <= CardioTemplateLimits.MaxBpm,
            CardioBlockTargetTypes.Template => noZone && noRange && IsTemplateId(TemplateId),
            _ => false,
        };
    }

    /// <summary>Own templates only in the hyphenated form, as the app compares and accepts them.</summary>
    private static bool IsTemplateId(string? templateId) =>
        CardioTemplateBuiltIns.IsBuiltIn(templateId) || (Guid.TryParseExact(templateId, "D", out Guid id) && id != Guid.Empty);
}
