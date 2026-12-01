using Gainer.Core.Profile;
using Gainer.Core.Sync;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Payload of <c>saveUserProfile</c>. A normal change must name its fields in <see cref="ExplicitFields"/>; a missing
/// list never means "all fields", so a payload that lost its mode cannot overwrite the profile. Initialization markers
/// are not part of the payload: only the server sets them.
/// </summary>
internal sealed record UserProfileSyncPayload(
    Guid UserProfileId,
    long BaseVersion,
    UserProfileValuesPayload? Values,
    IReadOnlyList<string>? ExplicitFields,
    bool FillMissingOnly = false)
{
    private const string InvalidPayloadCode = "invalid_payload";

    public UserProfileChange ToChange()
    {
        UserProfileValuesPayload values = Values ?? throw Invalid("The profile values are missing.");
        return new UserProfileChange(UserProfileId, BaseVersion, values.ToValues(), Fields(), FillMissingOnly);
    }

    private UserProfileFields Fields()
    {
        if (FillMissingOnly)
        {
            return ExplicitFields is null or { Count: 0 }
                ? UserProfileFields.None
                : throw Invalid("Filling missing values names no explicit fields.");
        }

        IReadOnlyList<string> names = ExplicitFields ?? throw Invalid("The explicit profile fields are missing.");
        var fields = UserProfileFields.None;
        foreach (string name in names)
        {
            fields |= UserProfileFieldRules.TryParse(name, out UserProfileFields flag)
                ? flag
                : throw Invalid("An explicit profile field is unknown.");
        }
        return fields;
    }

    internal static SyncMutationValidationException Invalid(string message) => new(InvalidPayloadCode, message);
}

internal sealed record UserProfileValuesPayload(
    DateOnly? BirthDate,
    decimal? HeightCm,
    string? Sex,
    int? MaxHeartRateBpm,
    int? RestingHeartRateBpm,
    string? WeightUnit)
{
    public UserProfileValues ToValues() => new(
        BirthDate,
        HeightCm,
        Parse<ProfileSex>(Sex, "The sex is invalid."),
        MaxHeartRateBpm,
        RestingHeartRateBpm,
        Parse<ProfileWeightUnit>(WeightUnit, "The weight unit is invalid."));

    /// <summary>Only the defined names; numbers and combinations are rejected.</summary>
    private static TEnum? Parse<TEnum>(string? value, string message)
        where TEnum : struct, Enum
    {
        if (value is null) return null;
        return Enum.GetNames<TEnum>().Contains(value, StringComparer.Ordinal)
            ? Enum.Parse<TEnum>(value)
            : throw UserProfileSyncPayload.Invalid(message);
    }
}
