using System.ComponentModel;
using Gainer.Core.Training;

namespace Gainer.Api.Mcp;

/// <summary>Built-in templates first, then the user's own in the app's order, with the limit and whether zones resolve.</summary>
public sealed record CardioTemplateListResult(
    IReadOnlyList<CardioTemplateResult> Templates,
    int OwnCount,
    int MaxOwn,
    bool ZonesAvailable);

/// <summary>Kind of a phase target.</summary>
public enum CardioTemplateTargetKind
{
    None,
    Zone,
    Bpm,
}

/// <summary>
/// A cardio interval template. <see cref="Version"/> is null for built-in templates, which cannot be changed;
/// <see cref="NeedsZones"/> is true when a phase targets a zone.
/// </summary>
public sealed record CardioTemplateResult(
    string TemplateId,
    string Name,
    bool BuiltIn,
    long? Version,
    int TotalSeconds,
    bool NeedsZones,
    IReadOnlyList<CardioTemplatePhaseResult> Phases)
{
    internal static CardioTemplateResult Own(CardioTemplateSnapshot template) =>
        Create(template.TemplateId.ToString(), template.Name, builtIn: false, template.Version, template.Phases);

    internal static CardioTemplateResult BuiltInTemplate(string templateId, string name, IReadOnlyList<CardioTemplatePhase> phases) =>
        Create(templateId, name, builtIn: true, version: null, phases);

    private static CardioTemplateResult Create(
        string templateId,
        string name,
        bool builtIn,
        long? version,
        IReadOnlyList<CardioTemplatePhase> phases) => new(
        templateId,
        name,
        builtIn,
        version,
        phases.Sum(phase => phase.DurationSeconds),
        phases.Any(phase => phase.Target.Type == CardioTemplateTargetTypes.Zone),
        phases.Select(CardioTemplatePhaseResult.From).ToList());
}

/// <summary>A phase with its target: a zone number (no bpm), a bpm range, or none.</summary>
public sealed record CardioTemplatePhaseResult(
    string Name,
    int DurationSeconds,
    CardioTemplateTargetKind Target,
    int? Zone,
    int? LowBpm,
    int? HighBpm)
{
    internal static CardioTemplatePhaseResult From(CardioTemplatePhase phase) => new(
        phase.Name,
        phase.DurationSeconds,
        phase.Target.Type switch
        {
            CardioTemplateTargetTypes.Zone => CardioTemplateTargetKind.Zone,
            CardioTemplateTargetTypes.Bpm => CardioTemplateTargetKind.Bpm,
            _ => CardioTemplateTargetKind.None,
        },
        phase.Target.Zone,
        phase.Target.LowBpm,
        phase.Target.HighBpm);
}

/// <summary>A phase as an assistant passes it: a zone, a bpm range or neither (no target), never both.</summary>
public sealed record CardioTemplatePhaseInput(
    [property: Description("Phase name, 1 to 60 characters, e.g. „Belastung“.")] string Name,
    [property: Description("Duration in seconds, 30 to 3600.")] int DurationSeconds,
    [property: Description("Heart rate zone 1 to 5; omit for a bpm range or no target.")] int? Zone = null,
    [property: Description("Lower bound of a bpm range, 40 to 229; together with highBpm.")] int? LowBpm = null,
    [property: Description("Upper bound of a bpm range, 41 to 230, above lowBpm.")] int? HighBpm = null);
