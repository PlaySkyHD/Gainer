using Gainer.Core.Mutations;

namespace Gainer.Core.Training;

public sealed record CardioTargetZone(int LowBpm, int HighBpm);

/// <summary>One planned phase of a guided session, positioned by its offset from the session start.</summary>
public sealed record CardioPhaseValues(
    int StartOffsetSeconds,
    int DurationSeconds,
    string Name,
    int? LowBpm,
    int? HighBpm);

/// <summary>
/// One finished pause of a session in whole seconds from the session start, half-open
/// <c>[StartOffsetSeconds, EndOffsetSeconds)</c>.
/// </summary>
public sealed record CardioPauseValues(int StartOffsetSeconds, int EndOffsetSeconds)
{
    public int DurationSeconds => EndOffsetSeconds - StartOffsetSeconds;
}

/// <summary>
/// Complete editable state of a cardio session; the client builds it and the server validates it. <see cref="Source"/>
/// is null for a session recorded in Gainer and <see cref="CardioSessionSources.HealthKit"/> for one imported from Apple
/// Health; a save without a source keeps the stored source and source name. Likewise a save without
/// <see cref="Pauses"/> (null) keeps the stored pauses; an empty list means no pauses. <see cref="EnergyMethod"/>
/// names where <see cref="EnergyKcal"/> comes from (#820). <see cref="AverageHeartRateBpm"/> is an average given
/// without a series (#834).
/// </summary>
public sealed record CardioSessionValues(
    Guid SessionId,
    string ActivityType,
    DateTime StartedAtUtc,
    DateTime EndedAtUtc,
    CardioTargetZone? TargetZone,
    int SampleIntervalSeconds,
    IReadOnlyList<int> HeartRateBpm,
    IReadOnlyList<int> RrIntervalsMs,
    string? SensorName,
    decimal? DistanceKm,
    decimal? AveragePowerWatts,
    decimal? EnergyKcal,
    string? Notes,
    int? RecoveryStartBpm = null,
    int? RecoveryEndBpm = null,
    string? TemplateName = null,
    IReadOnlyList<CardioPhaseValues>? Phases = null,
    string? Source = null,
    string? SourceName = null,
    IReadOnlyList<CardioPauseValues>? Pauses = null,
    string? EnergyMethod = null,
    string? EnergyAlgorithm = null,
    int? AverageHeartRateBpm = null);

public sealed record SaveCardioSessionMutation : ITypedMutation
{
    private SaveCardioSessionMutation(MutationMetadata metadata, long baseVersion, CardioSessionValues session)
    {
        Metadata = metadata;
        BaseVersion = baseVersion;
        Session = session;
        Scope = AtomicMutationScope.Create(ResourceVersionExpectation.Create(
            ResourceKey.Create(ResourceKind.CardioSession, session.SessionId), baseVersion));
    }

    public MutationMetadata Metadata { get; }
    public AtomicMutationScope Scope { get; }

    /// <summary>Zero creates the session; a positive value updates it.</summary>
    public long BaseVersion { get; }
    public CardioSessionValues Session { get; }

    public static SaveCardioSessionMutation Create(MutationMetadata metadata, long baseVersion, CardioSessionValues session)
    {
        ArgumentNullException.ThrowIfNull(metadata);
        ArgumentNullException.ThrowIfNull(session);
        if (session.SessionId == Guid.Empty)
        {
            throw new ArgumentException("The session identifier cannot be empty.", nameof(session));
        }
        ArgumentOutOfRangeException.ThrowIfNegative(baseVersion);
        return new(metadata, baseVersion, session);
    }
}

public sealed record DeleteCardioSessionMutation : ITypedMutation
{
    private DeleteCardioSessionMutation(MutationMetadata metadata, Guid sessionId, long baseVersion)
    {
        Metadata = metadata;
        SessionId = sessionId;
        BaseVersion = baseVersion;
        Scope = AtomicMutationScope.Create(ResourceVersionExpectation.Create(
            ResourceKey.Create(ResourceKind.CardioSession, sessionId), baseVersion));
    }

    public MutationMetadata Metadata { get; }
    public AtomicMutationScope Scope { get; }
    public Guid SessionId { get; }
    public long BaseVersion { get; }

    public static DeleteCardioSessionMutation Create(MutationMetadata metadata, Guid sessionId, long baseVersion)
    {
        ArgumentNullException.ThrowIfNull(metadata);
        if (sessionId == Guid.Empty)
        {
            throw new ArgumentException("The session identifier cannot be empty.", nameof(sessionId));
        }
        ArgumentOutOfRangeException.ThrowIfNegativeOrZero(baseVersion);
        return new(metadata, sessionId, baseVersion);
    }
}

/// <summary>Flat pull snapshot: the session fields plus server metadata.</summary>
public sealed record CardioSessionSnapshot(
    Guid SessionId,
    string ActivityType,
    DateTime StartedAtUtc,
    DateTime EndedAtUtc,
    CardioTargetZone? TargetZone,
    int SampleIntervalSeconds,
    IReadOnlyList<int> HeartRateBpm,
    IReadOnlyList<int> RrIntervalsMs,
    string? SensorName,
    decimal? DistanceKm,
    decimal? AveragePowerWatts,
    decimal? EnergyKcal,
    string? Notes,
    DateTime CreatedAtUtc,
    DateTime UpdatedAtUtc,
    long Version,
    int? RecoveryStartBpm = null,
    int? RecoveryEndBpm = null,
    string? TemplateName = null,
    IReadOnlyList<CardioPhaseValues>? Phases = null,
    string? Source = null,
    string? SourceName = null,
    IReadOnlyList<CardioPauseValues>? Pauses = null,
    string? EnergyMethod = null,
    string? EnergyAlgorithm = null,
    int? AverageHeartRateBpm = null) : IResourceSnapshot
{
    public ResourceKey Resource => ResourceKey.Create(ResourceKind.CardioSession, SessionId);
}

public interface ICardioSessionMutationHandler
{
    Task<CardioSessionSnapshot> SaveAsync(SaveCardioSessionMutation mutation, CancellationToken cancellationToken = default);
    Task<long> DeleteAsync(DeleteCardioSessionMutation mutation, CancellationToken cancellationToken = default);
}

public sealed class CardioSessionValidationException(IReadOnlyDictionary<string, string> errors)
    : Exception("The cardio session is invalid.")
{
    public IReadOnlyDictionary<string, string> Errors { get; } = errors;
}

public sealed class CardioSessionConflictException(string message) : Exception(message);

public sealed class CardioSessionNotFoundException : Exception;

/// <summary>
/// A new session would overlap an existing one by at least half of the shorter duration (the Apple Health import rule);
/// <see cref="Existing"/> is the earliest such session.
/// </summary>
public sealed class CardioSessionOverlapException(CardioSessionSnapshot existing)
    : Exception("The cardio session overlaps an existing one.")
{
    public CardioSessionSnapshot Existing { get; } = existing;
}
