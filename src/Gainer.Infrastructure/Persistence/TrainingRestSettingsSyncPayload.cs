using System.Text.Json;
using Gainer.Core.Sync;
using Gainer.Core.Training;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Payload of <c>saveTrainingRestSettings</c>: <c>trainingRestSettingsId</c>, <c>baseVersion</c> and the presets that
/// change. Read from the raw JSON so that a missing preset (unchanged) differs from <c>null</c> (rejected); unknown
/// properties, wrong types and fractional seconds are rejected as well.
/// </summary>
internal sealed record TrainingRestSettingsSyncPayload(
    Guid TrainingRestSettingsId,
    long BaseVersion,
    int? WarmupRestSeconds,
    int? NormalRestSeconds)
{
    private const string InvalidPayloadCode = "invalid_payload";
    private const string IdProperty = "trainingRestSettingsId";
    private const string BaseVersionProperty = "baseVersion";
    private const string WarmupProperty = "warmupRestSeconds";
    private const string NormalProperty = "normalRestSeconds";

    public TrainingRestSettingsChange ToChange() =>
        new(TrainingRestSettingsId, BaseVersion, WarmupRestSeconds, NormalRestSeconds);

    public static TrainingRestSettingsSyncPayload Parse(JsonElement payload)
    {
        if (payload.ValueKind != JsonValueKind.Object) throw Invalid("The rest settings payload must be an object.");
        Guid? id = null;
        long? baseVersion = null;
        int? warmup = null;
        int? normal = null;
        foreach (JsonProperty property in payload.EnumerateObject())
        {
            switch (property.Name)
            {
                case IdProperty:
                    id = Id(property.Value);
                    break;
                case BaseVersionProperty:
                    baseVersion = Version(property.Value);
                    break;
                case WarmupProperty:
                    warmup = Seconds(property.Value);
                    break;
                case NormalProperty:
                    normal = Seconds(property.Value);
                    break;
                default:
                    throw Invalid("The rest settings payload has an unknown property.");
            }
        }

        if (id is null || id == Guid.Empty) throw Invalid("The rest settings id is missing.");
        if (baseVersion is null) throw Invalid("The base version is missing.");
        if (TrainingRestSettingsValidation.Validate(warmup, normal).Count != 0)
        {
            throw Invalid("Name at least one rest preset between 5 and 1800 seconds.");
        }
        return new TrainingRestSettingsSyncPayload(id.Value, baseVersion.Value, warmup, normal);
    }

    private static Guid Id(JsonElement value) =>
        value.ValueKind == JsonValueKind.String && value.TryGetGuid(out Guid id)
            ? id
            : throw Invalid("The rest settings id is invalid.");

    private static long Version(JsonElement value) =>
        value.ValueKind == JsonValueKind.Number && value.TryGetInt64(out long version) && version >= 0
            ? version
            : throw Invalid("The base version is invalid.");

    /// <summary>Whole seconds as a JSON number; null, strings and fractions are rejected.</summary>
    private static int Seconds(JsonElement value) =>
        value.ValueKind == JsonValueKind.Number && value.TryGetInt32(out int seconds)
            ? seconds
            : throw Invalid("A rest preset must be a whole number of seconds.");

    private static SyncMutationValidationException Invalid(string message) => new(InvalidPayloadCode, message);
}
