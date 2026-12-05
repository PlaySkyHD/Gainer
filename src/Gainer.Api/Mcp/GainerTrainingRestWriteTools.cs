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

/// <summary>Changes the rest timer presets for assistants with write permission, through the same sync handler as the app.</summary>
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
        "normalRestSeconds after any other set, each 5 to 1800 whole seconds. Give at least one; the other stays. " +
        "These are presets the timer starts with, not measured rests; a rest running on the phone keeps its time. " +
        "Every change needs the user's confirmation: the first call changes nothing and returns a summary and a " +
        "confirmationToken (unless the client asks the user itself); show the summary, and only after the user agrees " +
        "call again with the same arguments and the token. Only on the user's explicit request.")]
    public async Task<WriteResult<TrainingRestSettingsResult>> SetTrainingRestSettings(
        RequestContext<CallToolRequestParams> request,
        [Description("Rest after a warm-up set in seconds (5 to 1800).")] int? warmupRestSeconds = null,
        [Description("Rest after a normal set in seconds (5 to 1800).")] int? normalRestSeconds = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        IReadOnlyDictionary<string, string> errors =
            TrainingRestSettingsValidation.Validate(warmupRestSeconds, normalRestSeconds);
        if (errors.Count > 0)
        {
            throw McpWrites.Invalid(errors);
        }

        TrainingRestSettingsSnapshot? stored = await settings.GetAsync(cancellationToken);
        TrainingRestSettingsResult current = TrainingRestSettingsResult.From(stored);
        int? warmup = warmupRestSeconds == current.WarmupRestSeconds ? null : warmupRestSeconds;
        int? normal = normalRestSeconds == current.NormalRestSeconds ? null : normalRestSeconds;
        if (warmup is null && normal is null)
        {
            return new WriteResult<TrainingRestSettingsResult>(
                WriteStatus.Unchanged, "Die Pausenvorgaben waren schon so.", Result: current);
        }

        long version = current.Version;
        if (confirmations.Check<TrainingRestSettingsResult>(request, UserId(), Operation(version, warmup, normal),
                Question(current, warmup, normal), confirmationToken) is { } pending)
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
                latest?.TrainingRestSettingsId ?? TrainingRestSettingsIdentity.For(UserId()), version, warmup, normal), token);
            return new WriteResult<TrainingRestSettingsResult>(WriteStatus.Done, "Pausenvorgaben gespeichert.",
                Result: TrainingRestSettingsResult.From(saved));
        }, cancellationToken));
    }

    /// <summary>Binds the confirmation to the version and to every changed preset.</summary>
    private static string Operation(long version, int? warmup, int? normal) => string.Join('|',
        version.ToString(CultureInfo.InvariantCulture),
        $"warmup={warmup?.ToString(CultureInfo.InvariantCulture) ?? "-"}",
        $"normal={normal?.ToString(CultureInfo.InvariantCulture) ?? "-"}");

    private static string Question(TrainingRestSettingsResult current, int? warmup, int? normal)
    {
        var changes = new List<string>(2);
        if (warmup is { } newWarmup)
        {
            changes.Add($"Aufwärmen {Duration(current.WarmupRestSeconds)} → {Duration(newWarmup)}");
        }
        if (normal is { } newNormal)
        {
            changes.Add($"Normal {Duration(current.NormalRestSeconds)} → {Duration(newNormal)}");
        }
        return $"Pausenvorgaben ändern: {string.Join(", ", changes)}? Gilt auf allen Geräten ab der nächsten Pause.";
    }

    /// <summary>M:SS as the app's timer shows it.</summary>
    private static string Duration(int seconds) =>
        string.Create(CultureInfo.InvariantCulture, $"{seconds / 60}:{seconds % 60:00}");

    private Guid UserId() => userContext.UserId ?? throw new McpException("No user.");
}
