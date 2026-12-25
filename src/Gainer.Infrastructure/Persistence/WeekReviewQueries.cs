using System.Data;
using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using Gainer.Core.Security;
using Gainer.Core.Training;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Storage;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Loads the inputs of the week review in one repeatable-read transaction. The global query filter isolates users;
/// exercises are not user-owned and are limited to the base catalog and the user's own ones.
/// </summary>
public sealed class WeekReviewQueries(AppDbContext context, IUserContext userContext) : IWeekReviewQueries
{
    public async Task<WeekReviewData> InputAsync(
        DateOnly weekStart,
        DateOnly today,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(timeZone);
        if (weekStart.DayOfWeek != DayOfWeek.Monday)
        {
            throw new ArgumentException("The week starts on a Monday.", nameof(weekStart));
        }

        Guid userId = userContext.UserId ?? throw new InvalidOperationException("An authenticated user is required.");
        DateOnly weekEnd = weekStart.AddDays(6);
        await using IDbContextTransaction? transaction = context.Database.CurrentTransaction is null
            ? await context.Database.BeginTransactionAsync(IsolationLevel.RepeatableRead, cancellationToken)
            : null;
        TrainingInputs training = await TrainingAsync(weekStart, timeZone, userId, cancellationToken);
        // The activity adjustment of Monday reads the 29 days before it: active energy and day kinds.
        DateOnly historyStart = weekStart.AddDays(-ActivityAdjustmentRule.WindowDays - 1);
        NutritionInputs nutrition = await NutritionAsync(historyStart, weekEnd, cancellationToken);
        var schedules = new TrainingScheduleQueries(context);
        TrainingScheduleProjection projection = await schedules
            .ProjectionAsync(historyStart, weekEnd, today, timeZone, cancellationToken);
        WeekStreakResult streak = await schedules
            .WeekStreakAsync(projection.Schedule, weekStart, today, timeZone, cancellationToken);
        // All check-ins up to Sunday: the body goal reads the weights since its start, records the bodyweight then.
        List<WeekReviewCheckIn> checkIns = await context.DailyCheckIns.AsNoTracking()
            .Where(item => item.LocalDate <= weekEnd)
            .OrderBy(item => item.LocalDate)
            .Select(item => new WeekReviewCheckIn(item.LocalDate, item.WeightKg, item.Steps))
            .ToListAsync(cancellationToken);
        List<WeekReviewGoal> goals = await GoalsAsync(weekEnd, timeZone, cancellationToken);
        List<WeekReviewCardioSession> cardio = await CardioAsync(weekStart, timeZone, cancellationToken);
        List<WeekReviewDayValue> steps = await context.DailyActivityDays.AsNoTracking()
            .Where(item => item.LocalDate >= weekStart && item.LocalDate <= weekEnd && item.Steps != null)
            .Select(item => new WeekReviewDayValue(item.LocalDate, item.Steps!.Value))
            .ToListAsync(cancellationToken);
        Dictionary<DateOnly, int> activeEnergy = ActivityAdjustmentRule.ActiveEnergy(
            await new DailyActivityQueries(context).GetDaysAsync(historyStart, weekEnd, cancellationToken));
        List<WeekReviewDayValue> water = await context.WaterIntakeDays.AsNoTracking()
            .Where(item => item.LocalDate >= weekStart && item.LocalDate <= weekEnd)
            .Select(item => new WeekReviewDayValue(item.LocalDate, item.AmountMl))
            .ToListAsync(cancellationToken);
        ProfileWeightUnit? unit = await context.UserProfiles.AsNoTracking()
            .Select(item => item.WeightUnit)
            .FirstOrDefaultAsync(cancellationToken);
        if (transaction is not null) await transaction.CommitAsync(cancellationToken);

        var input = new WeekReviewInput
        {
            WeekStart = weekStart,
            TimeZone = timeZone,
            Workouts = training.Workouts,
            ExerciseFactors = training.Factors,
            ExerciseNames = training.Names,
            WeeklyGoal = streak.Goal,
            NutritionDays = nutrition.Days,
            NutritionTargets = nutrition.Targets,
            AutomaticDayKind = projection.AutomaticDayKind,
            CheckIns = checkIns,
            BodyGoals = goals,
            CardioSessions = cardio,
            DailySteps = steps,
            Water = water,
            ActiveEnergyKcal = activeEnergy,
        };
        return new WeekReviewData(input, unit ?? ProfileWeightUnit.Kg, streak);
    }

    /// <summary>
    /// All workouts of the previous and this week, and before them only the blocks of the exercises trained this
    /// week: records need their whole history, as the workout summary loads it.
    /// </summary>
    private async Task<TrainingInputs> TrainingAsync(
        DateOnly weekStart,
        TimeZoneInfo timeZone,
        Guid userId,
        CancellationToken cancellationToken)
    {
        DateTime windowFromUtc = LocalDays.StartOfDayUtc(weekStart.AddDays(-7), timeZone);
        DateTime weekFromUtc = LocalDays.StartOfDayUtc(weekStart, timeZone);
        DateTime weekBeforeUtc = LocalDays.StartOfDayUtc(weekStart.AddDays(7), timeZone);
        // A workout started on Sunday may end the next day; later workouts change nothing.
        List<TrainingWorkoutInput> window = (await context.FinishedWorkoutsAsync(
                windowFromUtc, LocalDays.StartOfDayUtc(weekStart.AddDays(9), timeZone), null, cancellationToken))
            .Where(item => item.StartedAtUtc < weekBeforeUtc)
            .ToList();
        Guid[] weekExerciseIds = window
            .Where(item => item.StartedAtUtc >= weekFromUtc)
            .SelectMany(item => item.Exercises)
            .Select(block => block.SourceExerciseId)
            .Distinct()
            .ToArray();
        List<TrainingWorkoutInput> workouts = window;
        if (weekExerciseIds.Length > 0)
        {
            List<TrainingWorkoutInput> earlier = await context.FinishedWorkoutsAsync(
                null, windowFromUtc, weekExerciseIds, cancellationToken);
            workouts = [.. earlier.Where(item => item.Exercises.Count > 0), .. window];
        }

        Dictionary<Guid, ExerciseFactorInput> factors = await context.ExerciseFactorsAsync(workouts, userId, cancellationToken);
        Dictionary<Guid, string> names = await context.Exercises.AsNoTracking()
            .Where(item => weekExerciseIds.Contains(item.Id) && (item.OwnerUserId == null || item.OwnerUserId == userId))
            .ToDictionaryAsync(item => item.Id, item => item.Name, cancellationToken);
        return new TrainingInputs(workouts, factors, names);
    }

    private async Task<NutritionInputs> NutritionAsync(DateOnly from, DateOnly through, CancellationToken cancellationToken)
    {
        NutritionAverageDayInput[] days = (await new NutritionQueries(context)
                .GetDaysAsync(from, through, cancellationToken))
            .Select(day => new NutritionAverageDayInput(day.LocalDate, day.Entries.Count > 0 ? day.Totals : null, day.DayKind))
            .ToArray();
        NutritionAverageTargetInput[] targets =
            ((await new SmartNutritionQueries(context).GetNutritionTargetScheduleAsync(cancellationToken))?.Versions ?? [])
            .Select(NutritionAverageTargets.Of)
            .ToArray();
        return new NutritionInputs(days, targets);
    }

    /// <summary>Body goals started by Sunday, with the local day they ended.</summary>
    private async Task<List<WeekReviewGoal>> GoalsAsync(
        DateOnly weekEnd,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken)
    {
        List<BodyGoal> goals = await context.BodyGoals.AsNoTracking()
            .Where(item => item.StartDate <= weekEnd)
            .OrderBy(item => item.StartDate)
            .ThenBy(item => item.Id)
            .ToListAsync(cancellationToken);
        return goals
            .Select(item => new WeekReviewGoal(
                BodyTrackingSnapshots.Goal(item),
                item.EndedAtUtc is { } ended ? LocalDays.DateOf(ended, timeZone) : null))
            .ToList();
    }

    /// <summary>Cardio sessions started in the week with their time in the target zone; deleted ones are gone.</summary>
    private async Task<List<WeekReviewCardioSession>> CardioAsync(
        DateOnly weekStart,
        TimeZoneInfo timeZone,
        CancellationToken cancellationToken)
    {
        DateTime fromUtc = LocalDays.StartOfDayUtc(weekStart, timeZone);
        DateTime beforeUtc = LocalDays.StartOfDayUtc(weekStart.AddDays(7), timeZone);
        List<CardioSession> sessions = await context.CardioSessions.AsNoTracking()
            .Where(item => item.StartedAtUtc >= fromUtc && item.StartedAtUtc < beforeUtc)
            .ToListAsync(cancellationToken);
        return sessions
            .Select(item => new WeekReviewCardioSession(
                item.StartedAtUtc,
                item.EndedAtUtc,
                CardioAnalysis.Of(TrainingSnapshots.Cardio(item)).TimeInZone,
                PausedSeconds: CardioPauses.TotalSeconds(item.Pauses)))
            .ToList();
    }

    private sealed record TrainingInputs(
        List<TrainingWorkoutInput> Workouts,
        Dictionary<Guid, ExerciseFactorInput> Factors,
        Dictionary<Guid, string> Names);

    private sealed record NutritionInputs(NutritionAverageDayInput[] Days, NutritionAverageTargetInput[] Targets);
}
