using Gainer.Core.Profile;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

public sealed class UserProfileQueries(AppDbContext context) : IUserProfileQueries
{
    public async Task<UserProfileSnapshot?> GetAsync(CancellationToken cancellationToken = default)
    {
        UserProfile? profile = await context.UserProfiles.AsNoTracking().SingleOrDefaultAsync(cancellationToken);
        return profile is null ? null : UserProfileSnapshot.From(profile);
    }
}
