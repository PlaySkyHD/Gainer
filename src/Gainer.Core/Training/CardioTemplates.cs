using System.Text.Json.Serialization;
using Gainer.Core.Mutations;
using Gainer.Core.Security;

namespace Gainer.Core.Training;

/// <summary>Limits of cardio interval templates; the app checks the same values (<c>contracts/fixtures/cardio-templates.json</c>).</summary>
public static class CardioTemplateLimits
{
    public const int MaxTemplates = 50;
    public const int MaxNameLength = 100;
    public const int MaxPhases = 30;
    public const int MaxPhaseNameLength = 60;
    public const int MinPhaseSeconds = 30;
    public const int MaxPhaseSeconds = 3_600;
    public const int MaxTotalSeconds = 4 * 3_600;
    public const int MinZone = 1;
    public const int MaxZone = 5;
    public const int MinBpm = 40;
    public const int MaxBpm = 230;
}

/// <summary>Kinds of a phase target, written as in the app: <c>none</c>, <c>zone</c> or <c>bpm</c>.</summary>
public static class CardioTemplateTargetTypes
{
    public const string None = "none";
    public const string Zone = "zone";
    public const string Bpm = "bpm";
}

/// <summary>
/// Target of a template phase: a heart rate zone 1–5 that the phone resolves to bpm when a session starts, a fixed bpm
/// range, or none. Values that do not belong to the type stay null and are not written, so the JSON matches the app.
/// </summary>
public sealed record CardioTemplateTarget(string Type)
{
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public int? Zone { get; init; }

    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public int? LowBpm { get; init; }

    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)]
    public int? HighBpm { get; init; }

    public static CardioTemplateTarget None { get; } = new(CardioTemplateTargetTypes.None);

    public static CardioTemplateTarget ForZone(int zone) => new(CardioTemplateTargetTypes.Zone) { Zone = zone };

    public static CardioTemplateTarget ForBpm(int lowBpm, int highBpm) =>
        new(CardioTemplateTargetTypes.Bpm) { LowBpm = lowBpm, HighBpm = highBpm };
}

/// <summary>One phase of a template in its order.</summary>
public sealed record CardioTemplatePhase(string Name, int DurationSeconds, CardioTemplateTarget Target);

/// <summary>An own cardio interval template; built-in templates live in <see cref="CardioTemplateBuiltIns"/> only.</summary>
public sealed class CardioTemplate : UserOwnedEntity
{
    public Guid Id { get; init; }
    public string Name { get; set; } = string.Empty;
    public IReadOnlyList<CardioTemplatePhase> Phases { get; set; } = [];
    public DateTime CreatedAtUtc { get; init; }
    public DateTime UpdatedAtUtc { get; set; }
    public long Version { get; set; }
}

public sealed record CardioTemplateSnapshot(
    Guid TemplateId,
    string Name,
    IReadOnlyList<CardioTemplatePhase> Phases,
    DateTime CreatedAtUtc,
    DateTime UpdatedAtUtc,
    long Version) : IResourceSnapshot
{
    public ResourceKey Resource => ResourceKey.Create(ResourceKind.CardioTemplate, TemplateId);
}

/// <summary>Validated, normalized content of a template: the trimmed name and phases.</summary>
public sealed record CardioTemplateDraft
{
    private CardioTemplateDraft(string name, IReadOnlyList<CardioTemplatePhase> phases)
    {
        Name = name;
        Phases = phases;
    }

    public string Name { get; }
    public IReadOnlyList<CardioTemplatePhase> Phases { get; }

    /// <summary>Validates and trims; throws <see cref="CardioTemplateValidationException"/> with field errors.</summary>
    public static CardioTemplateDraft Create(string? name, IReadOnlyList<CardioTemplatePhase?>? phases)
    {
        Dictionary<string, string> errors = CardioTemplateRules.Validate(name, phases);
        if (errors.Count > 0) throw new CardioTemplateValidationException(errors);
        return new CardioTemplateDraft(
            CardioTemplateRules.Trim(name!),
            [.. phases!.Select(phase => phase! with { Name = CardioTemplateRules.Trim(phase.Name) })]);
    }

    /// <summary>Same trimmed name (case-sensitive) and the same phases in the same order.</summary>
    public bool HasContent(string name, IReadOnlyList<CardioTemplatePhase> phases) =>
        string.Equals(Name, name, StringComparison.Ordinal) && Phases.SequenceEqual(phases);
}

/// <summary>Validation of template content, shared by sync and connector writes.</summary>
public static class CardioTemplateRules
{
    /// <summary>Field errors keyed like the JSON fields (<c>name</c>, <c>phases</c>, <c>phases[2].target</c>); empty when valid.</summary>
    public static Dictionary<string, string> Validate(string? name, IReadOnlyList<CardioTemplatePhase?>? phases)
    {
        var errors = new Dictionary<string, string>(StringComparer.Ordinal);
        string trimmed = name is null ? string.Empty : Trim(name);
        if (trimmed.Length is 0 or > CardioTemplateLimits.MaxNameLength)
            errors["name"] = $"Name must contain 1 to {CardioTemplateLimits.MaxNameLength} characters.";
        if (phases is null || phases.Count is 0 or > CardioTemplateLimits.MaxPhases)
        {
            errors["phases"] = $"A template needs 1 to {CardioTemplateLimits.MaxPhases} phases.";
            return errors;
        }

        long totalSeconds = 0;
        for (int index = 0; index < phases.Count; index++)
        {
            ValidatePhase(phases[index], $"phases[{index}]", errors);
            totalSeconds += phases[index]?.DurationSeconds ?? 0;
        }

        if (totalSeconds > CardioTemplateLimits.MaxTotalSeconds)
            errors["phases"] = $"A template can last at most {CardioTemplateLimits.MaxTotalSeconds} seconds.";
        return errors;
    }

    /// <summary>
    /// Trims like the app (Dart <c>String.trim</c>): Unicode white space and the byte order mark U+FEFF, which
    /// <see cref="string.Trim()"/> keeps. A name the server accepts must stay valid when the app reads it.
    /// </summary>
    public static string Trim(string value)
    {
        int start = 0;
        int end = value.Length;
        while (start < end && IsTrimmed(value[start]))
            start++;
        while (end > start && IsTrimmed(value[end - 1]))
            end--;
        return value[start..end];
    }

    private static bool IsTrimmed(char character) => char.IsWhiteSpace(character) || character == '\uFEFF';

    private static void ValidatePhase(CardioTemplatePhase? phase, string key, Dictionary<string, string> errors)
    {
        if (phase is null)
        {
            errors[key] = "The phase is missing.";
            return;
        }

        string phaseName = phase.Name is null ? string.Empty : Trim(phase.Name);
        if (phaseName.Length is 0 or > CardioTemplateLimits.MaxPhaseNameLength)
            errors[$"{key}.name"] = $"A phase name must contain 1 to {CardioTemplateLimits.MaxPhaseNameLength} characters.";
        if (phase.DurationSeconds is < CardioTemplateLimits.MinPhaseSeconds or > CardioTemplateLimits.MaxPhaseSeconds)
        {
            errors[$"{key}.durationSeconds"] =
                $"A phase lasts {CardioTemplateLimits.MinPhaseSeconds} to {CardioTemplateLimits.MaxPhaseSeconds} seconds.";
        }

        if (!IsValidTarget(phase.Target))
            errors[$"{key}.target"] = TargetError;
    }

    private const string TargetError =
        "The target is none, a zone 1 to 5, or a bpm range with 40 <= low < high <= 230, without values of another type.";

    private static bool IsValidTarget(CardioTemplateTarget? target) => target switch
    {
        null => false,
        { Type: CardioTemplateTargetTypes.None, Zone: null, LowBpm: null, HighBpm: null } => true,
        { Type: CardioTemplateTargetTypes.Zone, Zone: { } zone, LowBpm: null, HighBpm: null } =>
            zone is >= CardioTemplateLimits.MinZone and <= CardioTemplateLimits.MaxZone,
        { Type: CardioTemplateTargetTypes.Bpm, Zone: null, LowBpm: { } low, HighBpm: { } high } =>
            low >= CardioTemplateLimits.MinBpm && low < high && high <= CardioTemplateLimits.MaxBpm,
        _ => false,
    };
}

/// <summary>
/// Templates that ship with the app under fixed ids. They are not stored or synchronized; the read tool lists them
/// with the same phases as the app (shared fixture).
/// </summary>
public static class CardioTemplateBuiltIns
{
    public const string Zone2Id = "builtin-zone2-30";
    public const string NorwegianId = "builtin-4x4";

    public static IReadOnlyList<(string Id, string Name, IReadOnlyList<CardioTemplatePhase> Phases)> All { get; } =
    [
        (Zone2Id, "Zone 2 – 30 min", [new CardioTemplatePhase("Zone 2", 1_800, CardioTemplateTarget.ForZone(2))]),
        (NorwegianId, "4×4 (Norwegisch)", Norwegian()),
    ];

    public static bool IsBuiltIn(string? templateId) =>
        All.Any(template => string.Equals(template.Id, templateId?.Trim(), StringComparison.OrdinalIgnoreCase));

    private static CardioTemplatePhase[] Norwegian()
    {
        var work = new CardioTemplatePhase("Belastung", 240, CardioTemplateTarget.ForZone(4));
        var recovery = new CardioTemplatePhase("Erholung", 180, CardioTemplateTarget.ForZone(2));
        return
        [
            new CardioTemplatePhase("Aufwärmen", 600, CardioTemplateTarget.ForZone(2)),
            work, recovery, work, recovery, work, recovery, work,
            new CardioTemplatePhase("Ausfahren", 300, CardioTemplateTarget.ForZone(1)),
        ];
    }
}

public sealed record SaveCardioTemplateMutation : ITypedMutation
{
    private SaveCardioTemplateMutation(MutationMetadata metadata, Guid templateId, long baseVersion, CardioTemplateDraft draft)
    {
        Metadata = metadata;
        TemplateId = templateId;
        BaseVersion = baseVersion;
        Draft = draft;
        Scope = AtomicMutationScope.Create(ResourceVersionExpectation.Create(
            ResourceKey.Create(ResourceKind.CardioTemplate, templateId), baseVersion));
    }

    public MutationMetadata Metadata { get; }
    public AtomicMutationScope Scope { get; }
    public Guid TemplateId { get; }
    public long BaseVersion { get; }
    public CardioTemplateDraft Draft { get; }

    public static SaveCardioTemplateMutation Create(
        MutationMetadata metadata,
        Guid templateId,
        long baseVersion,
        CardioTemplateDraft draft)
    {
        ArgumentNullException.ThrowIfNull(metadata);
        ArgumentNullException.ThrowIfNull(draft);
        if (templateId == Guid.Empty) throw new ArgumentException("Cardio template identifier cannot be empty.", nameof(templateId));
        ArgumentOutOfRangeException.ThrowIfNegative(baseVersion);
        return new SaveCardioTemplateMutation(metadata, templateId, baseVersion, draft);
    }
}

public sealed record DeleteCardioTemplateMutation : ITypedMutation
{
    private DeleteCardioTemplateMutation(MutationMetadata metadata, Guid templateId, long baseVersion)
    {
        Metadata = metadata;
        TemplateId = templateId;
        BaseVersion = baseVersion;
        Scope = AtomicMutationScope.Create(ResourceVersionExpectation.Create(
            ResourceKey.Create(ResourceKind.CardioTemplate, templateId), baseVersion));
    }

    public MutationMetadata Metadata { get; }
    public AtomicMutationScope Scope { get; }
    public Guid TemplateId { get; }
    public long BaseVersion { get; }

    public static DeleteCardioTemplateMutation Create(MutationMetadata metadata, Guid templateId, long baseVersion)
    {
        ArgumentNullException.ThrowIfNull(metadata);
        if (templateId == Guid.Empty) throw new ArgumentException("Cardio template identifier cannot be empty.", nameof(templateId));
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(baseVersion);
        return new DeleteCardioTemplateMutation(metadata, templateId, baseVersion);
    }
}

public interface ICardioTemplateMutationHandler
{
    Task<CardioTemplateSnapshot> SaveAsync(SaveCardioTemplateMutation mutation, CancellationToken cancellationToken = default);
    Task<long> DeleteAsync(DeleteCardioTemplateMutation mutation, CancellationToken cancellationToken = default);
}

/// <summary>Own templates of the session's user, oldest first (creation time, then name, then id).</summary>
public interface ICardioTemplateQueries
{
    Task<IReadOnlyList<CardioTemplateSnapshot>> ListAsync(CancellationToken cancellationToken = default);
    Task<CardioTemplateSnapshot?> FindAsync(Guid templateId, CancellationToken cancellationToken = default);
}

public sealed class CardioTemplateValidationException(IReadOnlyDictionary<string, string> errors)
    : Exception("The cardio template is invalid.")
{
    public IReadOnlyDictionary<string, string> Errors { get; } = errors;
}

public sealed class CardioTemplateConflictException(string message) : Exception(message);

public sealed class CardioTemplateNotFoundException : Exception;
