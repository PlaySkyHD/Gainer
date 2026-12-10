using Gainer.Core.Training;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

/// <summary>Reads the own cardio templates of the session's user; the query filter hides every other user's templates.</summary>
public sealed class CardioTemplateQueries(AppDbContext context) : ICardioTemplateQueries
{
    public async Task<IReadOnlyList<CardioTemplateSnapshot>> ListAsync(CancellationToken cancellationToken = default)
    {
        List<CardioTemplate> templates = await context.CardioTemplates.AsNoTracking().ToListAsync(cancellationToken);
        // At most 50 rows; ordering here keeps the name comparison ordinal like the app, whatever the collation.
        return templates
            .OrderBy(item => item.CreatedAtUtc)
            .ThenBy(item => item.Name, StringComparer.Ordinal)
            .ThenBy(item => item.Id)
            .Select(CardioTemplateMutationHandler.Snapshot)
            .ToArray();
    }

    public async Task<CardioTemplateSnapshot?> FindAsync(Guid templateId, CancellationToken cancellationToken = default)
    {
        CardioTemplate? template = await context.CardioTemplates
            .AsNoTracking()
            .SingleOrDefaultAsync(item => item.Id == templateId, cancellationToken);
        return template is null ? null : CardioTemplateMutationHandler.Snapshot(template);
    }
}
