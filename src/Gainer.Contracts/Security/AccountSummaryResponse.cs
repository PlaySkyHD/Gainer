namespace Gainer.Contracts.Security;

/// <summary>Identity-only account metadata visible to an account operator.</summary>
/// <param name="AccountId">The account's ID.</param>
/// <param name="Email">The account's email address.</param>
/// <param name="IsActive">Whether the account may sign in.</param>
/// <param name="IsAccountOperator">Whether the account is an admin of the account management.</param>
/// <param name="Status">
/// <c>active</c>, <c>pending</c> (invitation not accepted yet) or <c>deactivated</c>. Always set by the server; optional
/// only for older clients.
/// </param>
/// <param name="DeletionRequestedAt">When the locked account asked for deletion, otherwise null.</param>
/// <param name="DeletionRequestReason">
/// <c>consent_withdrawn</c> or <c>deletion_requested</c> while the account is marked for deletion, otherwise null.
/// </param>
public sealed record AccountSummaryResponse(
    Guid AccountId,
    string Email,
    bool IsActive,
    bool? IsAccountOperator = null,
    string? Status = null,
    DateTimeOffset? DeletionRequestedAt = null,
    string? DeletionRequestReason = null);

/// <summary>Number of accounts marked for deletion that the operator still has to delete.</summary>
public sealed record DeletionRequestCountResponse(int Count);
