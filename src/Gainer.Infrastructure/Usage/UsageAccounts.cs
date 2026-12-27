using Gainer.Core.Access;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Usage;

/// <summary>How many accounts exist and used Gainer recently; numbers only.</summary>
internal sealed record UsageAccounts(
    int Total,
    int New30Days,
    int Active24Hours,
    int Active7Days,
    int Active30Days,
    int App24Hours,
    int App7Days,
    int Assistant24Hours,
    int Assistant7Days)
{
    /// <summary>
    /// Counts enabled accounts that accepted their invitation. An account is active when one of its sessions signed in or
    /// renewed its access within the window; access tokens last 15 minutes, so that is about how exact the time is.
    /// </summary>
    public static async Task<UsageAccounts> ReadAsync(
        AppDbContext context, DateTimeOffset now, CancellationToken cancellationToken)
    {
        DateTimeOffset day = now.AddDays(-1);
        DateTimeOffset week = now.AddDays(-7);
        DateTimeOffset month = now.AddDays(-30);
        int total = await context.Users.CountAsync(user => user.IsActive && user.EmailConfirmed, cancellationToken);
        int added = await context.Users.CountAsync(
            user => user.IsActive && user.EmailConfirmed &&
                context.AccountInvitations.Any(item => item.UserId == user.Id && item.UsedAt >= month),
            cancellationToken);
        var sessions = await context.DeviceSessions
            .Where(session => session.User.IsActive && session.User.EmailConfirmed && session.LastUsedAt >= month)
            .GroupBy(session => new { session.UserId, session.Kind })
            .Select(group => new { group.Key.UserId, group.Key.Kind, LastUsedAt = group.Max(session => session.LastUsedAt) })
            .ToListAsync(cancellationToken);

        int Active(DateTimeOffset since, DeviceSessionKind? kind = null) => sessions
            .Where(session => session.LastUsedAt >= since && (kind is null || session.Kind == kind))
            .Select(session => session.UserId)
            .Distinct()
            .Count();

        return new UsageAccounts(
            total,
            added,
            Active(day),
            Active(week),
            Active(month),
            Active(day, DeviceSessionKind.App),
            Active(week, DeviceSessionKind.App),
            Active(day, DeviceSessionKind.Connector),
            Active(week, DeviceSessionKind.Connector));
    }
}
