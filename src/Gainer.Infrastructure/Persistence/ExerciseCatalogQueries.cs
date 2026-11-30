using Gainer.Core.Insights;
using Gainer.Core.Security;
using Gainer.Core.Training;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Infrastructure.Persistence;

public sealed class ExerciseCatalogQueries(AppDbContext context, IUserContext userContext)
    : IExerciseCatalogQueries, IExerciseResolver
{
    public async Task<ExerciseCatalogPage> SearchAsync(
        ExerciseCatalogFilter filter,
        CancellationToken cancellationToken = default)
    {
        if (filter.Offset < 0 || filter.Limit is < 1 or > 100)
        {
            throw new ArgumentOutOfRangeException(nameof(filter));
        }

        ValidateFilterLength(filter.Search, nameof(filter.Search));
        ValidateFilterLength(filter.TargetMuscle, nameof(filter.TargetMuscle));
        ValidateFilterLength(filter.MuscleGroup, nameof(filter.MuscleGroup));
        ValidateFilterLength(filter.Equipment, nameof(filter.Equipment));
        ValidateFilterLength(filter.Muscle, nameof(filter.Muscle));

        Guid userId = userContext.UserId
            ?? throw new InvalidOperationException("An authenticated user is required.");
        IQueryable<Exercise> query = ApplyOptionalFilters(context.Exercises
            .AsNoTracking()
            .Where(item => item.OwnerUserId == null || item.OwnerUserId == userId)
            .Where(item => filter.IncludeArchived || !item.IsArchived), filter, userId);

        int total = await query.CountAsync(cancellationToken);
        // Own exercises first: the base catalog has more than 1,000 entries and would push them off the first page.
        List<ExerciseCatalogItem> items = await Project(query
            .OrderBy(item => item.OwnerUserId == null)
            .ThenBy(item => item.Name)
            .ThenBy(item => item.Id)
            .Skip(filter.Offset)
            .Take(filter.Limit), cancellationToken);
        return new ExerciseCatalogPage(items, filter.Offset, filter.Limit, total);
    }

    public async Task<ExerciseCatalogItem?> ResolveAsync(
        Guid exerciseId,
        bool includeArchived,
        CancellationToken cancellationToken = default)
    {
        Guid userId = userContext.UserId
            ?? throw new InvalidOperationException("An authenticated user is required.");
        List<ExerciseCatalogItem> items = await Project(context.Exercises
            .AsNoTracking()
            .Where(item => item.Id == exerciseId)
            .Where(item => item.OwnerUserId == null || item.OwnerUserId == userId)
            .Where(item => includeArchived || !item.IsArchived), cancellationToken);
        return items.SingleOrDefault();
    }

    public async Task<IReadOnlyList<ExerciseLookup>> LookupAsync(
        IReadOnlyList<ExerciseSelector> selectors,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(selectors);
        if (selectors.Count == 0) return [];
        Guid userId = userContext.UserId
            ?? throw new InvalidOperationException("An authenticated user is required.");
        // Exercises are not user-owned rows: only the base catalog and the user's own ones are visible.
        List<CatalogExerciseInput> items = await context.Exercises.AsNoTracking()
            .Where(item => item.OwnerUserId == null || item.OwnerUserId == userId)
            .OrderBy(item => item.Id)
            .Select(item => new CatalogExerciseInput(
                item.Id, item.Name, item.ExerciseType, item.Equipment, item.OwnerUserId != null, item.IsArchived,
                item.PrimaryMuscles, item.SecondaryMuscles))
            .ToListAsync(cancellationToken);
        ExerciseCatalogIndex catalog = ExerciseCatalogIndex.Of(items);
        return selectors.Select(selector => ExerciseNameResolver.Resolve(catalog, selector)).ToList();
    }

    private static Task<List<ExerciseCatalogItem>> Project(IQueryable<Exercise> query, CancellationToken cancellationToken) =>
        query
            .Select(item => new ExerciseCatalogItem(
                item.Id,
                item.Name,
                item.Description,
                item.TargetMuscle,
                item.MuscleGroup,
                item.Equipment,
                item.OwnerUserId != null,
                item.CatalogVersion,
                item.Version,
                item.ExerciseType,
                item.Notes,
                item.BodyweightFactor,
                item.WeightFactor,
                item.PrimaryMuscles,
                item.SecondaryMuscles,
                item.EnglishName))
            .ToListAsync(cancellationToken);

    private static IQueryable<Exercise> ApplyOptionalFilters(IQueryable<Exercise> query, ExerciseCatalogFilter filter, Guid userId)
    {
        if (!string.IsNullOrWhiteSpace(filter.Search))
        {
            // Every word must appear in the German or the English name, e.g. "squats barbell".
            foreach (IReadOnlyList<string> variants in ExerciseSearchTerms.Words(filter.Search))
            {
                string pattern = $"%{EscapeLikePattern(variants[0])}%";
                string singular = $"%{EscapeLikePattern(variants[^1])}%";
                query = query.Where(item =>
                    EF.Functions.ILike(item.Name, pattern, "\\") ||
                    EF.Functions.ILike(item.Name, singular, "\\") ||
                    (item.EnglishName != null && EF.Functions.ILike(item.EnglishName, pattern, "\\")) ||
                    (item.EnglishName != null && EF.Functions.ILike(item.EnglishName, singular, "\\")));
            }
        }
        if (!string.IsNullOrWhiteSpace(filter.TargetMuscle))
        {
            query = query.Where(item => item.TargetMuscle == filter.TargetMuscle.Trim());
        }
        if (!string.IsNullOrWhiteSpace(filter.MuscleGroup))
        {
            query = query.Where(item => item.MuscleGroup == filter.MuscleGroup.Trim());
        }
        if (!string.IsNullOrWhiteSpace(filter.Equipment))
        {
            query = query.Where(item => item.Equipment == filter.Equipment.Trim());
        }
        query = ApplyMuscleFilters(query, filter);
        if (filter.OnlyWithoutMuscles)
        {
            // Only the user's own exercises can be edited, so only they are worth listing as incomplete.
            query = query.Where(item =>
                item.OwnerUserId == userId && item.PrimaryMuscles.Length == 0 && item.SecondaryMuscles.Length == 0);
        }
        return query;
    }

    private static IQueryable<Exercise> ApplyMuscleFilters(IQueryable<Exercise> query, ExerciseCatalogFilter filter)
    {
        if (filter.Region is ExerciseRegionFilter.InRegion(var region))
        {
            string[] muscles = region.Muscles.ToArray();
            query = query.Where(item => item.PrimaryMuscles.Any(muscle => muscles.Contains(muscle)));
        }
        else if (filter.Region is ExerciseRegionFilter.WithoutPrimaryMuscles)
        {
            query = query.Where(item => item.PrimaryMuscles.Length == 0);
        }
        if (!string.IsNullOrWhiteSpace(filter.Muscle))
        {
            string muscle = filter.Muscle.Trim();
            query = query.Where(item => item.PrimaryMuscles.Contains(muscle) || item.SecondaryMuscles.Contains(muscle));
        }
        return query;
    }

    private static void ValidateFilterLength(string? value, string name)
    {
        if (value?.Length > 100)
        {
            throw new ArgumentOutOfRangeException(name);
        }
    }

    private static string EscapeLikePattern(string value) =>
        value.Replace("\\", "\\\\", StringComparison.Ordinal)
            .Replace("%", "\\%", StringComparison.Ordinal)
            .Replace("_", "\\_", StringComparison.Ordinal);
}
