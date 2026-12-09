using System.Text;
using Gainer.Core.Security;

namespace Gainer.Core.Feedback;

/// <summary>What the user reports.</summary>
public enum FeedbackCategory
{
    /// <summary>Something does not work as expected.</summary>
    Bug,

    /// <summary>A wish for a new or changed feature.</summary>
    Wish,

    /// <summary>A question about using Gainer.</summary>
    Question,
}

/// <summary>Where the feedback came from.</summary>
public enum FeedbackSource
{
    /// <summary>The feedback form of the app.</summary>
    App,

    /// <summary>A connected assistant through the MCP tool <c>submit_feedback</c>.</summary>
    Mcp,
}

/// <summary>Review state of a feedback entry; <see cref="Adopted" /> and <see cref="Discarded" /> are final.</summary>
public enum FeedbackStatus
{
    /// <summary>No admin opened it yet.</summary>
    New,

    /// <summary>An admin opened the detail.</summary>
    Seen,

    /// <summary>An admin took it over as a GitHub issue.</summary>
    Adopted,

    /// <summary>An admin discarded it.</summary>
    Discarded,
}

/// <summary>
/// A message of the user to the operators of Gainer. It is no fitness data: admins read it together with the sender's
/// email. It is deleted 30 days after an admin finished it, at the latest 180 days after it arrived, and with the account.
/// </summary>
public sealed class FeedbackEntry : UserOwnedEntity
{
    public Guid Id { get; init; }
    public FeedbackCategory Category { get; init; }
    public string? Area { get; init; }
    public string Text { get; init; } = string.Empty;
    public FeedbackSource Source { get; init; }
    public string? Client { get; init; }
    public FeedbackStatus Status { get; set; }
    public DateTime CreatedAtUtc { get; init; }
    public DateTime StatusChangedAtUtc { get; set; }
}

/// <summary>A feedback to store for the user of the session.</summary>
public sealed record FeedbackSubmission(
    FeedbackCategory Category,
    string? Area,
    string Text,
    FeedbackSource Source,
    string? Client);

/// <summary>The user's own feedback in the account export, without anything admins added.</summary>
public sealed record FeedbackExportItem(
    FeedbackCategory Category,
    string? Area,
    FeedbackSource Source,
    string Text,
    FeedbackStatus Status,
    DateTime CreatedAtUtc);

/// <summary>Stores feedback of the authenticated user; the user always comes from the session.</summary>
public interface IFeedbackService
{
    /// <summary>
    /// Validates and stores the feedback and returns its id. Throws <see cref="FeedbackException" /> with
    /// <see cref="FeedbackException.Invalid" /> or <see cref="FeedbackException.RateLimited" />.
    /// </summary>
    Task<Guid> SubmitAsync(FeedbackSubmission submission, CancellationToken cancellationToken = default);
}

/// <summary>One row of the admin list.</summary>
public sealed record FeedbackSummary(
    Guid Id,
    FeedbackCategory Category,
    string? Area,
    FeedbackSource Source,
    string? Client,
    DateTime CreatedAtUtc,
    FeedbackStatus Status,
    string Email,
    string Preview);

/// <summary>The admin list of one status filter and the number of new entries.</summary>
public sealed record FeedbackList(int NewCount, IReadOnlyList<FeedbackSummary> Items);

/// <summary>The full feedback for the admin detail.</summary>
public sealed record FeedbackDetail(
    Guid Id,
    FeedbackCategory Category,
    string? Area,
    FeedbackSource Source,
    string? Client,
    DateTime CreatedAtUtc,
    DateTime StatusChangedAtUtc,
    FeedbackStatus Status,
    string Email,
    string Text);

/// <summary>Filter of the admin list; <see cref="Done" /> covers adopted and discarded entries.</summary>
public enum FeedbackListFilter
{
    New,
    Seen,
    Done,
}

/// <summary>What a status change did.</summary>
public enum FeedbackStatusChange
{
    Changed,
    NotFound,
    AlreadyFinal,
}

/// <summary>
/// Admin access to the feedback of all accounts. Only the feedback and the sender's email leave it, never other account
/// data. Callers must check the admin role first.
/// </summary>
public interface IFeedbackReviewService
{
    Task<FeedbackList> ListAsync(FeedbackListFilter filter, CancellationToken cancellationToken = default);

    /// <summary>Returns the feedback and marks a new one as seen; null for an unknown id.</summary>
    Task<FeedbackDetail?> OpenAsync(Guid id, CancellationToken cancellationToken = default);

    /// <summary>Sets <see cref="FeedbackStatus.Adopted" /> or <see cref="FeedbackStatus.Discarded" /> from new or seen.</summary>
    Task<FeedbackStatusChange> FinishAsync(Guid id, FeedbackStatus status, CancellationToken cancellationToken = default);
}

/// <summary>Deletes feedback whose retention period ended.</summary>
public interface IFeedbackRetention
{
    /// <summary>Returns the number of deleted entries.</summary>
    Task<int> RemoveExpiredAsync(CancellationToken cancellationToken = default);
}

/// <summary>Business failure of feedback with a stable code.</summary>
public sealed class FeedbackException(string code, string message) : Exception(message)
{
    public const string Invalid = "feedback_invalid";
    public const string RateLimited = "feedback_rate_limited";

    public string Code { get; } = code;
}

/// <summary>Limits, wire names, retention and text normalization of feedback.</summary>
public static class FeedbackRules
{
    /// <summary>Counted in UTF-16 code units after trimming.</summary>
    public const int MaxTextLength = 2000;

    public const int MaxAreaLength = 100;

    public const int MaxClientLength = 100;

    public const int PreviewLength = 200;

    /// <summary>Entries per account in <see cref="RateWindow" />, for app and MCP together.</summary>
    public const int MaxPerWindow = 10;

    public static readonly TimeSpan RateWindow = TimeSpan.FromHours(24);

    /// <summary>Kept after an admin adopted or discarded it.</summary>
    public static readonly TimeSpan FinishedRetention = TimeSpan.FromDays(30);

    /// <summary>Kept at most after it arrived while nobody finished it.</summary>
    public static readonly TimeSpan OpenRetention = TimeSpan.FromDays(180);

    private static readonly (FeedbackCategory Category, string Wire)[] CategoryNames =
    [
        (FeedbackCategory.Bug, "bug"),
        (FeedbackCategory.Wish, "wish"),
        (FeedbackCategory.Question, "question"),
    ];

    public static string ToWire(FeedbackCategory category) =>
        CategoryNames.Single(name => name.Category == category).Wire;

    public static string ToWire(FeedbackSource source) => source == FeedbackSource.App ? "app" : "mcp";

    public static string ToWire(FeedbackStatus status) => status switch
    {
        FeedbackStatus.New => "new",
        FeedbackStatus.Seen => "seen",
        FeedbackStatus.Adopted => "adopted",
        _ => "discarded",
    };

    public static bool TryParse(string? value, out FeedbackCategory category)
    {
        foreach ((FeedbackCategory candidate, string wire) in CategoryNames)
        {
            if (string.Equals(wire, value?.Trim(), StringComparison.OrdinalIgnoreCase))
            {
                category = candidate;
                return true;
            }
        }

        category = default;
        return false;
    }

    /// <summary>
    /// Keeps line breaks and tabs, drops other control characters and trims; throws when the result is empty or longer
    /// than <see cref="MaxTextLength" />.
    /// </summary>
    public static string RequireValidText(string? text)
    {
        string normalized = StripControl(text, keepLineBreaks: true).Trim();
        if (normalized.Length == 0)
        {
            throw new FeedbackException(FeedbackException.Invalid, "The text must not be empty.");
        }

        if (normalized.Length > MaxTextLength)
        {
            throw new FeedbackException(
                FeedbackException.Invalid, $"The text may have at most {MaxTextLength} characters.");
        }

        return normalized;
    }

    /// <summary>A single-line optional value: control characters become spaces, empty becomes null.</summary>
    public static string? OptionalLine(string? value, int maxLength, string name)
    {
        string normalized = StripControl(value, keepLineBreaks: false).Trim();
        if (normalized.Length == 0)
        {
            return null;
        }

        return normalized.Length <= maxLength
            ? normalized
            : throw new FeedbackException(
                FeedbackException.Invalid, $"The {name} may have at most {maxLength} characters.");
    }

    /// <summary>The first <see cref="PreviewLength" /> characters of the text.</summary>
    public static string Preview(string text) =>
        text.Length <= PreviewLength ? text : text[..PreviewLength];

    private static string StripControl(string? value, bool keepLineBreaks)
    {
        if (string.IsNullOrEmpty(value)) return string.Empty;
        var builder = new StringBuilder(value.Length);
        foreach (char character in value)
        {
            if (!char.IsControl(character))
            {
                builder.Append(character);
            }
            else if (keepLineBreaks && character is '\n' or '\t')
            {
                builder.Append(character);
            }
            else if (character != '\r')
            {
                builder.Append(' ');
            }
        }

        return builder.ToString();
    }
}
