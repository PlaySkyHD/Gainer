using System.Text.Json;
using Gainer.Api.Mcp;
using Gainer.Core.Insights;
using Gainer.Core.Nutrition;
using Gainer.Core.Sharing;

namespace Gainer.Api.Sharing;

/// <summary>
/// The only writer of share snapshots. The training part comes from <see cref="IShareTrainingSource" /> and
/// <see cref="ShareWorkoutSnapshots" /> with the records of <see cref="IWorkoutSummaryQueries" />; the day part calls the
/// same MCP tool classes as the assistant, so page, app and assistant compute alike; weeks and months come from
/// <see cref="SharePeriodSources" />, cardio sessions from <see cref="ShareCardioSource" />. Hidden content never enters
/// the snapshot. The heart rate switch of the snapshot is the effective one: on only when it was switched on and a shared
/// workout has a series (#843) or the shared cardio session has heart rate data (#844).
/// </summary>
public sealed class ShareSnapshotBuilder(
    IShareTrainingSource training,
    IWorkoutSummaryQueries summaries,
    ShareDaySources day,
    SharePeriodSources periods,
    ShareCardioSource cardio,
    TimeProvider timeProvider)
{
    /// <summary>
    /// Builds the snapshot; throws <see cref="ShareLinkException" /> with <c>share_link_not_found</c>,
    /// <c>share_link_day_empty</c>, <c>share_link_period_empty</c> or, for a week or month that is not completed,
    /// <c>share_link_invalid</c>.
    /// </summary>
    public async Task<ShareSnapshot> BuildAsync(ValidShareLinkRequest request, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(request);
        DateTime now = timeProvider.GetUtcNow().UtcDateTime;
        if (request.Target.Kind is ShareLinkKind.Week or ShareLinkKind.Month)
        {
            return await PeriodAsync(request, now, cancellationToken);
        }

        if (request.Target.Kind == ShareLinkKind.Cardio)
        {
            return await CardioAsync(request, now, cancellationToken);
        }

        if (request.Target.Kind == ShareLinkKind.Workout)
        {
            SharedWorkout workout = await WorkoutAsync(request.Target.WorkoutId!.Value, request.Include, cancellationToken)
                ?? throw NotFound("The completed workout was not found.");
            return new ShareSnapshot
            {
                SchemaVersion = ShareLinkRules.SchemaVersion,
                Kind = ShareLinkRules.ToWire(ShareLinkKind.Workout),
                CreatedAtUtc = now,
                Include = Effective(request.Include, [workout]),
                Headline = ShareWorkoutSnapshots.Headline(workout),
                Workouts = [workout],
            };
        }

        DateOnly date = request.Target.LocalDate!.Value;
        List<SharedWorkout> workouts = [];
        foreach (Guid workoutId in await training.CompletedWorkoutsOnAsync(date, LocalDays.Default, cancellationToken))
        {
            if (await WorkoutAsync(workoutId, request.Include, cancellationToken) is { } workout) workouts.Add(workout);
        }

        SharedDay sharedDay = await day.BuildAsync(date, request.Include, cancellationToken);
        if (workouts.Count == 0 && IsEmpty(sharedDay))
        {
            throw new ShareLinkException(ShareLinkException.EmptyDay, "The day has no workout, entry, water or activity.");
        }

        return new ShareSnapshot
        {
            SchemaVersion = ShareLinkRules.SchemaVersion,
            Kind = ShareLinkRules.ToWire(ShareLinkKind.Day),
            CreatedAtUtc = now,
            Include = Effective(request.Include, workouts),
            Headline = DayHeadline(workouts, sharedDay),
            Workouts = workouts,
            Day = sharedDay,
        };
    }

    /// <summary>A completed week or month; the last day must lie before today (Europe/Berlin).</summary>
    private async Task<ShareSnapshot> PeriodAsync(ValidShareLinkRequest request, DateTime now, CancellationToken cancellationToken)
    {
        DateOnly today = LocalDays.DateOf(now, LocalDays.Default);
        DateOnly start = request.Target.LocalDate!.Value;
        bool isWeek = request.Target.Kind == ShareLinkKind.Week;
        if (ShareLinkRules.PeriodEnd(request.Target) >= today)
        {
            throw new ShareLinkException(
                ShareLinkException.Invalid,
                isWeek ? "The week is not completed yet." : "The month is not completed yet.");
        }

        SharedWeek? week = isWeek ? await periods.WeekAsync(start, today, request.Include, cancellationToken) : null;
        SharedMonth? month = isWeek ? null : await periods.MonthAsync(start, request.Include, cancellationToken);
        return new ShareSnapshot
        {
            SchemaVersion = ShareLinkRules.SchemaVersion,
            Kind = ShareLinkRules.ToWire(request.Target.Kind),
            CreatedAtUtc = now,
            Include = request.Include,
            Headline = week is not null ? SharePageWeek.Headline(week) : SharePageMonth.Headline(month!),
            Workouts = [],
            Week = week,
            Month = month,
        };
    }

    /// <summary>A cardio session; heart rate stays on only when the session has heart rate data.</summary>
    private async Task<ShareSnapshot> CardioAsync(ValidShareLinkRequest request, DateTime now, CancellationToken cancellationToken)
    {
        ShareCardioInput input = await cardio.LoadAsync(request.Target.CardioSessionId!.Value, cancellationToken);
        ShareLinkInclude include = request.Include with
        {
            HeartRate = request.Include.HeartRate && ShareCardioSnapshots.HasHeartRate(input.Session),
        };
        SharedCardioSession session = ShareCardioSnapshots.Session(input, include, LocalDays.Default);
        return new ShareSnapshot
        {
            SchemaVersion = ShareLinkRules.SchemaVersion,
            Kind = ShareLinkRules.ToWire(ShareLinkKind.Cardio),
            CreatedAtUtc = now,
            Include = include,
            Headline = SharePageCardio.Headline(session),
            Workouts = [],
            Cardio = session,
        };
    }

    /// <summary>
    /// "Push A, dazu 2.940 von 3.000 kcal und 172 g Eiweiß"; without a workout only the nutrition part, without entries
    /// only the workouts, without both "Tag am …".
    /// </summary>
    public static string DayHeadline(IReadOnlyList<SharedWorkout> workouts, SharedDay day)
    {
        ArgumentNullException.ThrowIfNull(workouts);
        ArgumentNullException.ThrowIfNull(day);
        string? titles = workouts.Count == 0 ? null : string.Join(" und ", workouts.Select(item => item.Title));
        string? nutrition = day.Totals is { } totals ? NutritionHeadline(totals, day.Target) : null;
        return (titles, nutrition) switch
        {
            (not null, not null) => $"{titles}, dazu {nutrition}",
            (not null, null) => titles,
            (null, not null) => nutrition,
            _ => "Tag am " + ShareFormat.Date(day.Date),
        };
    }

    private static string NutritionHeadline(SharedMacros totals, SharedMacros? target)
    {
        string kcal = target is null
            ? ShareFormat.Kcal(totals.Kcal)
            : $"{ShareFormat.Number(totals.Kcal, 0)} von {ShareFormat.Kcal(target.Kcal)}";
        return totals.ProteinGrams is { } protein ? $"{kcal} und {ShareFormat.Grams(protein)} Eiweiß" : kcal;
    }

    private async Task<SharedWorkout?> WorkoutAsync(Guid workoutId, ShareLinkInclude include, CancellationToken cancellationToken)
    {
        WorkoutSummarySnapshot? summary = await summaries.WorkoutSummaryAsync(workoutId, LocalDays.Default, cancellationToken);
        ShareWorkoutData? data = summary is null ? null : await training.WorkoutAsync(workoutId, cancellationToken);
        return data is null
            ? null
            : ShareWorkoutSnapshots.Build(data, summary!.Summary.NewRecords, include, LocalDays.Default);
    }

    /// <summary>Heart rate stays on only when a shared workout carries it.</summary>
    private static ShareLinkInclude Effective(ShareLinkInclude include, IReadOnlyList<SharedWorkout> workouts) =>
        include with { HeartRate = include.HeartRate && workouts.Any(item => item.HeartRate is not null) };

    private static bool IsEmpty(SharedDay day) =>
        day.Totals is null && day.WaterMl is null && day.Steps is null && day.ActiveEnergyKcal is null &&
        day.Cardio.Count == 0;

    private static ShareLinkException NotFound(string message) => new(ShareLinkException.NotFound, message);
}

/// <summary>The day part of a share snapshot from the assistant's nutrition, water, caffeine, body and cardio tools.</summary>
public sealed class ShareDaySources(
    GainerNutritionTools nutrition,
    GainerCaffeineTools caffeine,
    GainerBodyTools body,
    GainerCardioTools cardio)
{
    private const int WeightLookbackDays = 365;

    public async Task<SharedDay> BuildAsync(DateOnly date, ShareLinkInclude include, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(include);
        NutritionDayResult nutritionDay = (await nutrition.GetNutritionDays(date, date, cancellationToken)).Days.Single();
        int water = (await nutrition.GetWater(date, date, cancellationToken)).Days.Sum(item => item.Milliliters);
        CaffeineResult caffeineDay = await caffeine.GetCaffeine(date, cancellationToken);
        IReadOnlyList<CheckInResult> checkIns =
            (await body.ListCheckIns(date.AddDays(-WeightLookbackDays), date, cancellationToken)).CheckIns;
        CardioSessionListResult sessions = await cardio.ListCardioSessions(date, date, cancellationToken);

        CheckInResult? today = checkIns.FirstOrDefault(item => item.Date == date);
        decimal? weight = checkIns.Where(item => item.WeightKg is not null).MaxBy(item => item.Date)?.WeightKg;
        IReadOnlyList<NutritionEntryResult> entries = nutritionDay.Entries;
        AppliedTargetResult? applied = nutritionDay.AppliedTarget;
        bool manual = IsManual(nutritionDay);
        return new SharedDay
        {
            Date = date,
            DayKind = DayKindName(applied?.DayKind ?? nutritionDay.DayKind ?? nutritionDay.AutomaticDayKind),
            Target = applied is null ? null : SharedMacros.VisibleTarget(AppliedMacros(applied), manual, include.BodyWeight),
            TargetMacrosHidden = applied is not null && SharedMacros.TargetMacrosHidden(manual, include.BodyWeight),
            ActivityAdjustmentKcal = applied?.ActivityAdjustment?.AdjustmentKcal,
            Totals = entries.Count == 0 ? null : Macros(nutritionDay.Totals),
            Curve = ShareDayParts.Curve(entries, include.Meals),
            Meals = include.Meals ? ShareDayParts.Meals(entries) : null,
            ProteinGuideGrams = include.Meals && include.BodyWeight && weight is { } kg
                ? decimal.Round(0.4m * kg, 0, MidpointRounding.AwayFromZero)
                : null,
            WaterMl = water > 0 ? water : null,
            Caffeine = ShareDayParts.Caffeine(caffeineDay, entries, include.Meals),
            Steps = today?.Steps is > 0 ? today.Steps : null,
            ActiveEnergyKcal = today?.ActiveEnergyKcal is > 0 ? today.ActiveEnergyKcal : null,
            WeightKg = include.BodyWeight ? today?.WeightKg : null,
            Composition = include.BodyWeight ? ShareDayParts.Composition(nutritionDay) : null,
            Cardio = sessions.Sessions
                .OrderBy(item => item.StartedAtUtc)
                .Select(item => new SharedCardio(
                    item.ActivityLabel,
                    ShareFormat.Time(LocalTime(item.StartedAtUtc)),
                    item.DurationMinutes,
                    item.DistanceKm))
                .ToArray(),
        };
    }

    private static SharedMacros Macros(NutritionTotals totals) =>
        new(totals.Kilocalories, totals.ProteinGrams, totals.CarbohydrateGrams, totals.FatGrams);

    /// <summary>Kcal and macros of the applied target.</summary>
    internal static SharedMacros AppliedMacros(AppliedTargetResult applied) =>
        new(applied.Kilocalories, applied.ProteinGrams, applied.CarbohydrateGrams, applied.FatGrams);

    /// <summary>
    /// The day's target version was set by hand. Without a version the origin is unknown and the target counts as
    /// calculated (#931).
    /// </summary>
    internal static bool IsManual(NutritionDayResult day) => day.Target is { Origin: NutritionTargetOrigin.Manual };

    private static string? DayKindName(NutritionDayKind? kind) => kind switch
    {
        NutritionDayKind.Training => "training",
        NutritionDayKind.Rest => "rest",
        _ => null,
    };

    private static DateTime LocalTime(DateTime utc) =>
        TimeZoneInfo.ConvertTimeFromUtc(DateTime.SpecifyKind(utc, DateTimeKind.Utc), LocalDays.Default);
}

/// <summary>Pure pieces of the day part: curve, meals, caffeine and the composition of the target.</summary>
public static class ShareDayParts
{
    private static readonly string[] ResultSections = ["results", "formulaResults"];

    /// <summary>The cumulative kcal at every logged time; meal names only with meals.</summary>
    public static IReadOnlyList<SharedCurvePoint> Curve(IReadOnlyList<NutritionEntryResult> entries, bool withMeals)
    {
        ArgumentNullException.ThrowIfNull(entries);
        decimal sum = 0m;
        var points = new List<SharedCurvePoint>();
        foreach (IGrouping<string, NutritionEntryResult> group in entries
                     .GroupBy(TimeOf)
                     .OrderBy(group => group.Key, StringComparer.Ordinal))
        {
            sum += group.Sum(item => item.Nutrition.Kilocalories);
            points.Add(new SharedCurvePoint(
                group.Key,
                decimal.Round(sum, 0, MidpointRounding.AwayFromZero),
                withMeals ? MealKey(group.First().Meal) : null));
        }

        return points;
    }

    /// <summary>The meals in the order of the day with their foods and totals.</summary>
    public static IReadOnlyList<SharedMeal> Meals(IReadOnlyList<NutritionEntryResult> entries)
    {
        ArgumentNullException.ThrowIfNull(entries);
        return entries
            .GroupBy(item => item.Meal)
            .OrderBy(group => group.Key)
            .Select(group => new SharedMeal(
                MealKey(group.Key),
                group.Select(TimeOf).Min(StringComparer.Ordinal)!,
                new SharedMacros(
                    group.Sum(item => item.Nutrition.Kilocalories),
                    SumOrNull(group.Select(item => item.Nutrition.ProteinGrams)),
                    SumOrNull(group.Select(item => item.Nutrition.CarbohydrateGrams)),
                    SumOrNull(group.Select(item => item.Nutrition.FatGrams))),
                group
                    .OrderBy(TimeOf, StringComparer.Ordinal)
                    .Select(item => new SharedFood(
                        string.IsNullOrWhiteSpace(item.Brand) ? item.Product : $"{item.Product} ({item.Brand})",
                        item.Grams,
                        item.Pieces,
                        item.Nutrition.Kilocalories))
                    .ToArray()))
            .ToArray();
    }

    /// <summary>The day's caffeine; null when the day has none. Entries with names only with meals.</summary>
    public static SharedCaffeine? Caffeine(CaffeineResult caffeine, IReadOnlyList<NutritionEntryResult> entries, bool withMeals)
    {
        ArgumentNullException.ThrowIfNull(caffeine);
        ArgumentNullException.ThrowIfNull(entries);
        if (caffeine.DailyTotalMilligrams <= 0)
        {
            return null;
        }

        return new SharedCaffeine(
            caffeine.DailyTotalMilligrams,
            caffeine.BedtimeMilligrams,
            caffeine.Settings.EffectiveBedtime,
            withMeals
                ? entries
                    .Where(item => item.Nutrition.CaffeineMilligrams is > 0)
                    .OrderBy(TimeOf, StringComparer.Ordinal)
                    .Select(item => new SharedCaffeineEntry(item.Product, TimeOf(item), item.Nutrition.CaffeineMilligrams!.Value))
                    .ToArray()
                : null);
    }

    /// <summary>
    /// The composition of the applied target as in the app's derivation sheet; a manual target only says so. Null
    /// without a target.
    /// </summary>
    public static SharedTargetComposition? Composition(NutritionDayResult day)
    {
        ArgumentNullException.ThrowIfNull(day);
        if (day.Target is not { } target || day.AppliedTarget is not { } applied)
        {
            return null;
        }

        if (target.Origin != NutritionTargetOrigin.Calculated ||
            Results(target.Derivation) is not { } results ||
            Int(results, "bmrKcal") is not { } bmr ||
            Int(results, "tdeeKcal") is not { } tdee)
        {
            return new SharedTargetComposition { Manual = true };
        }

        int? restTdee = Int(results, "restTdeeKcal");
        int? sport = restTdee is null ? null : Int(results, "sportKcalPerDay") ?? 0;
        int everyday = (restTdee ?? tdee) - bmr;
        int activity = applied.ActivityAdjustment?.AdjustmentKcal ?? 0;
        int targetKcal = (int)decimal.Round(applied.Kilocalories, 0, MidpointRounding.AwayFromZero);
        return new SharedTargetComposition
        {
            BmrKcal = bmr,
            EverydayKcal = everyday,
            SportKcal = sport,
            Factor = Decimal(results, "factor"),
            QuickMode = restTdee is null,
            GoalAdjustmentKcal = targetKcal - activity - bmr - everyday - (sport ?? 0),
            ActivityAdjustmentKcal = applied.ActivityAdjustment is null ? null : activity,
            TargetKcal = targetKcal,
        };
    }

    private static JsonElement? Results(JsonElement? derivation)
    {
        if (derivation is not { ValueKind: JsonValueKind.Object } element) return null;
        foreach (string name in ResultSections)
        {
            if (element.TryGetProperty(name, out JsonElement results) && results.ValueKind == JsonValueKind.Object &&
                Int(results, "bmrKcal") is not null)
            {
                return results;
            }
        }

        return null;
    }

    private static int? Int(JsonElement? element, string name) => Decimal(element, name) is { } value
        ? (int)decimal.Round(value, 0, MidpointRounding.AwayFromZero)
        : null;

    private static decimal? Decimal(JsonElement? element, string name) =>
        element is { ValueKind: JsonValueKind.Object } value &&
        value.TryGetProperty(name, out JsonElement property) &&
        property.ValueKind == JsonValueKind.Number &&
        property.TryGetDecimal(out decimal number)
            ? number
            : null;

    private static decimal? SumOrNull(IEnumerable<decimal?> values)
    {
        decimal?[] known = values.Where(value => value is not null).ToArray();
        return known.Length == 0 ? null : known.Sum();
    }

    /// <summary>The logged time of an entry or the default time of its meal.</summary>
    public static string TimeOf(NutritionEntryResult entry) => string.IsNullOrEmpty(entry.LocalTime)
        ? NutritionMealTimes.Format(NutritionMealTimes.Default(entry.Meal))
        : entry.LocalTime;

    /// <summary>Wire name of a meal; the page shows the German label.</summary>
    public static string MealKey(MealType meal) => meal switch
    {
        MealType.Breakfast => "breakfast",
        MealType.Lunch => "lunch",
        MealType.Dinner => "dinner",
        _ => "snacks",
    };
}
