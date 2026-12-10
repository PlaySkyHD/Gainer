using System.ComponentModel;
using Gainer.Core.Training;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>The rest timer presets for warm-up and normal sets and the training presets of the running workout.</summary>
[McpServerToolType]
public sealed class GainerTrainingRestTools(ITrainingRestSettingsQueries settings)
{
    [McpServerTool(Name = "get_training_rest_settings", Title = "Pausenvorgaben", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("The user's rest timer presets in seconds: warmupRestSeconds after a warm-up set and " +
        "normalRestSeconds after any other set. They are the durations the app's rest timer starts with, not measured " +
        "rests; the app records no actual rest times. Two app settings for the placeholders of a running workout come " +
        "with them: suggestionsAsPreviousValues (the app shows Gainer's recommendation from get_training_analysis as " +
        "placeholder instead of the values from last time) and showSuggestionHint (a hint line with the recommendation " +
        "and its reason above the sets); both are settings, not training data. saved=false means the user never " +
        "changed any of them and the defaults (120 and 180 seconds, both switches true) apply; version is 0 then.")]
    public async Task<TrainingRestSettingsResult> GetTrainingRestSettings(CancellationToken cancellationToken = default) =>
        TrainingRestSettingsResult.From(await settings.GetAsync(cancellationToken));
}

/// <summary>Rest presets in seconds and the training presets; <see cref="Saved"/> is false while the defaults apply.</summary>
public sealed record TrainingRestSettingsResult(
    int WarmupRestSeconds,
    int NormalRestSeconds,
    bool SuggestionsAsPreviousValues,
    bool ShowSuggestionHint,
    bool Saved,
    long Version)
{
    public static TrainingRestSettingsResult From(TrainingRestSettingsSnapshot? snapshot) => snapshot is null
        ? new TrainingRestSettingsResult(
            TrainingRestSettingsLimits.DefaultWarmupRestSeconds, TrainingRestSettingsLimits.DefaultNormalRestSeconds,
            true, true, false, 0)
        : new TrainingRestSettingsResult(
            snapshot.WarmupRestSeconds, snapshot.NormalRestSeconds, snapshot.SuggestionsAsPreviousValues,
            snapshot.ShowSuggestionHint, true, snapshot.Version);
}
