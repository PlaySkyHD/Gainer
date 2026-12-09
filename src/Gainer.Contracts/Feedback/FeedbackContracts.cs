namespace Gainer.Contracts.Feedback;

/// <summary>Feedback from the app form.</summary>
/// <param name="Category"><c>bug</c>, <c>wish</c> or <c>question</c>.</param>
/// <param name="Area">Optional place in the app, at most 100 characters.</param>
/// <param name="Text">1 to 2000 characters after trimming.</param>
/// <param name="Client">App version, such as <c>1.4.0 (212)</c>, at most 100 characters.</param>
public sealed record SubmitFeedbackRequest(string? Category, string? Area, string? Text, string? Client);

/// <summary>Id of the stored feedback.</summary>
public sealed record SubmitFeedbackResponse(Guid Id);

/// <summary>One row of the admin feedback list; <c>Preview</c> holds the first 200 characters.</summary>
public sealed record FeedbackSummaryResponse(
    Guid Id,
    string Category,
    string? Area,
    string Source,
    string? Client,
    DateTimeOffset CreatedAt,
    string Status,
    string Email,
    string Preview);

/// <summary>Admin feedback list of one status filter and the number of new entries across all filters.</summary>
public sealed record FeedbackListResponse(int NewCount, IReadOnlyList<FeedbackSummaryResponse> Items);

/// <summary>Full feedback for the admin detail.</summary>
public sealed record FeedbackDetailResponse(
    Guid Id,
    string Category,
    string? Area,
    string Source,
    string? Client,
    DateTimeOffset CreatedAt,
    DateTimeOffset StatusChangedAt,
    string Status,
    string Email,
    string Text);

/// <summary>Finishes a feedback: <c>adopted</c> or <c>discarded</c>.</summary>
public sealed record SetFeedbackStatusRequest(string? Status);
