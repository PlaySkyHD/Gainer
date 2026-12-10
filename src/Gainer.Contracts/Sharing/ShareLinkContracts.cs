namespace Gainer.Contracts.Sharing;

/// <summary>
/// A request to publish a read-only snapshot under a public link. A workout link needs <see cref="WorkoutId" />, a day,
/// week or month link <see cref="LocalDate" /> (a week its Monday, a month its first day; both must be over).
/// <see cref="IncludeMeals" /> is stored as false for workouts and means the protein sources on weeks and months;
/// <see cref="IncludeNotes" /> is stored as false for weeks and months. <see cref="IncludeHeartRate" /> applies to workouts
/// and days only and takes effect only when a shared workout has a heart rate series; a missing field means off.
/// </summary>
public sealed record CreateShareLinkRequest
{
    /// <summary><c>workout</c>, <c>day</c>, <c>week</c> or <c>month</c>.</summary>
    public string? Kind { get; init; }

    public Guid? WorkoutId { get; init; }

    /// <summary>Local day (<c>yyyy-MM-dd</c>); the Monday of a week or the first day of a month.</summary>
    public DateOnly? LocalDate { get; init; }

    /// <summary>7, 30 or null (until revoked).</summary>
    public int? ExpiresInDays { get; init; }

    public bool IncludeNotes { get; init; }
    public bool IncludeBodyWeight { get; init; }
    public bool IncludeMeals { get; init; }

    /// <summary>Heart rate of the shared workouts; off when missing, because older apps do not offer the switch.</summary>
    public bool IncludeHeartRate { get; init; }

    /// <summary>Optional, at most 40 characters after trimming; empty is none.</summary>
    public string? DisplayName { get; init; }
}

/// <summary>The created link. <see cref="Path" /> holds the token and appears only in this answer.</summary>
public sealed record ShareLinkCreatedResponse(Guid Id, string Path, string Title, DateTime? ExpiresAt);

/// <summary>One active link of the user, without token and path.</summary>
public sealed record ShareLinkResponse
{
    public required Guid Id { get; init; }

    /// <summary><c>workout</c>, <c>day</c>, <c>week</c> or <c>month</c>.</summary>
    public required string Kind { get; init; }

    public Guid? WorkoutId { get; init; }
    public DateOnly? LocalDate { get; init; }
    public required string Title { get; init; }
    public required bool IncludeNotes { get; init; }
    public required bool IncludeBodyWeight { get; init; }
    public required bool IncludeMeals { get; init; }

    /// <summary>True when the page shows heart rate: switched on and a shared workout had a series.</summary>
    public bool IncludeHeartRate { get; init; }

    public string? DisplayName { get; init; }
    public required DateTime CreatedAt { get; init; }

    /// <summary>Null until revoked.</summary>
    public DateTime? ExpiresAt { get; init; }
}

/// <summary>The active links of the user, newest first.</summary>
public sealed record ShareLinkListResponse(IReadOnlyList<ShareLinkResponse> Items);

/// <summary>A share link in the account export, without token, hash and snapshot.</summary>
public sealed record ShareLinkExportResponse
{
    /// <summary><c>workout</c>, <c>day</c>, <c>week</c> or <c>month</c>.</summary>
    public required string Kind { get; init; }

    public Guid? WorkoutId { get; init; }
    public DateOnly? LocalDate { get; init; }
    public required string Title { get; init; }
    public required bool IncludeNotes { get; init; }
    public required bool IncludeBodyWeight { get; init; }
    public required bool IncludeMeals { get; init; }

    /// <summary>True when the page shows heart rate: switched on and a shared workout had a series.</summary>
    public bool IncludeHeartRate { get; init; }

    public string? DisplayName { get; init; }
    public required DateTime CreatedAt { get; init; }
    public DateTime? ExpiresAt { get; init; }
}
