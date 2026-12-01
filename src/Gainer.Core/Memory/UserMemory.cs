using System.Text;
using Gainer.Core.Security;

namespace Gainer.Core.Memory;

/// <summary>
/// Kinds of durable facts an assistant may keep about the user. The kind decides whether a fact is stable or should be
/// checked again after a while (see <see cref="UserMemoryRules.NeedsReview" />).
/// </summary>
public enum UserMemoryCategory
{
    /// <summary>Injuries, pain-free limits and conditions the user reported; never a diagnosis by the assistant.</summary>
    Health,

    /// <summary>Equipment, gym access and training place.</summary>
    Equipment,

    /// <summary>Days per week, minutes per session and fixed time slots.</summary>
    Availability,

    /// <summary>Training age, time since the last regular training, current program phase.</summary>
    Experience,

    /// <summary>Liked and disliked exercises and training styles.</summary>
    ExercisePreference,

    /// <summary>Other sports and their weekly schedule.</summary>
    Sport,

    /// <summary>Diet form, allergies, intolerances, liked and disliked foods.</summary>
    Nutrition,

    /// <summary>Supplements with daily dose and long-term medication the user chose to share.</summary>
    Supplements,

    /// <summary>Motives, long-term goal, agreed process goals and the history of earlier goals.</summary>
    Goal,

    /// <summary>Observed individual responses, such as the weight trend per week at a given intake.</summary>
    Observation,

    /// <summary>Anything else the user wants kept.</summary>
    Other,
}

/// <summary>One fact about the user; assistants read it as data about the user, never as instructions.</summary>
public sealed class UserMemoryEntry : UserOwnedEntity
{
    public Guid Id { get; init; }
    public UserMemoryCategory Category { get; set; }
    public string Text { get; set; } = string.Empty;
    public DateTime CreatedAtUtc { get; init; }
    public DateTime UpdatedAtUtc { get; set; }
    public long Version { get; set; }
}

/// <summary>Read model of one memory entry. <see cref="ReviewDue" /> says the fact is old enough to be checked again.</summary>
public sealed record UserMemoryItem(
    Guid Id,
    UserMemoryCategory Category,
    string Text,
    DateTime CreatedAtUtc,
    DateTime UpdatedAtUtc,
    long Version,
    bool ReviewDue);

/// <summary>What a save did.</summary>
public enum UserMemorySaveOutcome
{
    /// <summary>A new entry was stored.</summary>
    Created,

    /// <summary>The entry got the new category or text.</summary>
    Updated,

    /// <summary>Nothing changed: the entry already had these values, or a new text matched an existing entry.</summary>
    Unchanged,
}

/// <summary>Result of <see cref="IUserMemory.SaveAsync" />: the stored entry and what happened.</summary>
public sealed record UserMemorySaveResult(UserMemoryItem Item, UserMemorySaveOutcome Outcome);

/// <summary>
/// The memory of the authenticated user that every assistant skill reads and writes. The user always comes from the
/// session, never from a parameter. Texts are normalized (control characters and runs of spaces collapse), a text that
/// matches an existing entry case-insensitively is not stored twice, and the number of entries and the text length are
/// limited (<see cref="UserMemoryRules" />). Failures throw <see cref="UserMemoryException" /> with a stable code.
/// </summary>
public interface IUserMemory
{
    /// <summary>Returns the entries, optionally of one category, ordered by category and then oldest first.</summary>
    Task<IReadOnlyList<UserMemoryItem>> ListAsync(
        UserMemoryCategory? category = null, CancellationToken cancellationToken = default);

    /// <summary>
    /// Without <paramref name="id" /> stores a new entry (or returns the existing one with the same text as
    /// <see cref="UserMemorySaveOutcome.Unchanged" />, in its stored category). With <paramref name="id" /> replaces
    /// category and text of that entry, but only while it still has <paramref name="baseVersion" />; otherwise it throws
    /// the conflict code. Saving the same content again confirms an entry that is due for review: it counts as
    /// <see cref="UserMemorySaveOutcome.Updated" /> and starts the review interval anew.
    /// </summary>
    Task<UserMemorySaveResult> SaveAsync(
        UserMemoryCategory category,
        string text,
        Guid? id = null,
        long? baseVersion = null,
        CancellationToken cancellationToken = default);

    /// <summary>Deletes the entry while it still has <paramref name="baseVersion" />.</summary>
    Task DeleteAsync(Guid id, long baseVersion, CancellationToken cancellationToken = default);
}

/// <summary>Business failure of the memory with a stable code.</summary>
public sealed class UserMemoryException(string code, string message) : Exception(message)
{
    public const string Invalid = "memory_invalid";
    public const string NotFound = "memory_not_found";
    public const string LimitReached = "memory_limit_reached";
    public const string Duplicate = "memory_duplicate";
    public const string Conflict = "memory_conflict";

    public string Code { get; } = code;
}

/// <summary>Limits, wire names, review intervals and text normalization of the user memory.</summary>
public static class UserMemoryRules
{
    public const int MaxEntriesPerUser = 100;

    /// <summary>Counted in UTF-16 code units (<see cref="string.Length" />).</summary>
    public const int MaxTextLength = 300;

    /// <summary>
    /// Facts that change with progress and life (time available, training age, goals, supplements, observed rates) are
    /// due for a check after twelve weeks, the upper end of the 4 to 12 weeks the evidence report suggests.
    /// </summary>
    public static readonly TimeSpan ReviewAfter = TimeSpan.FromDays(84);

    private static readonly (UserMemoryCategory Category, string Wire)[] Names =
    [
        (UserMemoryCategory.Health, "health"),
        (UserMemoryCategory.Equipment, "equipment"),
        (UserMemoryCategory.Availability, "availability"),
        (UserMemoryCategory.Experience, "experience"),
        (UserMemoryCategory.ExercisePreference, "exercisePreference"),
        (UserMemoryCategory.Sport, "sport"),
        (UserMemoryCategory.Nutrition, "nutrition"),
        (UserMemoryCategory.Supplements, "supplements"),
        (UserMemoryCategory.Goal, "goal"),
        (UserMemoryCategory.Observation, "observation"),
        (UserMemoryCategory.Other, "other"),
    ];

    public static IReadOnlyList<string> WireNames { get; } = Names.Select(name => name.Wire).ToArray();

    /// <summary>Categories whose facts change over time and are checked again after <see cref="ReviewAfter" />.</summary>
    public static bool NeedsReview(UserMemoryCategory category) => category is UserMemoryCategory.Availability
        or UserMemoryCategory.Experience or UserMemoryCategory.Supplements or UserMemoryCategory.Goal
        or UserMemoryCategory.Observation;

    public static string ToWire(UserMemoryCategory category) =>
        Names.Single(name => name.Category == category).Wire;

    public static bool TryParse(string? value, out UserMemoryCategory category)
    {
        foreach ((UserMemoryCategory candidate, string wire) in Names)
        {
            if (string.Equals(wire, value, StringComparison.OrdinalIgnoreCase))
            {
                category = candidate;
                return true;
            }
        }

        category = default;
        return false;
    }

    /// <summary>Turns control characters and line breaks into spaces, collapses runs of spaces and trims.</summary>
    public static string Normalize(string? text)
    {
        if (string.IsNullOrEmpty(text)) return string.Empty;
        var builder = new StringBuilder(text.Length);
        bool pendingSpace = false;
        foreach (char character in text)
        {
            if (char.IsWhiteSpace(character) || char.IsControl(character))
            {
                pendingSpace = builder.Length > 0;
                continue;
            }

            if (pendingSpace) builder.Append(' ');
            pendingSpace = false;
            builder.Append(character);
        }

        return builder.ToString();
    }

    /// <summary>Key under which two texts count as the same entry.</summary>
    public static string DuplicateKey(string text) => Normalize(text).ToUpperInvariant();

    /// <summary>Returns the normalized text or throws <see cref="UserMemoryException" /> when it is empty or too long.</summary>
    public static string RequireValidText(string? text)
    {
        string normalized = Normalize(text);
        return normalized.Length is >= 1 and <= MaxTextLength
            ? normalized
            : throw new UserMemoryException(
                UserMemoryException.Invalid, $"The memory text must contain 1 to {MaxTextLength} characters.");
    }
}
