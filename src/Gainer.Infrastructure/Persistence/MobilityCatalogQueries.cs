using Gainer.Core.Training;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

public sealed class MobilityCatalogQueries(AppDbContext context) : IMobilityCatalogQueries
{
    private const int MaximumFilterLength = 100;

    public async Task<IReadOnlyList<MobilityCatalogItem>> ListAsync(
        MobilityCatalogFilter filter,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(filter);
        if (filter.Search?.Length > MaximumFilterLength || filter.Region?.Length > MaximumFilterLength)
        {
            throw new ArgumentOutOfRangeException(nameof(filter));
        }

        // The entries are global and static, not user data: no owner filter applies.
        IQueryable<MobilityExercise> query = context.MobilityExercises.AsNoTracking();
        if (filter.Kind is { } kind)
        {
            query = query.Where(item => item.Kind == kind);
        }
        if (!string.IsNullOrWhiteSpace(filter.Region))
        {
            string region = filter.Region.Trim().ToLowerInvariant();
            query = query.Where(item => item.Regions.Contains(region));
        }

        List<MobilityExercise> rows = await query
            .OrderBy(item => item.Name)
            .ThenBy(item => item.Id)
            .ToListAsync(cancellationToken);
        IReadOnlyList<IReadOnlyList<string>> words = ExerciseSearchTerms.Words(filter.Search);
        return rows
            .Where(item => words.All(variants => variants.Any(variant => Matches(item, variant))))
            .Select(item => new MobilityCatalogItem(
                item.Id,
                item.Name,
                item.EnglishName,
                item.Instructions,
                item.Kind,
                item.Regions,
                item.Equipment,
                item.PerSide,
                item.DefaultDurationSeconds,
                item.CatalogVersion))
            .ToList();
    }

    private static bool Matches(MobilityExercise item, string word) =>
        item.Name.Contains(word, StringComparison.OrdinalIgnoreCase) ||
        (item.EnglishName?.Contains(word, StringComparison.OrdinalIgnoreCase) ?? false);
}
