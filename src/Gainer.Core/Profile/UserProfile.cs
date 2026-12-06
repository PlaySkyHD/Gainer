using System.Security.Cryptography;
using System.Text;
using System.Text.Json.Serialization;
using Gainer.Core.Mutations;
using Gainer.Core.Nutrition;
using Gainer.Core.Security;

namespace Gainer.Core.Profile;

/// <summary>Sex the calorie formulas know; the app labels it „Geschlecht (für die Formel)“.</summary>
public enum ProfileSex
{
    Male = 1,
    Female = 2,
}

/// <summary>Unit the app shows body and training weights in; weights stay stored in kg.</summary>
public enum ProfileWeightUnit
{
    Kg = 1,
    Lb = 2,
}

/// <summary>The fields of the profile, as flags for explicit changes and for the initialization markers.</summary>
[Flags]
public enum UserProfileFields
{
    None = 0,
    BirthDate = 1,
    HeightCm = 2,
    Sex = 4,
    MaxHeartRateBpm = 8,
    RestingHeartRateBpm = 16,
    WeightUnit = 32,
    CaffeineHalfLifeHours = 64,
    CaffeineBedtime = 128,
    CaffeineToleranceMilligrams = 256,
}

/// <summary>
/// Personal data of one user, at most one per user. Every field is optional; the profile may stay incomplete.
/// <see cref="InitializedFields"/> remembers which fields were ever set or cleared on purpose, so that the one-time
/// migration of values stored on a phone never refills a field the user cleared.
/// </summary>
public sealed class UserProfile : UserOwnedEntity
{
    public Guid Id { get; init; }
    public DateOnly? BirthDate { get; set; }
    public decimal? HeightCm { get; set; }
    public ProfileSex? Sex { get; set; }
    public int? MaxHeartRateBpm { get; set; }
    public int? RestingHeartRateBpm { get; set; }
    public ProfileWeightUnit? WeightUnit { get; set; }

    /// <summary>Caffeine half-life in hours; null means the default of <see cref="CaffeineSettings"/>.</summary>
    public decimal? CaffeineHalfLifeHours { get; set; }

    /// <summary>Usual bedtime in whole minutes; a time before 12:00 lies after midnight. Null means the default.</summary>
    public TimeOnly? CaffeineBedtime { get; set; }

    /// <summary>Caffeine still acceptable at bedtime in mg; null means the default.</summary>
    public int? CaffeineToleranceMilligrams { get; set; }
    public UserProfileFields InitializedFields { get; set; }
    public DateTime CreatedAtUtc { get; init; }
    public DateTime UpdatedAtUtc { get; set; }
    public long Version { get; set; }
}

public static class UserProfileLimits
{
    public const int MinHeightCm = 100;
    public const int MaxHeightCm = 250;
    public const int MinMaxHeartRateBpm = 100;
    public const int MaxMaxHeartRateBpm = 250;
    public const int MinRestingHeartRateBpm = 30;
    public const int MaxRestingHeartRateBpm = 120;
    public const int MinBirthYear = 1900;
    public const int MaxCaffeineToleranceMilligrams = 200;
    public const int CaffeineToleranceStepMilligrams = 5;

    /// <summary>All field flags; the initialization markers never hold more.</summary>
    public const UserProfileFields AllFields = UserProfileFields.BirthDate | UserProfileFields.HeightCm |
        UserProfileFields.Sex | UserProfileFields.MaxHeartRateBpm | UserProfileFields.RestingHeartRateBpm |
        UserProfileFields.WeightUnit | UserProfileFields.CaffeineHalfLifeHours | UserProfileFields.CaffeineBedtime |
        UserProfileFields.CaffeineToleranceMilligrams;

    /// <summary>Earliest accepted birth date, 1900-01-01.</summary>
    public static DateOnly MinBirthDate => new(MinBirthYear, 1, 1);

    /// <summary>
    /// Latest accepted birth date: today in the time zone furthest ahead of UTC (UTC+14), so that a user anywhere can
    /// enter their own today without the server calling it a future date.
    /// </summary>
    public static DateOnly LatestBirthDate(DateTime utcNow) => DateOnly.FromDateTime(utcNow.AddHours(14));
}

/// <summary>
/// The profile values; null means empty. The caffeine settings are bundled in <see cref="Caffeine"/>, but sync
/// snapshots carry them flat next to the other values (<c>caffeineHalfLifeHours</c>, <c>caffeineBedtime</c> as
/// "HH:mm", <c>caffeineToleranceMilligrams</c>), like the payload the app sends.
/// </summary>
public sealed record UserProfileValues(
    DateOnly? BirthDate = null,
    decimal? HeightCm = null,
    ProfileSex? Sex = null,
    int? MaxHeartRateBpm = null,
    int? RestingHeartRateBpm = null,
    ProfileWeightUnit? WeightUnit = null,
    [property: JsonIgnore] CaffeineSettingsValues? Caffeine = null)
{
    /// <summary>Wire form of <see cref="CaffeineSettingsValues.HalfLifeHours"/>.</summary>
    public decimal? CaffeineHalfLifeHours => Caffeine?.HalfLifeHours;

    /// <summary>Wire form of <see cref="CaffeineSettingsValues.Bedtime"/>, as "HH:mm".</summary>
    [JsonConverter(typeof(NutritionTimeJsonConverter))]
    public TimeOnly? CaffeineBedtime => Caffeine?.Bedtime;

    /// <summary>Wire form of <see cref="CaffeineSettingsValues.ToleranceMilligrams"/>.</summary>
    public int? CaffeineToleranceMilligrams => Caffeine?.ToleranceMilligrams;
}

/// <summary>Wire names of the profile fields and the rules that copy them between values and the stored profile.</summary>
public static class UserProfileFieldRules
{
    /// <summary>The fields the calorie calculator needs; the app reports them as missing until they are set.</summary>
    public const UserProfileFields RequiredForCalculator =
        UserProfileFields.BirthDate | UserProfileFields.HeightCm | UserProfileFields.Sex;

    private sealed record Field(
        UserProfileFields Flag,
        string Name,
        Func<UserProfileValues, object?> Read,
        Func<UserProfile, object?> ReadStored,
        Action<UserProfile, UserProfileValues> Copy);

    private static readonly Field[] Fields =
    [
        new(UserProfileFields.BirthDate, "birthDate", values => values.BirthDate,
            profile => profile.BirthDate, (profile, values) => profile.BirthDate = values.BirthDate),
        new(UserProfileFields.HeightCm, "heightCm", values => values.HeightCm,
            profile => profile.HeightCm, (profile, values) => profile.HeightCm = values.HeightCm),
        new(UserProfileFields.Sex, "sex", values => values.Sex,
            profile => profile.Sex, (profile, values) => profile.Sex = values.Sex),
        new(UserProfileFields.MaxHeartRateBpm, "maxHeartRateBpm", values => values.MaxHeartRateBpm,
            profile => profile.MaxHeartRateBpm, (profile, values) => profile.MaxHeartRateBpm = values.MaxHeartRateBpm),
        new(UserProfileFields.RestingHeartRateBpm, "restingHeartRateBpm", values => values.RestingHeartRateBpm,
            profile => profile.RestingHeartRateBpm,
            (profile, values) => profile.RestingHeartRateBpm = values.RestingHeartRateBpm),
        new(UserProfileFields.WeightUnit, "weightUnit", values => values.WeightUnit,
            profile => profile.WeightUnit, (profile, values) => profile.WeightUnit = values.WeightUnit),
        new(UserProfileFields.CaffeineHalfLifeHours, "caffeineHalfLifeHours", values => values.Caffeine?.HalfLifeHours,
            profile => profile.CaffeineHalfLifeHours,
            (profile, values) => profile.CaffeineHalfLifeHours = values.Caffeine?.HalfLifeHours),
        new(UserProfileFields.CaffeineBedtime, "caffeineBedtime", values => values.Caffeine?.Bedtime,
            profile => profile.CaffeineBedtime, (profile, values) => profile.CaffeineBedtime = values.Caffeine?.Bedtime),
        new(UserProfileFields.CaffeineToleranceMilligrams, "caffeineToleranceMilligrams",
            values => values.Caffeine?.ToleranceMilligrams, profile => profile.CaffeineToleranceMilligrams,
            (profile, values) => profile.CaffeineToleranceMilligrams = values.Caffeine?.ToleranceMilligrams),
    ];

    /// <summary>Each single field flag, in field order.</summary>
    public static IReadOnlyList<UserProfileFields> All { get; } = Fields.Select(field => field.Flag).ToArray();

    /// <summary>Wire names (camelCase) of the set flags, in field order.</summary>
    public static IReadOnlyList<string> Names(UserProfileFields fields) =>
        Fields.Where(field => fields.HasFlag(field.Flag)).Select(field => field.Name).ToArray();

    /// <summary>The value of one field; null when empty.</summary>
    public static object? Value(UserProfileValues values, UserProfileFields flag)
    {
        ArgumentNullException.ThrowIfNull(values);
        return Fields.Single(field => field.Flag == flag).Read(values);
    }

    /// <summary>The fields that hold a value.</summary>
    public static UserProfileFields Present(UserProfileValues values) =>
        Combine(Fields.Where(field => field.Read(values) is not null));

    /// <summary>The fields whose values differ between <paramref name="left"/> and <paramref name="right"/>.</summary>
    public static UserProfileFields Differing(UserProfileValues left, UserProfileValues right) =>
        Combine(Fields.Where(field => !Equals(field.Read(left), field.Read(right))));

    /// <summary>Wire names of the calculator fields that are still empty.</summary>
    public static IReadOnlyList<string> MissingRequired(UserProfileValues values) =>
        Names(RequiredForCalculator & ~Present(values));

    private static UserProfileFields Combine(IEnumerable<Field> fields) =>
        fields.Aggregate(UserProfileFields.None, (combined, field) => combined | field.Flag);

    /// <summary>Reads one wire name exactly; unknown names, numbers and combinations are rejected.</summary>
    public static bool TryParse(string? name, out UserProfileFields flag)
    {
        flag = Fields.FirstOrDefault(field => string.Equals(field.Name, name, StringComparison.Ordinal))?.Flag
            ?? UserProfileFields.None;
        return flag != UserProfileFields.None;
    }

    /// <summary>Sets every field in <paramref name="fields"/>, also to null, and marks it as set on purpose.</summary>
    public static void ApplyExplicit(UserProfile profile, UserProfileValues values, UserProfileFields fields)
    {
        ArgumentNullException.ThrowIfNull(profile);
        ArgumentNullException.ThrowIfNull(values);
        foreach (Field field in Fields.Where(field => fields.HasFlag(field.Flag)))
        {
            field.Copy(profile, values);
            profile.InitializedFields |= field.Flag;
        }
    }

    /// <summary>
    /// Fills only fields that are empty and were never set or cleared on purpose, from non-empty values, and marks them.
    /// Stored values and cleared fields never change.
    /// </summary>
    public static void FillMissing(UserProfile profile, UserProfileValues values)
    {
        ArgumentNullException.ThrowIfNull(profile);
        ArgumentNullException.ThrowIfNull(values);
        foreach (Field field in Fields.Where(field =>
                     !profile.InitializedFields.HasFlag(field.Flag) && field.ReadStored(profile) is null &&
                     field.Read(values) is not null))
        {
            field.Copy(profile, values);
            profile.InitializedFields |= field.Flag;
        }
    }
}

public static class UserProfileAge
{
    /// <summary>
    /// Completed years on <paramref name="day"/>; null before the birth date. Someone born on 29 February turns a year
    /// older on 1 March in years without that day, as in the app.
    /// </summary>
    public static int? On(DateOnly birthDate, DateOnly day)
    {
        if (day < birthDate) return null;
        int age = day.Year - birthDate.Year;
        bool beforeBirthday = day.Month < birthDate.Month || (day.Month == birthDate.Month && day.Day < birthDate.Day);
        return beforeBirthday ? age - 1 : age;
    }
}

/// <summary>
/// The fixed id of a user's profile: a name-based UUID version 8 (RFC 9562) from the first 16 bytes of SHA-256 over a
/// fixed namespace and the lower-case user id. The app derives the same id, so phones and the assistant never create
/// the singleton under two ids (fixture <c>contracts/fixtures/user-profile-id.json</c>).
/// </summary>
public static class UserProfileIdentity
{
    private static readonly Guid Namespace = Guid.Parse("b3a1d7e4-5c2f-4e8a-9d61-7f0c2e9a4b15");

    public static Guid For(Guid userId)
    {
        byte[] name = Encoding.UTF8.GetBytes(userId.ToString("D"));
        byte[] input = [.. Namespace.ToByteArray(bigEndian: true), .. name];
        byte[] hash = SHA256.HashData(input);
        hash[6] = (byte)((hash[6] & 0x0f) | 0x80);
        hash[8] = (byte)((hash[8] & 0x3f) | 0x80);
        return new Guid(hash.AsSpan(0, 16), bigEndian: true);
    }
}

/// <summary>
/// One change of the profile. A normal change sets exactly <see cref="ExplicitFields"/> (also to null) on
/// <see cref="BaseVersion"/>; fields it does not name stay. <see cref="FillMissingOnly"/> is the one-time migration of
/// values a phone stored before: it ignores the base version and fills only empty fields that were never set or
/// cleared on purpose, so it never replaces or clears anything.
/// </summary>
public sealed record UserProfileChange(
    Guid UserProfileId,
    long BaseVersion,
    UserProfileValues Values,
    UserProfileFields ExplicitFields,
    bool FillMissingOnly = false);

public sealed record SaveUserProfileMutation : ITypedMutation
{
    private SaveUserProfileMutation(MutationMetadata metadata, UserProfileChange change)
    {
        Metadata = metadata;
        Change = change;
        Scope = AtomicMutationScope.Create(ResourceVersionExpectation.Create(
            ResourceKey.Create(ResourceKind.UserProfile, change.UserProfileId), change.BaseVersion));
    }

    public MutationMetadata Metadata { get; }
    public AtomicMutationScope Scope { get; }
    public UserProfileChange Change { get; }

    /// <summary>Validates the change; <paramref name="utcNow"/> bounds the birth date.</summary>
    /// <exception cref="UserProfileValidationException">A value is outside its limits.</exception>
    public static SaveUserProfileMutation Create(MutationMetadata metadata, UserProfileChange change, DateTime utcNow)
    {
        ArgumentNullException.ThrowIfNull(metadata);
        ArgumentNullException.ThrowIfNull(change);
        ArgumentNullException.ThrowIfNull(change.Values);
        if (change.UserProfileId == Guid.Empty)
        {
            throw new ArgumentException("The profile identifier cannot be empty.", nameof(change));
        }
        ArgumentOutOfRangeException.ThrowIfNegative(change.BaseVersion);
        var errors = new Dictionary<string, string>(StringComparer.Ordinal);
        if ((change.ExplicitFields & ~UserProfileLimits.AllFields) != 0 ||
            (change.FillMissingOnly && change.ExplicitFields != UserProfileFields.None))
        {
            errors["explicitFields"] = "Name known fields, and none when only missing values are filled.";
        }
        UserProfileValidation.Collect(change.Values, utcNow, errors);
        return errors.Count == 0
            ? new SaveUserProfileMutation(metadata, change)
            : throw new UserProfileValidationException(errors);
    }
}

/// <summary>Limits of the profile values; null is always valid.</summary>
public static class UserProfileValidation
{
    public static void Collect(UserProfileValues values, DateTime utcNow, IDictionary<string, string> errors)
    {
        ArgumentNullException.ThrowIfNull(values);
        ArgumentNullException.ThrowIfNull(errors);
        if (values.BirthDate is { } birthDate &&
            (birthDate < UserProfileLimits.MinBirthDate || birthDate > UserProfileLimits.LatestBirthDate(utcNow)))
        {
            errors["birthDate"] = "The birth date must lie between 1900-01-01 and today.";
        }
        if (values.HeightCm is { } height &&
            (height < UserProfileLimits.MinHeightCm || height > UserProfileLimits.MaxHeightCm || decimal.Round(height, 1) != height))
        {
            errors["heightCm"] = $"The height must lie between {UserProfileLimits.MinHeightCm} and {UserProfileLimits.MaxHeightCm} cm with at most one decimal.";
        }
        if (values.Sex is { } sex && !Enum.IsDefined(sex)) errors["sex"] = "The sex must be Male or Female.";
        if (values.MaxHeartRateBpm is < UserProfileLimits.MinMaxHeartRateBpm or > UserProfileLimits.MaxMaxHeartRateBpm)
        {
            errors["maxHeartRateBpm"] = $"The maximum heart rate must lie between {UserProfileLimits.MinMaxHeartRateBpm} and {UserProfileLimits.MaxMaxHeartRateBpm} bpm.";
        }
        if (values.RestingHeartRateBpm is < UserProfileLimits.MinRestingHeartRateBpm or > UserProfileLimits.MaxRestingHeartRateBpm)
        {
            errors["restingHeartRateBpm"] = $"The resting heart rate must lie between {UserProfileLimits.MinRestingHeartRateBpm} and {UserProfileLimits.MaxRestingHeartRateBpm} bpm.";
        }
        if (values.WeightUnit is { } unit && !Enum.IsDefined(unit)) errors["weightUnit"] = "The weight unit must be Kg or Lb.";
        CaffeineSettings.Collect(values.Caffeine, errors);
    }
}

/// <summary>The stored profile; <see cref="InitializedFields"/> lists the fields ever set or cleared on purpose.</summary>
public sealed record UserProfileSnapshot(
    Guid UserProfileId,
    UserProfileValues Values,
    IReadOnlyList<string> InitializedFields,
    DateTime CreatedAtUtc,
    DateTime UpdatedAtUtc,
    long Version) : IResourceSnapshot
{
    public ResourceKey Resource => ResourceKey.Create(ResourceKind.UserProfile, UserProfileId);

    public static UserProfileSnapshot From(UserProfile profile)
    {
        ArgumentNullException.ThrowIfNull(profile);
        return new UserProfileSnapshot(
            profile.Id,
            new UserProfileValues(
                profile.BirthDate,
                profile.HeightCm,
                profile.Sex,
                profile.MaxHeartRateBpm,
                profile.RestingHeartRateBpm,
                profile.WeightUnit,
                CaffeineSettingsValues.From(
                    profile.CaffeineHalfLifeHours, profile.CaffeineBedtime, profile.CaffeineToleranceMilligrams)),
            UserProfileFieldRules.Names(profile.InitializedFields),
            profile.CreatedAtUtc,
            profile.UpdatedAtUtc,
            profile.Version);
    }
}

public interface IUserProfileMutationHandler
{
    Task<UserProfileSnapshot> SaveAsync(SaveUserProfileMutation mutation, CancellationToken cancellationToken = default);
}

public interface IUserProfileQueries
{
    /// <summary>The current user's profile, or null before the first save.</summary>
    Task<UserProfileSnapshot?> GetAsync(CancellationToken cancellationToken = default);
}

public sealed class UserProfileValidationException(IReadOnlyDictionary<string, string> errors)
    : Exception("The profile is invalid.")
{
    public IReadOnlyDictionary<string, string> Errors { get; } = errors;
}

public sealed class UserProfileConflictException(string message) : Exception(message);

public sealed class UserProfileNotFoundException : Exception;
