using System.ComponentModel;
using System.Security.Claims;
using Gainer.Api.Security;
using Gainer.Core.Access;
using Gainer.Core.Feedback;
using Gainer.Core.Security;
using ModelContextProtocol;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>
/// Feedback to the operators of Gainer. Every connection may send it, also one that may only read: the text leaves the
/// user's private data for the admins, so it always needs the user's confirmation, and the tool never attaches data of
/// the user by itself.
/// </summary>
[McpServerToolType]
public sealed class GainerFeedbackTools(
    IFeedbackService feedback,
    IDeviceSessionService sessions,
    ConnectorConfirmations confirmations,
    ConnectorWriteDeduplicator deduplicator,
    IUserContext userContext)
{
    /// <summary>Name of the tool that connections without write permission may also see and call.</summary>
    public const string SubmitFeedbackTool = "submit_feedback";

    private const string RepeatSummary = "Schon gesendet: Dasselbe Feedback kam vor weniger als 2 Minuten an und wurde " +
        "nicht erneut gespeichert.";

    [McpServerTool(Name = SubmitFeedbackTool, Title = "Feedback senden", ReadOnly = false, Destructive = false,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Sends feedback about Gainer to its operators: a bug, a wish or a question. Offer it when a Gainer tool " +
        "fails or the user reports a problem or a wish about Gainer. Write a short factual report: what happened, what " +
        "was expected, which tool or app screen. Never include health values (weight, calories, meals, training " +
        "figures) or names, and attach no other data of the user. Show the user the exact text first. Needs the user's " +
        "confirmation: the first call sends nothing and returns a summary and a confirmationToken (unless the client " +
        "asks the user itself); only after the user agrees call again with the same arguments and the token. At most " +
        "10 feedback entries per day.")]
    public async Task<WriteResult<FeedbackSentResult>> SubmitFeedback(
        RequestContext<CallToolRequestParams> request,
        [Description("bug, wish or question.")] string category,
        [Description("The report, 1 to 2000 characters, without health values or names.")] string text,
        [Description("Optional: the Gainer tool name or app area it concerns, at most 100 characters.")] string? area = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(request);
        if (!FeedbackRules.TryParse(category, out FeedbackCategory parsed))
        {
            throw new McpException("category must be one of: bug, wish, question.");
        }

        (string normalizedText, string? normalizedArea) = Valid(text, area);
        Guid userId = userContext.UserId ?? throw new McpException("No user.");
        string wire = FeedbackRules.ToWire(parsed);
        string operation = string.Join('\u001f', wire, normalizedArea ?? string.Empty, normalizedText);
        string question = $"Dieses Feedback an das Gainer-Team senden? Art: {Label(parsed)}" +
            (normalizedArea is null ? string.Empty : $", Bereich: {normalizedArea}") + $". Text: „{normalizedText}“";
        if (confirmations.Check<FeedbackSentResult>(request, userId, operation, question, confirmationToken) is { } pending)
        {
            return pending;
        }

        return await deduplicator.RunOnceAsync(
            request.User,
            SubmitFeedbackTool,
            operation,
            again: false,
            async () =>
            {
                string? client = await ClientNameAsync(request.User, userId, cancellationToken);
                try
                {
                    await feedback.SubmitAsync(
                        new FeedbackSubmission(parsed, normalizedArea, normalizedText, FeedbackSource.Mcp, client),
                        cancellationToken);
                }
                catch (FeedbackException exception) when (exception.Code == FeedbackException.RateLimited)
                {
                    throw new McpException("Heute schon 10 Rückmeldungen gesendet, bitte morgen erneut.");
                }
                catch (FeedbackException exception)
                {
                    throw new McpException(exception.Message);
                }

                return new WriteResult<FeedbackSentResult>(
                    WriteStatus.Done, "Feedback gesendet. Danke!", Result: new FeedbackSentResult(wire));
            },
            cancellationToken,
            RepeatSummary);
    }

    /// <summary>The name of the connected app from its connector session, cut to the stored length.</summary>
    private async Task<string?> ClientNameAsync(ClaimsPrincipal? user, Guid userId, CancellationToken cancellationToken)
    {
        if (!Guid.TryParse(user?.FindFirstValue(GainerIdentityOptions.DeviceSessionClaimType), out Guid sessionId))
        {
            return null;
        }

        IReadOnlyList<ConnectorSessionSummary> connectors = await sessions.ListConnectorsAsync(userId, cancellationToken);
        string? name = connectors.FirstOrDefault(item => item.SessionId == sessionId)?.Name;
        return name is null || name.Length <= FeedbackRules.MaxClientLength
            ? name
            : name[..FeedbackRules.MaxClientLength];
    }

    private static (string Text, string? Area) Valid(string text, string? area)
    {
        try
        {
            return (FeedbackRules.RequireValidText(text),
                FeedbackRules.OptionalLine(area, FeedbackRules.MaxAreaLength, "area"));
        }
        catch (FeedbackException exception)
        {
            throw new McpException(exception.Message);
        }
    }

    private static string Label(FeedbackCategory category) => category switch
    {
        FeedbackCategory.Bug => "Fehler",
        FeedbackCategory.Wish => "Wunsch",
        _ => "Frage",
    };
}

/// <summary>What was sent; no id and nothing about who reads it.</summary>
public sealed record FeedbackSentResult(string Category);
