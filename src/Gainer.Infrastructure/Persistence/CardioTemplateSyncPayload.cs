using System.Text.Json;
using Gainer.Core.Sync;
using Gainer.Core.Training;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Payloads of <c>saveCardioTemplate</c> (complete state; base version 0 creates) and <c>deleteCardioTemplate</c>.
/// Phases keep the app form <c>{name, durationSeconds, target: {type, zone | lowBpm, highBpm}}</c>.
/// </summary>
internal static class CardioTemplateSyncPayload
{
    private const string InvalidPayloadCode = "invalid_payload";
    private static readonly JsonSerializerOptions SerializerOptions = new(JsonSerializerDefaults.Web);

    public static (Guid TemplateId, long BaseVersion, CardioTemplateDraft Draft) ParseSave(JsonElement payload)
    {
        SavePayload save = Deserialize<SavePayload>(payload);
        if (save.TemplateId == Guid.Empty) throw Invalid("The cardio template id is missing.");
        if (save.BaseVersion < 0) throw Invalid("The base version is invalid.");
        return (save.TemplateId, save.BaseVersion, CardioTemplateDraft.Create(save.Name, save.Phases));
    }

    public static (Guid TemplateId, long BaseVersion) ParseDelete(JsonElement payload)
    {
        DeletePayload delete = Deserialize<DeletePayload>(payload);
        if (delete.TemplateId == Guid.Empty) throw Invalid("The cardio template id is missing.");
        return delete.BaseVersion > 0
            ? (delete.TemplateId, delete.BaseVersion)
            : throw Invalid("Only a stored cardio template can be deleted.");
    }

    private static T Deserialize<T>(JsonElement payload)
    {
        try
        {
            return payload.Deserialize<T>(SerializerOptions) ?? throw new JsonException("Payload was null.");
        }
        catch (JsonException exception)
        {
            // The serializer message can quote payload content, so it never becomes the client-visible title.
            throw new SyncMutationValidationException(InvalidPayloadCode, "The mutation payload is invalid.", exception);
        }
    }

    private static SyncMutationValidationException Invalid(string message) => new(InvalidPayloadCode, message);

    private sealed record SavePayload(Guid TemplateId, long BaseVersion, string? Name, IReadOnlyList<CardioTemplatePhase?>? Phases);

    private sealed record DeletePayload(Guid TemplateId, long BaseVersion);
}
