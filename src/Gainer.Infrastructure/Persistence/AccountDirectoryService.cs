using Gainer.Core.Access;
using Microsoft.EntityFrameworkCore;
using IdentityStore = Microsoft.AspNetCore.Identity.EntityFrameworkCore.IdentityDbContext<
    Gainer.Infrastructure.Persistence.AppUser,
    Microsoft.AspNetCore.Identity.IdentityRole<System.Guid>,
    System.Guid>;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Reads only the Identity fields needed by account operators and time and reason of a deletion request. It never reads
/// fitness data.
/// </summary>
public sealed class AccountDirectoryService(IdentityStore database) : IAccountDirectoryService
{
    /// <inheritdoc />
    public async Task<IReadOnlyList<AccountIdentitySummary>> ListAsync(
        CancellationToken cancellationToken = default)
    {
        IQueryable<Guid> operatorIds = AccountOperatorQueries.OperatorIds(database);
        IQueryable<AccountDeletionRequest> requests = DeletionRequests();
        var rows = await database.Users
            .AsNoTracking()
            .Select(user => new
            {
                user.Id,
                Email = user.Email ?? user.UserName ?? string.Empty,
                user.IsActive,
                user.EmailConfirmed,
                IsAccountOperator = operatorIds.Contains(user.Id),
                Request = requests
                    .Where(request => request.UserId == user.Id)
                    .Select(request => new { request.Reason, request.RequestedAtUtc })
                    .FirstOrDefault(),
                user.NormalizedEmail,
            })
            // Marked accounts first, oldest request first; then the rest by email.
            .OrderBy(row => row.Request == null)
            .ThenBy(row => row.Request!.RequestedAtUtc)
            .ThenBy(row => row.NormalizedEmail)
            .ToListAsync(cancellationToken);
        return rows
            .Select(row => new AccountIdentitySummary(
                row.Id,
                row.Email,
                row.IsActive,
                row.IsAccountOperator,
                AccountOperatorQueries.StatusOf(row.EmailConfirmed, row.IsActive),
                row.Request is null
                    ? null
                    : new DateTimeOffset(DateTime.SpecifyKind(row.Request.RequestedAtUtc, DateTimeKind.Utc)),
                row.Request?.Reason))
            .ToList();
    }

    /// <inheritdoc />
    public Task<int> CountDeletionRequestsAsync(CancellationToken cancellationToken = default) =>
        DeletionRequests().CountAsync(cancellationToken);

    // Across accounts on purpose: only reason and time leave these queries.
    private IQueryable<AccountDeletionRequest> DeletionRequests() =>
        database.Set<AccountDeletionRequest>().AsNoTracking().IgnoreQueryFilters();

    /// <inheritdoc />
    public Task<bool> IsActiveAccountOperatorAsync(Guid accountId, CancellationToken cancellationToken = default) =>
        AccountOperatorQueries.ActiveOperators(database)
            .AnyAsync(user => user.Id == accountId, cancellationToken);
}

/// <summary>Shared queries over the admin role, always read fresh from the database.</summary>
internal static class AccountOperatorQueries
{
    internal static readonly string NormalizedOperatorRole = AccountRoles.Operator.ToUpperInvariant();

    /// <summary>IDs of every account with the admin role, active or not.</summary>
    internal static IQueryable<Guid> OperatorIds(IdentityStore database) =>
        from userRole in database.UserRoles.AsNoTracking()
        join role in database.Roles.AsNoTracking() on userRole.RoleId equals role.Id
        where role.NormalizedName == NormalizedOperatorRole
        select userRole.UserId;

    /// <summary>Accounts that accepted their invitation, are active and have the admin role.</summary>
    internal static IQueryable<AppUser> ActiveOperators(IdentityStore database)
    {
        IQueryable<Guid> operatorIds = OperatorIds(database);
        return database.Users
            .AsNoTracking()
            .Where(user => user.IsActive && user.EmailConfirmed && operatorIds.Contains(user.Id));
    }

    internal static AccountLifecycleStatus StatusOf(bool emailConfirmed, bool isActive)
    {
        if (!emailConfirmed)
        {
            return AccountLifecycleStatus.Pending;
        }

        return isActive ? AccountLifecycleStatus.Active : AccountLifecycleStatus.Deactivated;
    }
}
