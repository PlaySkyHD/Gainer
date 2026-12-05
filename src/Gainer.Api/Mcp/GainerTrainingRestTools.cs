using System.ComponentModel;
using Gainer.Core.Training;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>The rest timer presets for warm-up and normal sets, as the app's timer uses them.</summary>
[McpServerToolType]
public sealed class GainerTrainingRestTools(ITrainingRestSettingsQueries settings)
{
    [McpServerTool(Name = "get_training_rest_settings", Title = "Pausenvorgaben", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("The user's rest timer presets in seconds: warmupRestSeconds after a warm-up set and " +
        "normalRestSeconds after any other set. They are the durations the app's rest timer starts with, not measured " +
        "rests; the app records no actual rest times. saved=false means the user never changed them and the defaults " +
        "(120 and 180 seconds) apply; version is 0 then.")]
    public async Task<TrainingRestSettingsResult> GetTrainingRestSettings(CancellationToken cancellationToken = default) =>
        TrainingRestSettingsResult.From(await settings.GetAsync(cancellationToken));
}

/// <summary>Rest presets in seconds; <see cref="Saved"/> is false while the defaults apply.</summary>
public sealed record TrainingRestSettingsResult(int WarmupRestSeconds, int NormalRestSeconds, bool Saved, long Version)
{
    public static TrainingRestSettingsResult From(TrainingRestSettingsSnapshot? snapshot) => snapshot is null
        ? new TrainingRestSettingsResult(
            TrainingRestSettingsLimits.DefaultWarmupRestSeconds, TrainingRestSettingsLimits.DefaultNormalRestSeconds, false, 0)
        : new TrainingRestSettingsResult(snapshot.WarmupRestSeconds, snapshot.NormalRestSeconds, true, snapshot.Version);
}
