using System.ComponentModel;
using System.Globalization;
using Gainer.Core.Connectors;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using ModelContextProtocol;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>
/// Changes the rest timer presets and training presets for assistants with write permission, through the same sync
/// handler as the app.
/// </summary>
[McpServerToolType]
public sealed class GainerTrainingRestWriteTools(
    IConnectorWriter writer,
    ITrainingRestSettingsQueries settings,
    ConnectorConfirmations confirmations,
    IUserContext userContext)
{
    [McpServerTool(Name = "set_training_rest_settings", Title = "Pausenvorgaben ändern", ReadOnly = false,
        Destructive = true, Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Changes the user's rest timer presets on all devices: warmupRestSeconds after a warm-up set, " +
        "normalRestSeconds after any other set, each 5 to 1800 whole seconds, and the app settings " +
        "suggestionsAsPreviousValues (Gainer's recommendation as placeholder in a running workout) and " +
        "showSuggestionHint (hint line with the recommendation). Give at least one value; the others stay. " +
        "These are presets the timer starts with, not measured rests, and settings, not training data; a rest " +
        "running on the phone keeps its time. " +
        "Every change needs the user's confirmation: the first call changes nothing and returns a summary and a " +
        "confirmationToken (unless the client asks the user itself); show the summary, and only after the user agrees " +
        "call again with the same arguments and the token. Only on the user's explicit request.")]
    public async Task<WriteResult<TrainingRestSettingsResult>> SetTrainingRestSettings(
        RequestContext<CallToolRequestParams> request,
        [Description("Rest after a warm-up set in seconds (5 to 1800).")] int? warmupRestSeconds = null,
        [Description("Rest after a normal set in seconds (5 to 1800).")] int? normalRestSeconds = null,
        [Description("true: the running workout shows Gainer's recommendation as placeholder; false: values from last time.")]
        bool? suggestionsAsPreviousValues = null,
        [Description("true: a hint line with the recommendation and its reason above the sets.")]
        bool? showSuggestionHint = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        IReadOnlyDictionary<string, string> errors = TrainingRestSettingsValidation.Validate(new TrainingRestSettingsChange(
            Guid.Empty, 0, warmupRestSeconds, normalRestSeconds, suggestionsAsPreviousValues, showSuggestionHint));
        if (errors.Count > 0)
        {
            throw McpWrites.Invalid(errors);
        }

        TrainingRestSettingsSnapshot? stored = await settings.GetAsync(cancellationToken);
        TrainingRestSettingsResult current = TrainingRestSettingsResult.From(stored);
        var change = new RestChange(
            warmupRestSeconds == current.WarmupRestSeconds ? null : warmupRestSeconds,
            normalRestSeconds == current.NormalRestSeconds ? null : normalRestSeconds,
            suggestionsAsPreviousValues == current.SuggestionsAsPreviousValues ? null : suggestionsAsPreviousValues,
            showSuggestionHint == current.ShowSuggestionHint ? null : showSuggestionHint);
        if (change.IsEmpty)
        {
            return new WriteResult<TrainingRestSettingsResult>(
                WriteStatus.Unchanged, "Die Pausenvorgaben waren schon so.", Result: current);
        }

        long version = current.Version;
        if (confirmations.Check<TrainingRestSettingsResult>(request, UserId(), Operation(version, change),
                Question(current, change), confirmationToken) is { } pending)
        {
            return pending;
        }

        return await McpWrites.RunAsync(() => writer.WriteAsync(SyncResourceProtocol.ProtocolTwelve, async (session, token) =>
        {
            TrainingRestSettingsSnapshot? latest = await settings.GetAsync(token);
            if ((latest?.Version ?? 0) != version)
            {
                throw new McpException("The rest presets changed in the meantime, for example on the phone; read them " +
                    "again and call again without a token.");
            }

            TrainingRestSettingsSnapshot saved = await session.SaveTrainingRestSettingsAsync(new TrainingRestSettingsChange(
                latest?.TrainingRestSettingsId ?? TrainingRestSettingsIdentity.For(UserId()), version, change.Warmup,
                change.Normal, change.Suggestions, change.Hint), token);
            return new WriteResult<TrainingRestSettingsResult>(WriteStatus.Done, "Pausenvorgaben gespeichert.",
                Result: TrainingRestSettingsResult.From(saved));
        }, cancellationToken));
    }

    /// <summary>Binds the confirmation to the version and to every changed preset and switch.</summary>
    private static string Operation(long version, RestChange change) => string.Join('|',
        version.ToString(CultureInfo.InvariantCulture),
        $"warmup={change.Warmup?.ToString(CultureInfo.InvariantCulture) ?? "-"}",
        $"normal={change.Normal?.ToString(CultureInfo.InvariantCulture) ?? "-"}",
        $"suggestions={Flag(change.Suggestions)}",
        $"hint={Flag(change.Hint)}");

    private static string Flag(bool? value) => value switch
    {
        true => "on",
        false => "off",
        null => "-",
    };

    private static string Question(TrainingRestSettingsResult current, RestChange change)
    {
        var changes = new List<string>(4);
        if (change.Warmup is { } newWarmup)
        {
            changes.Add($"Aufwärmen {Duration(current.WarmupRestSeconds)} → {Duration(newWarmup)}");
        }
        if (change.Normal is { } newNormal)
        {
            changes.Add($"Normal {Duration(current.NormalRestSeconds)} → {Duration(newNormal)}");
        }
        if (change.Suggestions is { } suggestions)
        {
            changes.Add($"Vorschläge als Vorwerte {OnOff(current.SuggestionsAsPreviousValues)} → {OnOff(suggestions)}");
        }
        if (change.Hint is { } hint)
        {
            changes.Add($"Vorschlag-Hinweis {OnOff(current.ShowSuggestionHint)} → {OnOff(hint)}");
        }
        return change.Suggestions is null && change.Hint is null
            ? $"Pausenvorgaben ändern: {string.Join(", ", changes)}? Gilt auf allen Geräten ab der nächsten Pause."
            : $"Trainingsvorgaben ändern: {string.Join(", ", changes)}? Gilt auf allen Geräten.";
    }

    private static string OnOff(bool value) => value ? "an" : "aus";

    /// <summary>M:SS as the app's timer shows it.</summary>
    private static string Duration(int seconds) =>
        string.Create(CultureInfo.InvariantCulture, $"{seconds / 60}:{seconds % 60:00}");

    private Guid UserId() => userContext.UserId ?? throw new McpException("No user.");

    /// <summary>The values that differ from the stored state; null leaves a value unchanged.</summary>
    private sealed record RestChange(int? Warmup, int? Normal, bool? Suggestions, bool? Hint)
    {
        public bool IsEmpty => Warmup is null && Normal is null && Suggestions is null && Hint is null;
    }
}
