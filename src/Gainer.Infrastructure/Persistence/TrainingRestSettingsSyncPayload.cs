using System.Text.Json;
using Gainer.Core.Sync;
using Gainer.Core.Training;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Payload of <c>saveTrainingRestSettings</c>: <c>trainingRestSettingsId</c>, <c>baseVersion</c> and the presets and
/// switches that change. Read from the raw JSON so that a missing value (unchanged) differs from <c>null</c>
/// (rejected); unknown properties, wrong types and fractional seconds are rejected as well.
/// </summary>
internal sealed record TrainingRestSettingsSyncPayload(TrainingRestSettingsChange Change)
{
    private const string InvalidPayloadCode = "invalid_payload";
    private const string IdProperty = "trainingRestSettingsId";
    private const string BaseVersionProperty = "baseVersion";
    private const string WarmupProperty = "warmupRestSeconds";
    private const string NormalProperty = "normalRestSeconds";
    private const string SuggestionsProperty = "suggestionsAsPreviousValues";
    private const string HintProperty = "showSuggestionHint";

    public Guid TrainingRestSettingsId => Change.TrainingRestSettingsId;

    public long BaseVersion => Change.BaseVersion;

    public TrainingRestSettingsChange ToChange() => Change;

    public static TrainingRestSettingsSyncPayload Parse(JsonElement payload)
    {
        if (payload.ValueKind != JsonValueKind.Object) throw Invalid("The rest settings payload must be an object.");
        Guid? id = null;
        long? baseVersion = null;
        int? warmup = null;
        int? normal = null;
        bool? suggestions = null;
        bool? hint = null;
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
                case SuggestionsProperty:
                    suggestions = Switch(property.Value);
                    break;
                case HintProperty:
                    hint = Switch(property.Value);
                    break;
                default:
                    throw Invalid("The rest settings payload has an unknown property.");
            }
        }

        if (id is null || id == Guid.Empty) throw Invalid("The rest settings id is missing.");
        if (baseVersion is null) throw Invalid("The base version is missing.");
        var change = new TrainingRestSettingsChange(id.Value, baseVersion.Value, warmup, normal, suggestions, hint);
        if (TrainingRestSettingsValidation.Validate(change).Count != 0)
        {
            throw Invalid("Name at least one value, rest presets between 5 and 1800 seconds.");
        }
        return new TrainingRestSettingsSyncPayload(change);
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

    /// <summary>A JSON boolean; null and other types are rejected.</summary>
    private static bool Switch(JsonElement value) => value.ValueKind switch
    {
        JsonValueKind.True => true,
        JsonValueKind.False => false,
        _ => throw Invalid("A training preset switch must be true or false."),
    };

    private static SyncMutationValidationException Invalid(string message) => new(InvalidPayloadCode, message);
}
