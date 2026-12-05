using System.Security.Cryptography;
using System.Text;
using Gainer.Core.Mutations;
using Gainer.Core.Security;

namespace Gainer.Core.Training;

/// <summary>
/// The rest timer presets of one user, at most one per user: how long the timer runs after a warm-up set and after a
/// normal set. They are presets the timer starts with, not measured rests. Without a stored row the defaults of
/// <see cref="TrainingRestSettingsLimits"/> apply in version 0.
/// </summary>
public sealed class TrainingRestSettings : UserOwnedEntity
{
    public Guid Id { get; init; }
    public int WarmupRestSeconds { get; set; }
    public int NormalRestSeconds { get; set; }
    public DateTime CreatedAtUtc { get; init; }
    public DateTime UpdatedAtUtc { get; set; }
    public long Version { get; set; }
}

public static class TrainingRestSettingsLimits
{
    public const int MinSeconds = 5;
    public const int MaxSeconds = 1800;
    public const int DefaultWarmupRestSeconds = 120;
    public const int DefaultNormalRestSeconds = 180;

    /// <summary>True when <paramref name="seconds"/> is an allowed rest preset.</summary>
    public static bool IsValid(int seconds) => seconds is >= MinSeconds and <= MaxSeconds;
}

/// <summary>
/// The fixed id of a user's rest settings: a name-based UUID version 8 (RFC 9562) from the first 16 bytes of SHA-256
/// over a fixed namespace and the lower-case user id. The app derives the same id, so phones and the assistant never
/// create the singleton under two ids (fixture <c>contracts/fixtures/training-rest-settings-id.json</c>).
/// </summary>
public static class TrainingRestSettingsIdentity
{
    private static readonly Guid Namespace = Guid.Parse("6f2c9a41-3d7e-4b85-a1c6-0e94d2b7f358");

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
/// One change of the rest settings on <see cref="BaseVersion"/>. A null value leaves that preset unchanged; at least
/// one must be set.
/// </summary>
public sealed record TrainingRestSettingsChange(
    Guid TrainingRestSettingsId,
    long BaseVersion,
    int? WarmupRestSeconds,
    int? NormalRestSeconds);

public sealed record SaveTrainingRestSettingsMutation : ITypedMutation
{
    private SaveTrainingRestSettingsMutation(MutationMetadata metadata, TrainingRestSettingsChange change)
    {
        Metadata = metadata;
        Change = change;
        Scope = AtomicMutationScope.Create(ResourceVersionExpectation.Create(
            ResourceKey.Create(ResourceKind.TrainingRestSettings, change.TrainingRestSettingsId), change.BaseVersion));
    }

    public MutationMetadata Metadata { get; }
    public AtomicMutationScope Scope { get; }
    public TrainingRestSettingsChange Change { get; }

    /// <exception cref="TrainingRestSettingsValidationException">No preset is named or one is outside its limits.</exception>
    public static SaveTrainingRestSettingsMutation Create(MutationMetadata metadata, TrainingRestSettingsChange change)
    {
        ArgumentNullException.ThrowIfNull(metadata);
        ArgumentNullException.ThrowIfNull(change);
        if (change.TrainingRestSettingsId == Guid.Empty)
        {
            throw new ArgumentException("The rest settings identifier cannot be empty.", nameof(change));
        }
        ArgumentOutOfRangeException.ThrowIfNegative(change.BaseVersion);
        IReadOnlyDictionary<string, string> errors = TrainingRestSettingsValidation.Validate(
            change.WarmupRestSeconds, change.NormalRestSeconds);
        return errors.Count == 0
            ? new SaveTrainingRestSettingsMutation(metadata, change)
            : throw new TrainingRestSettingsValidationException(errors);
    }
}

/// <summary>Rules shared by sync and the connector: at least one preset, each within its limits.</summary>
public static class TrainingRestSettingsValidation
{
    public static IReadOnlyDictionary<string, string> Validate(int? warmupRestSeconds, int? normalRestSeconds)
    {
        var errors = new Dictionary<string, string>(StringComparer.Ordinal);
        if (warmupRestSeconds is null && normalRestSeconds is null)
        {
            errors["values"] = "Name at least one of warmupRestSeconds and normalRestSeconds.";
        }
        if (warmupRestSeconds is { } warmup && !TrainingRestSettingsLimits.IsValid(warmup))
        {
            errors["warmupRestSeconds"] = OutOfRange("warm-up");
        }
        if (normalRestSeconds is { } normal && !TrainingRestSettingsLimits.IsValid(normal))
        {
            errors["normalRestSeconds"] = OutOfRange("normal");
        }
        return errors;
    }

    private static string OutOfRange(string kind) =>
        $"The {kind} rest must lie between {TrainingRestSettingsLimits.MinSeconds} and {TrainingRestSettingsLimits.MaxSeconds} seconds.";
}

/// <summary>The stored rest settings.</summary>
public sealed record TrainingRestSettingsSnapshot(
    Guid TrainingRestSettingsId,
    int WarmupRestSeconds,
    int NormalRestSeconds,
    DateTime CreatedAtUtc,
    DateTime UpdatedAtUtc,
    long Version) : IResourceSnapshot
{
    public ResourceKey Resource => ResourceKey.Create(ResourceKind.TrainingRestSettings, TrainingRestSettingsId);

    public static TrainingRestSettingsSnapshot From(TrainingRestSettings settings)
    {
        ArgumentNullException.ThrowIfNull(settings);
        return new TrainingRestSettingsSnapshot(
            settings.Id,
            settings.WarmupRestSeconds,
            settings.NormalRestSeconds,
            settings.CreatedAtUtc,
            settings.UpdatedAtUtc,
            settings.Version);
    }
}

public interface ITrainingRestSettingsMutationHandler
{
    Task<TrainingRestSettingsSnapshot> SaveAsync(
        SaveTrainingRestSettingsMutation mutation,
        CancellationToken cancellationToken = default);
}

public interface ITrainingRestSettingsQueries
{
    /// <summary>The current user's rest settings, or null before the first save. Never writes.</summary>
    Task<TrainingRestSettingsSnapshot?> GetAsync(CancellationToken cancellationToken = default);
}

public sealed class TrainingRestSettingsValidationException(IReadOnlyDictionary<string, string> errors)
    : Exception("The rest settings are invalid.")
{
    public IReadOnlyDictionary<string, string> Errors { get; } = errors;
}

public sealed class TrainingRestSettingsConflictException(string message) : Exception(message);

public sealed class TrainingRestSettingsNotFoundException : Exception;
