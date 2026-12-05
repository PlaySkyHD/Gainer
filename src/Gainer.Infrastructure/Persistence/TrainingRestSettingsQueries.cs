using Gainer.Core.Training;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

public sealed class TrainingRestSettingsQueries(AppDbContext context) : ITrainingRestSettingsQueries
{
    public async Task<TrainingRestSettingsSnapshot?> GetAsync(CancellationToken cancellationToken = default)
    {
        TrainingRestSettings? settings = await context.TrainingRestSettings.AsNoTracking()
            .SingleOrDefaultAsync(cancellationToken);
        return settings is null ? null : TrainingRestSettingsSnapshot.From(settings);
    }
}
