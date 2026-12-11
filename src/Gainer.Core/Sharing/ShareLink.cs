using System.Buffers.Text;
using System.Security.Cryptography;
using System.Text;
using Gainer.Core.Security;

namespace Gainer.Core.Sharing;

/// <summary>What a share link shows.</summary>
public enum ShareLinkKind
{
    /// <summary>One completed strength workout.</summary>
    Workout,

    /// <summary>One local day with workouts, nutrition, water, caffeine and activity.</summary>
    Day,

    /// <summary>One completed week from Monday to Sunday.</summary>
    Week,

    /// <summary>One completed calendar month.</summary>
    Month,

    /// <summary>One cardio session with a GPS track or a distance (#844).</summary>
    Cardio,
}

/// <summary>
/// A read-only snapshot the owner published on purpose under <c>/s/&lt;token&gt;</c>. Only the SHA-256 of the token is
/// stored; the snapshot holds exactly what the page shows. Revoking deletes the row.
/// </summary>
public sealed class ShareLink : UserOwnedEntity
{
    public Guid Id { get; init; }
    public byte[] TokenHash { get; init; } = [];
    public ShareLinkKind Kind { get; init; }
    public Guid? WorkoutId { get; init; }
    public DateOnly? LocalDate { get; init; }

    /// <summary>The shared cardio session of a cardio link; null for the other kinds.</summary>
    public Guid? CardioSessionId { get; init; }

    public string Title { get; init; } = string.Empty;
    public bool IncludeNotes { get; init; }
    public bool IncludeBodyWeight { get; init; }
    public bool IncludeMeals { get; init; }

    /// <summary>
    /// The page shows heart rate: switched on and a shared workout has a series (#843) or the shared cardio session has
    /// heart rate data (#844).
    /// </summary>
    public bool IncludeHeartRate { get; init; }

    public string? DisplayName { get; init; }
    public string Snapshot { get; init; } = "{}";
    public DateTime CreatedAtUtc { get; init; }
    public DateTime? ExpiresAtUtc { get; init; }
}

/// <summary>
/// The workout, day, week, month or cardio session a link shows; exactly one of the references fits the kind. A week has
/// its Monday as <see cref="LocalDate" />, a month its first day.
/// </summary>
public sealed record ShareLinkTarget(ShareLinkKind Kind, Guid? WorkoutId, DateOnly? LocalDate, Guid? CardioSessionId = null);

/// <summary>
/// The content switches of a link. A day without meals shows no foods and no meal names; on a week or month the meals
/// switch stands for the protein sources. Weeks and months have no notes and no heart rate; cardio sessions have no
/// body weight and no meals. Heart rate is off unless set: it is health data the owner chooses per link, and it is
/// stored as on only when a shared workout or the shared cardio session has heart rate data.
/// </summary>
public sealed record ShareLinkInclude(bool Notes, bool BodyWeight, bool Meals, bool HeartRate = false);

/// <summary>A request to share, as the app or the assistant sends it; <see cref="ShareLinkRules.Validate" /> checks it.</summary>
public sealed record ShareLinkRequest(
    ShareLinkKind Kind,
    Guid? WorkoutId,
    DateOnly? LocalDate,
    int? ExpiresInDays,
    ShareLinkInclude Include,
    string? DisplayName,
    Guid? CardioSessionId = null);

/// <summary>
/// A validated request: the meals switch is off for workouts, notes and heart rate are off for weeks and months, body
/// weight and meals are off for cardio sessions and the display name is normalized.
/// </summary>
public sealed record ValidShareLinkRequest(
    ShareLinkTarget Target,
    ShareLinkInclude Include,
    int? ExpiresInDays,
    string? DisplayName);

/// <summary>A link ready to store with its rendered title and serialized snapshot.</summary>
public sealed record ShareLinkDraft(ValidShareLinkRequest Request, string Title, string Snapshot);

/// <summary>A stored link; <see cref="Token" /> leaves the server only in this answer.</summary>
public sealed record CreatedShareLink(Guid Id, string Token, string Title, DateTime? ExpiresAtUtc);

/// <summary>One active link of the user, without token, hash and snapshot.</summary>
public sealed record ShareLinkSummary(
    Guid Id,
    ShareLinkTarget Target,
    string Title,
    ShareLinkInclude Include,
    string? DisplayName,
    DateTime CreatedAtUtc,
    DateTime? ExpiresAtUtc);

/// <summary>What the public page renders: the stored snapshot and the link's own footer values.</summary>
public sealed record SharedPage(string Snapshot, string? DisplayName, DateTime CreatedAtUtc, DateTime? ExpiresAtUtc);

/// <summary>Links of the session's user; the user always comes from the session.</summary>
public interface IShareLinkStore
{
    /// <summary>
    /// Stores the link with a new token. Throws <see cref="ShareLinkException" /> with
    /// <see cref="ShareLinkException.LimitReached" /> when the account already has <see cref="ShareLinkRules.MaxActiveLinks" />.
    /// </summary>
    Task<CreatedShareLink> CreateAsync(ShareLinkDraft draft, CancellationToken cancellationToken = default);

    /// <summary>Active links, newest first.</summary>
    Task<IReadOnlyList<ShareLinkSummary>> ListAsync(CancellationToken cancellationToken = default);

    /// <summary>One active link of the user; null for unknown, foreign or expired ids.</summary>
    Task<ShareLinkSummary?> FindAsync(Guid id, CancellationToken cancellationToken = default);

    /// <summary>Deletes the link with its snapshot; false for unknown or foreign ids.</summary>
    Task<bool> RevokeAsync(Guid id, CancellationToken cancellationToken = default);
}

/// <summary>
/// The anonymous lookup of the public page. It ignores the user filter on purpose and returns only links that are
/// well-formed, known, not expired and of an active account.
/// </summary>
public interface ISharedPageLookup
{
    Task<SharedPage?> FindAsync(string? token, CancellationToken cancellationToken = default);
}

/// <summary>Deletes expired links of all accounts.</summary>
public interface IShareLinkRetention
{
    /// <summary>Returns the number of deleted links.</summary>
    Task<int> RemoveExpiredAsync(CancellationToken cancellationToken = default);
}

/// <summary>Business failure of share links with a stable code.</summary>
public sealed class ShareLinkException(string code, string message) : Exception(message)
{
    public const string Invalid = "share_link_invalid";
    public const string TooLarge = "share_link_too_large";
    public const string NotFound = "share_link_not_found";
    public const string EmptyDay = "share_link_day_empty";
    public const string EmptyPeriod = "share_link_period_empty";
    public const string LimitReached = "share_link_limit_reached";

    public string Code { get; } = code;
}

/// <summary>Limits, token format, expiry and wire names of share links.</summary>
public static class ShareLinkRules
{
    public const int MaxActiveLinks = 50;
    public const int MaxTitleLength = 120;
    public const int MaxDisplayNameLength = 40;
    public const int MaxSnapshotBytes = 256 * 1024;
    public const int TokenLength = 22;
    public const int SchemaVersion = 1;

    /// <summary>Link creations per account and hour, for app and assistant together.</summary>
    public const int CreatePermitsPerHour = 30;

    /// <summary>Page calls per IP and minute under <c>/s/</c>.</summary>
    public const int PagePermitsPerMinute = 60;

    private const int TokenBytes = 16;

    /// <summary>A new token: 128 random bits as 22 Base64Url characters.</summary>
    public static string NewToken() => Base64Url.EncodeToString(RandomNumberGenerator.GetBytes(TokenBytes));

    /// <summary>The stored form of a token.</summary>
    public static byte[] HashToken(string token) => SHA256.HashData(Encoding.UTF8.GetBytes(token));

    /// <summary>True for exactly 22 characters of <c>A-Z</c>, <c>a-z</c>, <c>0-9</c>, <c>_</c> and <c>-</c>.</summary>
    public static bool IsWellFormedToken(string? token) =>
        token is { Length: TokenLength } && token.All(character =>
            char.IsAsciiLetterOrDigit(character) || character is '_' or '-');

    /// <summary>The path of the public page for a token.</summary>
    public static string PathOf(string token) => "/s/" + token;

    public static string ToWire(ShareLinkKind kind) => kind switch
    {
        ShareLinkKind.Workout => "workout",
        ShareLinkKind.Day => "day",
        ShareLinkKind.Week => "week",
        ShareLinkKind.Month => "month",
        _ => "cardio",
    };

    public static bool TryParseKind(string? value, out ShareLinkKind kind)
    {
        switch (value?.Trim().ToLowerInvariant())
        {
            case "workout":
                kind = ShareLinkKind.Workout;
                return true;
            case "day":
                kind = ShareLinkKind.Day;
                return true;
            case "week":
                kind = ShareLinkKind.Week;
                return true;
            case "month":
                kind = ShareLinkKind.Month;
                return true;
            case "cardio":
                kind = ShareLinkKind.Cardio;
                return true;
            default:
                kind = default;
                return false;
        }
    }

    /// <summary>
    /// Checks reference, expiry and display name. A workout needs only its id, a cardio session only its id; a day,
    /// week or month only its date, a week the Monday and a month the first day. The meals switch is stored as false for
    /// workouts, the notes and heart rate switches as false for weeks and months, body weight and meals as false for
    /// cardio sessions. Whether the period is completed depends on today and is checked by the builder, as is whether a
    /// workout or a cardio session has heart rate.
    /// </summary>
    public static ValidShareLinkRequest Validate(ShareLinkRequest request)
    {
        ArgumentNullException.ThrowIfNull(request);
        ShareLinkTarget target = Target(request);
        CheckPeriodStart(target);
        if (request.ExpiresInDays is not (null or 7 or 30))
        {
            throw new ShareLinkException(ShareLinkException.Invalid, "expiresInDays must be 7, 30 or null.");
        }

        ShareLinkInclude include = target.Kind switch
        {
            ShareLinkKind.Workout => request.Include with { Meals = false },
            ShareLinkKind.Week or ShareLinkKind.Month => request.Include with { Notes = false, HeartRate = false },
            ShareLinkKind.Cardio => request.Include with { BodyWeight = false, Meals = false },
            _ => request.Include,
        };
        return new ValidShareLinkRequest(target, include, request.ExpiresInDays, DisplayName(request.DisplayName));
    }

    /// <summary>The single reference that fits the kind; any other combination is invalid.</summary>
    private static ShareLinkTarget Target(ShareLinkRequest request) => request switch
    {
        { Kind: ShareLinkKind.Workout, WorkoutId: { } id, LocalDate: null, CardioSessionId: null } when id != Guid.Empty =>
            new ShareLinkTarget(ShareLinkKind.Workout, id, null),
        { Kind: ShareLinkKind.Day or ShareLinkKind.Week or ShareLinkKind.Month, LocalDate: { } date, WorkoutId: null, CardioSessionId: null } =>
            new ShareLinkTarget(request.Kind, null, date),
        { Kind: ShareLinkKind.Cardio, CardioSessionId: { } session, WorkoutId: null, LocalDate: null } when session != Guid.Empty =>
            new ShareLinkTarget(ShareLinkKind.Cardio, null, null, session),
        _ => throw new ShareLinkException(
            ShareLinkException.Invalid,
            "A workout link needs only workoutId, a cardio link only cardioSessionId, a day, week or month link only localDate."),
    };

    /// <summary>
    /// A week starts on a Monday, a month on its first day. Both lie at least a year after
    /// <see cref="DateOnly.MinValue" />, so the look-backs for weights, activity and the previous week stay representable.
    /// </summary>
    private static void CheckPeriodStart(ShareLinkTarget target)
    {
        if (target.Kind is not (ShareLinkKind.Week or ShareLinkKind.Month))
        {
            return;
        }

        DateOnly start = target.LocalDate!.Value;
        if (target.Kind == ShareLinkKind.Week && start.DayOfWeek != DayOfWeek.Monday)
        {
            throw new ShareLinkException(ShareLinkException.Invalid, "A week link needs the Monday as localDate.");
        }

        if (target.Kind == ShareLinkKind.Month && start.Day != 1)
        {
            throw new ShareLinkException(ShareLinkException.Invalid, "A month link needs the first day as localDate.");
        }

        if (start < DateOnly.MinValue.AddYears(1))
        {
            throw new ShareLinkException(ShareLinkException.Invalid, "The period lies too far in the past.");
        }
    }

    /// <summary>
    /// The last day of a week or month link; null for workouts and days. A period is completed once this day lies
    /// before today. A period reaching past <see cref="DateOnly.MaxValue" /> ends there, so it is never completed.
    /// </summary>
    public static DateOnly? PeriodEnd(ShareLinkTarget target)
    {
        ArgumentNullException.ThrowIfNull(target);
        DateOnly last = DateOnly.MaxValue;
        return target switch
        {
            { Kind: ShareLinkKind.Week, LocalDate: { } monday } => monday > last.AddDays(-6) ? last : monday.AddDays(6),
            { Kind: ShareLinkKind.Month, LocalDate: { } first } =>
                first > last.AddMonths(-1) ? last : first.AddMonths(1).AddDays(-1),
            _ => null,
        };
    }

    /// <summary>Trimmed, control characters as spaces, empty as null; longer than 40 characters is invalid.</summary>
    public static string? DisplayName(string? value)
    {
        string normalized = new string((value ?? string.Empty)
            .Select(character => char.IsControl(character) ? ' ' : character)
            .ToArray()).Trim();
        if (normalized.Length == 0)
        {
            return null;
        }

        return normalized.Length <= MaxDisplayNameLength
            ? normalized
            : throw new ShareLinkException(
                ShareLinkException.Invalid, $"The display name may have at most {MaxDisplayNameLength} characters.");
    }

    /// <summary>The expiry of a link created at <paramref name="nowUtc" />; null keeps it until revoked.</summary>
    public static DateTime? ExpiresAt(DateTime nowUtc, int? expiresInDays) =>
        expiresInDays is { } days ? nowUtc.AddDays(days) : null;

    /// <summary>The title cut to <see cref="MaxTitleLength" /> characters with an ellipsis.</summary>
    public static string ClipTitle(string title)
    {
        string trimmed = title.Trim();
        if (trimmed.Length <= MaxTitleLength)
        {
            return trimmed;
        }

        // Never split a surrogate pair: an emoji at the cut goes as a whole.
        int cut = MaxTitleLength - 1;
        if (char.IsHighSurrogate(trimmed[cut - 1]))
        {
            cut--;
        }

        return trimmed[..cut].TrimEnd() + "…";
    }
}
