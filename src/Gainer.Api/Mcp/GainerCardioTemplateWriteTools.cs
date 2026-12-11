using System.ComponentModel;
using System.Text.Json;
using Gainer.Core.Connectors;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using ModelContextProtocol;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>
/// Creates, changes and deletes the user's own cardio interval templates for connected assistants with write
/// permission. Every write needs an active writer on sync protocol 19, which knows the templates.
/// </summary>
[McpServerToolType]
public sealed class GainerCardioTemplateWriteTools(
    IConnectorWriter writer,
    ICardioTemplateQueries templates,
    ConnectorConfirmations confirmations,
    ConnectorWriteDeduplicator deduplicator,
    IUserContext userContext)
{
    /// <summary>Sync protocol the app needs to merge templates written by an assistant.</summary>
    internal const int Protocol = SyncResourceProtocol.ProtocolNineteen;

    internal const string BuiltInChange =
        "Built-in templates cannot be changed. Save a copy under a new name: call save_cardio_template without templateId.";

    internal const string BuiltInDelete = "Built-in templates cannot be deleted.";

    internal const string NotFound = "No cardio template with this ID; call list_cardio_templates for current IDs.";

    /// <summary>The tool has no <c>again</c>: a deliberate second template with the same content needs another name.</summary>
    internal const string RepeatSummary = "Schon angelegt: Dieselbe Vorlage kam vor weniger als 2 Minuten an und wurde " +
        "nicht erneut gespeichert. Für eine zweite Vorlage mit gleichen Phasen einen anderen Namen wählen.";

    private const string ConfirmHint = " Changing or deleting needs the user's confirmation: the first call changes " +
        "nothing and returns a summary and a confirmationToken (unless the client asks the user itself); show the " +
        "summary, and only after the user agrees call again with the same arguments and the token. Only on the user's " +
        "explicit request.";

    private static readonly JsonSerializerOptions DescribeOptions = new(JsonSerializerDefaults.Web);

    [McpServerTool(Name = "save_cardio_template", Title = "Intervall-Vorlage speichern", ReadOnly = false,
        Destructive = true, Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Creates an own cardio interval template (e.g. 4×4) or changes one. Without templateId it creates one " +
        "without confirmation from name and phases. With templateId (from list_cardio_templates) it changes the name " +
        "and/or the phases: phases replace all stored phases, omitted values stay. Each phase has a name, " +
        "durationSeconds and either a zone 1-5, a bpm range (lowBpm and highBpm) or neither for no target; zone and " +
        "bpm together are an error. Limits: name 1-100 characters, 1-30 phases, phase name 1-60 characters, 30-3600 " +
        "seconds per phase and at most 4 hours in total, bpm 40-230 with lowBpm below highBpm, at most 50 own " +
        "templates. Built-in templates cannot be changed; save a copy under a new name instead. Sessions recorded " +
        "with a template keep their phases." + ConfirmHint)]
    public async Task<WriteResult<CardioTemplateResult>> SaveCardioTemplate(
        RequestContext<CallToolRequestParams> request,
        [Description("ID of an own template to change, from list_cardio_templates; omit to create one.")] string? templateId = null,
        [Description("Name, 1 to 100 characters; required when creating.")] string? name = null,
        [Description("All phases in order; required when creating, replaces the stored phases when changing.")] IReadOnlyList<CardioTemplatePhaseInput>? phases = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        IReadOnlyList<CardioTemplatePhase?>? phaseValues = phases is null ? null : [.. phases.Select(ToPhase)];
        if (templateId is null)
        {
            return await CreateAsync(request, name, phaseValues, cancellationToken);
        }

        if (CardioTemplateBuiltIns.IsBuiltIn(templateId)) throw new McpException(BuiltInChange);
        CardioTemplateSnapshot existing = await FindAsync(templateId, cancellationToken);
        if (name is null && phaseValues is null) throw new McpException("Give a new name or new phases to change the template.");
        CardioTemplateDraft draft = Draft(name ?? existing.Name, phaseValues ?? [.. existing.Phases]);
        if (draft.HasContent(existing.Name, existing.Phases))
        {
            return new WriteResult<CardioTemplateResult>(
                WriteStatus.Unchanged, $"„{existing.Name}“ hat diese Werte schon.", Result: CardioTemplateResult.Own(existing));
        }

        string operation = string.Join('|', existing.TemplateId, existing.Version, Describe(draft));
        if (confirmations.Check<CardioTemplateResult>(request, UserId(), operation,
            $"Intervall-Vorlage „{existing.Name}“ ändern{Changes(existing, draft)}?", confirmationToken) is { } pending)
        {
            return pending;
        }

        return await McpWrites.RunAsync(() => writer.WriteAsync(Protocol, async (session, token) =>
        {
            CardioTemplateSnapshot saved = await session.SaveCardioTemplateAsync(
                existing.TemplateId, existing.Version, draft, token);
            return new WriteResult<CardioTemplateResult>(
                WriteStatus.Done, $"Intervall-Vorlage „{saved.Name}“ gespeichert.", Result: CardioTemplateResult.Own(saved));
        }, cancellationToken));
    }

    [McpServerTool(Name = "delete_cardio_template", Title = "Intervall-Vorlage löschen", ReadOnly = false,
        Destructive = true, Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Deletes an own cardio interval template (ID from list_cardio_templates). Sessions recorded with it " +
        "keep their name and phases; built-in templates cannot be deleted." + ConfirmHint)]
    public async Task<WriteResult<CardioTemplateResult>> DeleteCardioTemplate(
        RequestContext<CallToolRequestParams> request,
        [Description("ID of the own template.")] string templateId,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        if (CardioTemplateBuiltIns.IsBuiltIn(templateId)) throw new McpException(BuiltInDelete);
        CardioTemplateSnapshot existing = await FindAsync(templateId, cancellationToken);
        if (confirmations.Check<CardioTemplateResult>(request, UserId(), $"{existing.TemplateId}|{existing.Version}",
            $"Intervall-Vorlage „{existing.Name}“ löschen? Gespeicherte Einheiten bleiben unverändert.",
            confirmationToken) is { } pending)
        {
            return pending;
        }

        return await McpWrites.RunAsync(() => writer.WriteAsync(Protocol, async (session, token) =>
        {
            await session.DeleteCardioTemplateAsync(existing.TemplateId, existing.Version, token);
            return new WriteResult<CardioTemplateResult>(WriteStatus.Done, $"Intervall-Vorlage „{existing.Name}“ gelöscht.");
        }, cancellationToken));
    }

    private async Task<WriteResult<CardioTemplateResult>> CreateAsync(
        RequestContext<CallToolRequestParams> request,
        string? name,
        IReadOnlyList<CardioTemplatePhase?>? phases,
        CancellationToken cancellationToken)
    {
        CardioTemplateDraft draft = Draft(name, phases);
        // The limit is checked inside the deduplicated call: a repeated call after a successful 50th template is
        // AlreadyDone, not „already has 50“.
        return await deduplicator.RunOnceAsync(request.User, "save_cardio_template", Describe(draft), again: false, async () =>
        {
            if ((await templates.ListAsync(cancellationToken)).Count >= CardioTemplateLimits.MaxTemplates)
            {
                throw new McpException(
                    $"The user already has {CardioTemplateLimits.MaxTemplates} own cardio templates. Delete one first.");
            }

            return await McpWrites.RunAsync(() => writer.WriteAsync(Protocol, async (session, token) =>
            {
                CardioTemplateSnapshot saved = await session.SaveCardioTemplateAsync(Guid.NewGuid(), 0, draft, token);
                return new WriteResult<CardioTemplateResult>(
                    WriteStatus.Done, $"Intervall-Vorlage „{saved.Name}“ angelegt.", Result: CardioTemplateResult.Own(saved));
            }, cancellationToken));
        }, cancellationToken, RepeatSummary);
    }

    /// <summary>An own template; ids that are no GUID, unknown or another user's are all „not found“.</summary>
    private async Task<CardioTemplateSnapshot> FindAsync(string templateId, CancellationToken cancellationToken) =>
        Guid.TryParse(templateId.Trim(), out Guid id) && await templates.FindAsync(id, cancellationToken) is { } template
            ? template
            : throw new McpException(NotFound);

    /// <summary>Validated content; invalid values are reported before any confirmation.</summary>
    private static CardioTemplateDraft Draft(string? name, IReadOnlyList<CardioTemplatePhase?>? phases)
    {
        try
        {
            return CardioTemplateDraft.Create(name, phases);
        }
        catch (CardioTemplateValidationException exception)
        {
            throw McpWrites.Invalid(exception.Errors);
        }
    }

    /// <summary>The target a phase input names; zone and bpm together, or one bpm bound alone, are invalid.</summary>
    private static CardioTemplatePhase? ToPhase(CardioTemplatePhaseInput? input)
    {
        if (input is null) return null;
        if (input.Zone is not null && (input.LowBpm is not null || input.HighBpm is not null))
        {
            throw new McpException("A phase has either a zone or a bpm range, not both.");
        }

        CardioTemplateTarget target = input switch
        {
            { Zone: { } zone } => CardioTemplateTarget.ForZone(zone),
            { LowBpm: null, HighBpm: null } => CardioTemplateTarget.None,
            _ => new CardioTemplateTarget(CardioTemplateTargetTypes.Bpm) { LowBpm = input.LowBpm, HighBpm = input.HighBpm },
        };
        return new CardioTemplatePhase(input.Name, input.DurationSeconds, target);
    }

    private static string Describe(CardioTemplateDraft draft) =>
        JsonSerializer.Serialize(new { draft.Name, draft.Phases }, DescribeOptions);

    /// <summary>The changed parts in German, e.g. „ (Name, Phasen)“.</summary>
    private static string Changes(CardioTemplateSnapshot before, CardioTemplateDraft after)
    {
        var parts = new List<string>();
        if (!string.Equals(before.Name, after.Name, StringComparison.Ordinal)) parts.Add($"Name „{after.Name}“");
        if (!before.Phases.SequenceEqual(after.Phases)) parts.Add($"{after.Phases.Count} Phasen");
        return $" ({string.Join(", ", parts)})";
    }

    private Guid UserId() => userContext.UserId ?? throw new McpException("No user.");
}
