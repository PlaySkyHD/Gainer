using System.ComponentModel;
using Gainer.Api.Connectors;
using Gainer.Api.Sharing;
using Gainer.Core.Security;
using Gainer.Core.Sharing;
using ModelContextProtocol;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>What a share link shows besides the fixed content; heart rate only when the page shows it.</summary>
public sealed record ShareLinkIncludeResult(bool Notes, bool BodyWeight, bool Meals, bool HeartRate);

/// <summary>One active share link of the user, without its address.</summary>
public sealed record ShareLinkResult(
    Guid Id,
    string Kind,
    Guid? WorkoutId,
    DateOnly? Date,
    string Title,
    ShareLinkIncludeResult Include,
    string? DisplayName,
    DateTime CreatedAt,
    DateTime? ExpiresAt);

/// <summary>The active share links of the user, newest first.</summary>
public sealed record ShareLinkListResult(IReadOnlyList<ShareLinkResult> Links, int MaxActiveLinks);

/// <summary>A created link; <see cref="Url" /> appears only in this result.</summary>
public sealed record ShareLinkCreatedResult(Guid Id, string Url, string Title, DateTime? ExpiresAt);

/// <summary>
/// Share links: a read-only snapshot of a finished workout, a day, a completed week or month under a public address. Creating and ending need the
/// write permission and the user's confirmation; listing is open to every connection and never returns an address.
/// </summary>
[McpServerToolType]
public sealed class GainerShareTools(
    ShareLinkService service,
    IShareLinkStore store,
    ConnectorConfirmations confirmations,
    ConnectorEndpoints endpoints,
    IUserContext userContext)
{
    [McpServerTool(Name = "list_share_links", Title = "Geteilte Links", ReadOnly = true, Idempotent = true,
        OpenWorld = false, UseStructuredContent = true)]
    [Description("The user's active share links (public read-only snapshots of a workout, day, week or month), newest " +
        "first, with id, kind, the workout or the date (a week's Monday, a month's first day), title, what they show, display name, creation and expiry. The address is never " +
        "listed: it appears only once when a link is created.")]
    public async Task<ShareLinkListResult> ListShareLinks(CancellationToken cancellationToken = default)
    {
        IReadOnlyList<ShareLinkSummary> links = await store.ListAsync(cancellationToken);
        return new ShareLinkListResult(links.Select(ToResult).ToArray(), ShareLinkRules.MaxActiveLinks);
    }

    [McpServerTool(Name = "create_share_link", Title = "Link zum Teilen erstellen", ReadOnly = false,
        Destructive = false, Idempotent = false, OpenWorld = true, UseStructuredContent = true)]
    [Description("Publishes a read-only snapshot of one finished workout (kind workout, workoutId from list_workouts), " +
        "one day (kind day, date), one completed week (kind week, date is its Monday) or one completed month (kind " +
        "month, date is its first day) under a public link that anyone with the link can open; search engines are kept " +
        "out. Use it only when the user asks to share. Always needs the user's confirmation: the first call publishes " +
        "nothing and returns a summary of what becomes public and a confirmationToken (unless the client asks the user " +
        "itself); show the summary, and only after the user agrees call again with the same arguments and the token. " +
        "The result of that call holds the address; give the link only from it. Body weight, notes and the meals of a " +
        "day are shown only when switched on; on a week or month includeMeals shows the protein sources by food name " +
        "and notes are never shown. A workout or day shows the energy of each workout with its origin; heart rate " +
        "(average, maximum, curve, per working set and recovery per exercise) only with includeHeartRate and a recorded " +
        "series. A week or month must be over. At most 50 active links and 30 new links per hour.")]
    public async Task<WriteResult<ShareLinkCreatedResult>> CreateShareLink(
        RequestContext<CallToolRequestParams> request,
        [Description("workout, day, week or month.")] string kind,
        [Description("Id of a finished workout, from list_workouts; only for kind workout.")] Guid? workoutId = null,
        [Description("Local day (YYYY-MM-DD) for kind day, week (its Monday) or month (its first day).")] DateOnly? date = null,
        [Description("7 or 30 days; omitted keeps the link until the user ends it.")] int? expiresInDays = null,
        [Description("Show notes of the workout, its exercises and sets; not for week or month. Default false.")] bool includeNotes = false,
        [Description("Show body weight, weight-related values and volume of bodyweight exercises. Default false.")]
        bool includeBodyWeight = false,
        [Description("Show the foods and meals of a day, or the protein sources by food name of a week or month; not for kind workout. Default true.")] bool includeMeals = true,
        [Description("Show the heart rate of a workout or of the day's workouts when one was recorded; not for week or month. Default true.")]
        bool includeHeartRate = true,
        [Description("Name shown on the page, at most 40 UTF-16 code units (an emoji usually counts two); omitted shows none.")] string? displayName = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        Guid userId = userContext.UserId ?? throw new McpException("No user.");
        if (!ShareLinkRules.TryParseKind(kind, out ShareLinkKind parsed))
        {
            throw new McpException("kind must be workout, day, week or month.");
        }

        var shareRequest = new ShareLinkRequest(
            parsed,
            workoutId,
            date,
            expiresInDays,
            new ShareLinkInclude(includeNotes, includeBodyWeight, includeMeals, includeHeartRate),
            displayName);
        ShareLinkPreview preview = await RunAsync(() => service.PreviewAsync(shareRequest, cancellationToken));
        string question = Summary(preview, heartRateHidden: !includeHeartRate);
        string operation = string.Join('|',
            ShareLinkRules.ToWire(parsed), workoutId, date?.ToString("O"), expiresInDays,
            preview.Request.Include.Notes, preview.Request.Include.BodyWeight, preview.Request.Include.Meals,
            preview.Request.Include.HeartRate, preview.Request.DisplayName, preview.Title);
        if (confirmations.Check<ShareLinkCreatedResult>(request, userId, operation, question, confirmationToken) is { } pending)
        {
            return pending;
        }

        CreatedShareLink created = await RunAsync(() => service.CreateAsync(shareRequest, cancellationToken));
        string url = endpoints.Origin + ShareLinkRules.PathOf(created.Token);
        return new WriteResult<ShareLinkCreatedResult>(
            WriteStatus.Done,
            $"Link erstellt: {url} – öffentlich für alle mit dem Link, {Until(created.ExpiresAtUtc)}.",
            Result: new ShareLinkCreatedResult(created.Id, url, created.Title, created.ExpiresAtUtc));
    }

    [McpServerTool(Name = "revoke_share_link", Title = "Geteilten Link beenden", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Ends one of the user's share links; its page is gone at once and the snapshot is deleted. Needs the " +
        "user's confirmation: the first call ends nothing and returns a summary and a confirmationToken (unless the " +
        "client asks the user itself); show the summary, and only after the user agrees call again with the same " +
        "linkId and the token. Ids come from list_share_links.")]
    public async Task<WriteResult<ShareLinkResult>> RevokeShareLink(
        RequestContext<CallToolRequestParams> request,
        [Description("Id of the link, from list_share_links.")] Guid linkId,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        Guid userId = userContext.UserId ?? throw new McpException("No user.");
        ShareLinkSummary link = await store.FindAsync(linkId, cancellationToken) ?? throw NotFound();
        string question = $"Link „{link.Title}“ beenden? Die Seite ist danach für niemanden mehr erreichbar.";
        if (confirmations.Check<ShareLinkResult>(request, userId, linkId.ToString(), question, confirmationToken) is { } pending)
        {
            return pending;
        }

        if (!await store.RevokeAsync(linkId, cancellationToken))
        {
            throw NotFound();
        }

        return new WriteResult<ShareLinkResult>(WriteStatus.Done, $"Link „{link.Title}“ beendet.", Result: ToResult(link));
    }

    /// <summary>
    /// What becomes public: kind, title, contents, hidden parts and the expiry. <paramref name="heartRateHidden" />
    /// names „Puls“ as hidden on a workout or day whose heart rate switch is off.
    /// </summary>
    internal static string Summary(ShareLinkPreview preview, bool heartRateHidden = false)
    {
        ArgumentNullException.ThrowIfNull(preview);
        ShareLinkKind kind = preview.Request.Target.Kind;
        (string included, string hidden) = SharePage.Contents(preview.Request.Include, kind, heartRateHidden);
        string name = preview.Request.DisplayName is { } displayName ? $" Angezeigter Name: {displayName}." : string.Empty;
        return $"Öffentlichen Link erstellen? Art: {SharePage.KindName(kind)}. Titel: {preview.Title}. " +
            $"Enthalten: {included}. Ausgeblendet: {hidden}. Gültig {Until(preview.ExpiresAtUtc)}.{name} " +
            "Öffentlich für alle mit dem Link, nicht in Suchmaschinen.";
    }

    private static string Until(DateTime? expiresAtUtc) => expiresAtUtc is { } expires
        ? "bis " + ShareFormat.Date(DateOnly.FromDateTime(SharePage.Local(expires)))
        : "bis du ihn beendest";

    private static ShareLinkResult ToResult(ShareLinkSummary link) => new(
        link.Id,
        ShareLinkRules.ToWire(link.Target.Kind),
        link.Target.WorkoutId,
        link.Target.LocalDate,
        link.Title,
        new ShareLinkIncludeResult(link.Include.Notes, link.Include.BodyWeight, link.Include.Meals, link.Include.HeartRate),
        link.DisplayName,
        link.CreatedAtUtc,
        link.ExpiresAtUtc);

    private static McpException NotFound() => new("Not found. Read the active links with list_share_links.");

    private static async Task<T> RunAsync<T>(Func<Task<T>> action)
    {
        try
        {
            return await action();
        }
        catch (ShareLinkException exception)
        {
            throw new McpException(exception.Code switch
            {
                ShareLinkException.NotFound =>
                    "share_link_not_found: no finished workout with this id.",
                ShareLinkException.EmptyDay =>
                    "share_link_day_empty: no workout, food, water or activity on this day; there is nothing to share yet.",
                ShareLinkException.EmptyPeriod =>
                    "share_link_period_empty: no workout, cardio, food, steps or weight in this week or month; there is nothing to share.",
                ShareLinkException.LimitReached =>
                    $"share_link_limit_reached: at most {ShareLinkRules.MaxActiveLinks} active links; end one with revoke_share_link first.",
                ShareLinkCreateLimiter.RateLimited =>
                    $"rate_limited: at most {ShareLinkRules.CreatePermitsPerHour} new links per hour; try again later.",
                _ => $"{exception.Code}: {exception.Message}",
            });
        }
    }
}
