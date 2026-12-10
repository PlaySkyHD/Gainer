using Gainer.Core.Access;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;
using IdentityStore = Microsoft.AspNetCore.Identity.EntityFrameworkCore.IdentityDbContext<
    Gainer.Infrastructure.Persistence.AppUser,
    Microsoft.AspNetCore.Identity.IdentityRole<System.Guid>,
    System.Guid>;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Identity-only account status and admin-role management. Every change that can lower the number of active admins
/// runs in one transaction that first locks the admin role row, so concurrent changes are checked one after another.
/// It sees the Identity tables only, never fitness data.
/// </summary>
public sealed class AccountStatusService(
    IdentityStore database,
    UserManager<AppUser> userManager,
    IDeviceSessionService deviceSessions,
    TimeProvider timeProvider) : IAccountStatusService
{
    // Serializes every change that can lower the number of active admins. Under READ COMMITTED the waiting transaction
    // then counts with the other one's committed state.
    private const string LockOperatorRoleSql =
        """SELECT "Id" FROM identity.roles WHERE "NormalizedName" = {0} FOR UPDATE""";

    /// <inheritdoc />
    public async Task<AccountChangeResult> SetActiveAsync(
        Guid accountId,
        bool isActive,
        CancellationToken cancellationToken = default)
    {
        await using IDbContextTransaction transaction = await BeginLockedAsync(cancellationToken);
        AccountChangeResult result = await ChangeActiveLockedAsync(accountId, isActive, cancellationToken);
        if (result != AccountChangeResult.Changed)
        {
            return result;
        }

        if (isActive)
        {
            // Reactivated: the operator settled the deletion request, so lists and the banner stop counting it.
            await database.Set<AccountDeletionRequest>()
                .IgnoreQueryFilters()
                .Where(request => request.UserId == accountId)
                .ExecuteDeleteAsync(CancellationToken.None);
        }

        await transaction.CommitAsync(CancellationToken.None);
        return AccountChangeResult.Changed;
    }

    /// <inheritdoc />
    public async Task<AccountChangeResult> LockForDeletionAsync(
        Guid accountId,
        AccountDeletionRequestReason reason,
        CancellationToken cancellationToken = default)
    {
        await using IDbContextTransaction transaction = await BeginLockedAsync(cancellationToken);
        AccountChangeResult result = await ChangeActiveLockedAsync(accountId, false, cancellationToken);
        if (result != AccountChangeResult.Changed)
        {
            return result;
        }

        DateTime nowUtc = timeProvider.GetUtcNow().UtcDateTime;
        string reasonName = reason.ToString();
        // A repeated request keeps the first reason and time.
        await database.Database.ExecuteSqlInterpolatedAsync(
            $"""
            INSERT INTO identity.account_deletion_requests ("UserId", "Reason", "RequestedAtUtc")
            VALUES ({accountId}, {reasonName}, {nowUtc})
            ON CONFLICT ("UserId") DO NOTHING
            """,
            CancellationToken.None);
        if (reason == AccountDeletionRequestReason.ConsentWithdrawn)
        {
            await database.Database.ExecuteSqlInterpolatedAsync(
                $"""
                INSERT INTO identity.health_consents ("UserId", "Version", "GrantedAtUtc", "RevokedAtUtc")
                VALUES ({accountId}, NULL, NULL, {nowUtc})
                ON CONFLICT ("UserId") DO UPDATE SET "RevokedAtUtc" = EXCLUDED."RevokedAtUtc"
                """,
                CancellationToken.None);
        }

        await transaction.CommitAsync(CancellationToken.None);
        return AccountChangeResult.Changed;
    }

    /// <summary>Changes the active state inside the locked transaction; the caller commits.</summary>
    private async Task<AccountChangeResult> ChangeActiveLockedAsync(
        Guid accountId,
        bool isActive,
        CancellationToken cancellationToken)
    {
        AppUser? user = await FindFreshAsync(accountId, cancellationToken);
        if (user is null)
        {
            return AccountChangeResult.NotFound;
        }

        if (!isActive && await WouldLeaveNoActiveOperatorAsync(user.Id, cancellationToken))
        {
            return AccountChangeResult.LastAccountOperator;
        }

        user.IsActive = isActive;
        IdentityResult result = await userManager.UpdateSecurityStampAsync(user);
        if (!result.Succeeded)
        {
            throw new InvalidOperationException("The account status could not be updated.");
        }

        if (!isActive)
        {
            // Same transaction: a deactivated account never keeps a session. The revoked sessions stay as markers,
            // so the account's devices learn that it is locked and, later, that it was deleted.
            await deviceSessions.RevokeAllAsync(accountId, CancellationToken.None);
            await deviceSessions.RemoveExpiredSignalsAsync(CancellationToken.None);
            // Deactivation, a deletion request and a withdrawn health consent end every public share link.
            await database.Database.ExecuteSqlInterpolatedAsync(
                $"""DELETE FROM tracking.share_links WHERE "UserId" = {accountId}""",
                CancellationToken.None);
        }

        return AccountChangeResult.Changed;
    }

    /// <inheritdoc />
    public async Task<AccountChangeResult> SetAccountOperatorAsync(
        Guid accountId,
        bool isAccountOperator,
        CancellationToken cancellationToken = default)
    {
        await using IDbContextTransaction transaction = await BeginLockedAsync(cancellationToken);
        AppUser? user = await FindFreshAsync(accountId, cancellationToken);
        if (user is null)
        {
            return AccountChangeResult.NotFound;
        }

        if (!user.IsActive || !user.EmailConfirmed)
        {
            return AccountChangeResult.AccountNotActive;
        }

        bool hasRole = await AccountOperatorQueries.OperatorIds(database)
            .AnyAsync(id => id == user.Id, cancellationToken);
        if (hasRole == isAccountOperator)
        {
            return AccountChangeResult.Changed;
        }

        if (!isAccountOperator && await WouldLeaveNoActiveOperatorAsync(user.Id, cancellationToken))
        {
            return AccountChangeResult.LastAccountOperator;
        }

        IdentityResult result = isAccountOperator
            ? await userManager.AddToRoleAsync(user, AccountRoles.Operator)
            : await userManager.RemoveFromRoleAsync(user, AccountRoles.Operator);
        if (!result.Succeeded)
        {
            throw new InvalidOperationException("The admin role could not be changed.");
        }

        await transaction.CommitAsync(CancellationToken.None);
        return AccountChangeResult.Changed;
    }

    private async Task<IDbContextTransaction> BeginLockedAsync(CancellationToken cancellationToken)
    {
        IDbContextTransaction transaction = await database.Database.BeginTransactionAsync(cancellationToken);
        await database.Database.ExecuteSqlRawAsync(
            LockOperatorRoleSql,
            [AccountOperatorQueries.NormalizedOperatorRole],
            cancellationToken);
        return transaction;
    }

    /// <summary>Reads the account after the lock, also when this scope already tracks an older copy.</summary>
    private async Task<AppUser?> FindFreshAsync(Guid accountId, CancellationToken cancellationToken)
    {
        AppUser? user = await database.Users.FindAsync([accountId], cancellationToken);
        if (user is not null)
        {
            await database.Entry(user).ReloadAsync(cancellationToken);
        }

        return user;
    }

    /// <summary>True when the account is an active admin and no other active admin exists.</summary>
    private async Task<bool> WouldLeaveNoActiveOperatorAsync(Guid accountId, CancellationToken cancellationToken)
    {
        IQueryable<AppUser> activeOperators = AccountOperatorQueries.ActiveOperators(database);
        return await activeOperators.AnyAsync(user => user.Id == accountId, cancellationToken)
            && !await activeOperators.AnyAsync(user => user.Id != accountId, cancellationToken);
    }
}
