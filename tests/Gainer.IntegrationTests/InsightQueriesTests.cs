using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using Gainer.Core.Nutrition;
using Gainer.Core.Security;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;
using System.Data;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class InsightQueriesTests
{
    public TestContext TestContext { get; set; } = null!;

    private static readonly TimeZoneInfo Berlin = TimeZoneInfo.FindSystemTimeZoneById("Europe/Berlin");

    [TestMethod]
    public async Task DashboardUsesOneRevisionAndOnlyCompletedOwnedData()
    {
        (string connectionString, Guid firstUser, Guid secondUser) = await CreateDatabaseAsync();
        Guid exerciseId = Guid.NewGuid();
        await SeedCheckInsAndWorkoutAsync(connectionString, firstUser, exerciseId);
        await using AppDbContext first = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
        DashboardInsightSnapshot dashboard = await new InsightQueries(first, new TestUserContext(firstUser))
            .DashboardAsync(new DateOnly(2026, 8, 18), 7, Berlin, TestContext.CancellationToken);
        Assert.AreEqual(0, dashboard.AsOfRevision);
        Assert.AreEqual(2, dashboard.Weight.ObservedDays);
        Assert.AreEqual(80.5m, dashboard.Weight.AverageKg);
        Assert.AreEqual(1, dashboard.Training.WorkoutCount);
        Assert.AreEqual(1800m, dashboard.Training.VolumeKgRepetitions);

        await using AppDbContext second = PostgreSqlTestFixture.CreateContext(connectionString, secondUser);
        DashboardInsightSnapshot isolated = await new InsightQueries(second, new TestUserContext(secondUser))
            .DashboardAsync(new DateOnly(2026, 8, 18), 7, Berlin, TestContext.CancellationToken);
        Assert.AreEqual(0, isolated.Weight.ObservedDays);
        Assert.AreEqual(0, isolated.Training.WorkoutCount);
    }

    [TestMethod]
    public async Task DashboardSummarizesBodyCompositionOfThePeriodOnly()
    {
        (string connectionString, Guid firstUser, Guid secondUser) = await CreateDatabaseAsync();
        await using (AppDbContext seed = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            seed.DailyCheckIns.AddRange(
                // Before the 7-day period: neither latest nor change.
                BodyCheckIn(new DateOnly(2026, 8, 10), 30m, 55m),
                BodyCheckIn(new DateOnly(2026, 8, 12), 24.5m, 61.2m),
                BodyCheckIn(new DateOnly(2026, 8, 14), null, null),
                BodyCheckIn(new DateOnly(2026, 8, 15), 24.1m, null),
                BodyCheckIn(new DateOnly(2026, 8, 18), 23.8m, null));
            await seed.SaveChangesAsync(TestContext.CancellationToken);
        }
        await using (AppDbContext seed = PostgreSqlTestFixture.CreateContext(connectionString, secondUser))
        {
            seed.DailyCheckIns.Add(BodyCheckIn(new DateOnly(2026, 8, 17), 40m, 40m));
            await seed.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using AppDbContext first = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
        var queries = new InsightQueries(first, new TestUserContext(firstUser));
        DashboardInsightSnapshot dashboard = await queries.DashboardAsync(
            new DateOnly(2026, 8, 18), 7, Berlin, TestContext.CancellationToken);
        BodyCompositionInsights composition = dashboard.BodyComposition ?? throw new AssertFailedException("Body composition missing.");
        Assert.AreEqual(new BodyCompositionValue(new DateOnly(2026, 8, 18), 23.8m, -0.7m), composition.BodyFatPercent);
        // One measurement has no change.
        Assert.AreEqual(new BodyCompositionValue(new DateOnly(2026, 8, 12), 61.2m, null), composition.LeanBodyMassKg);
        // Days without a measurement are left out, never zero.
        Assert.AreSequenceEqual(
            new[]
            {
                new BodyCompositionPoint(new DateOnly(2026, 8, 12), 24.5m, 61.2m),
                new BodyCompositionPoint(new DateOnly(2026, 8, 15), 24.1m, null),
                new BodyCompositionPoint(new DateOnly(2026, 8, 18), 23.8m, null),
            },
            composition.Series.ToArray());

        DashboardInsightSnapshot empty = await queries.DashboardAsync(
            new DateOnly(2026, 8, 9), 7, Berlin, TestContext.CancellationToken);
        Assert.IsNull(empty.BodyComposition);

        await using AppDbContext second = PostgreSqlTestFixture.CreateContext(connectionString, secondUser);
        DashboardInsightSnapshot other = await new InsightQueries(second, new TestUserContext(secondUser))
            .DashboardAsync(new DateOnly(2026, 8, 18), 7, Berlin, TestContext.CancellationToken);
        Assert.AreEqual(40m, other.BodyComposition!.BodyFatPercent!.Latest);
        Assert.HasCount(1, other.BodyComposition.Series);
    }

    [TestMethod]
    public async Task DashboardPrefersMealDiaryWithoutAddingLegacyAndPreservesMissingMacros()
    {
        (string connectionString, Guid firstUser, Guid secondUser) = await CreateDatabaseAsync();
        await using (AppDbContext seed = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            seed.DailyCheckIns.AddRange(
                CheckIn(new DateOnly(2026, 8, 17), 80m),
                CheckIn(new DateOnly(2026, 8, 18), 81m));
            var day = new NutritionDay
            {
                Id = Guid.NewGuid(),
                LocalDate = new DateOnly(2026, 8, 18),
                CreatedAtUtc = DateTime.UtcNow,
                UpdatedAtUtc = DateTime.UtcNow,
                Version = 1,
            };
            day.Entries.Add(new NutritionEntry
            {
                Id = Guid.NewGuid(),
                NutritionDayId = day.Id,
                Meal = MealType.Dinner,
                Position = 0,
                ProductName = "Meal",
                AmountGrams = 300m,
                Kilocalories = 600m,
                ProteinGrams = null,
                CarbohydrateGrams = 50m,
                FatGrams = null,
                BasisGrams = 100m,
                KilocaloriesPerBasis = 200m,
            });
            seed.NutritionDays.Add(day);
            await seed.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using AppDbContext first = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
        DashboardInsightSnapshot dashboard = await new InsightQueries(first, new TestUserContext(firstUser))
            .DashboardAsync(new DateOnly(2026, 8, 18), 2, Berlin, TestContext.CancellationToken);
        Assert.AreEqual(1550m, dashboard.Nutrition.CaloriesKcal.Value);
        Assert.AreEqual(180m, dashboard.Nutrition.ProteinGrams.Value);
        Assert.AreEqual(1, dashboard.Nutrition.ProteinGrams.ObservedDays);
        Assert.AreEqual(1, dashboard.Nutrition.MealDiaryDays);
        Assert.AreEqual(1, dashboard.Nutrition.LegacyCheckInDays);

        await using AppDbContext second = PostgreSqlTestFixture.CreateContext(connectionString, secondUser);
        DashboardInsightSnapshot isolated = await new InsightQueries(second, new TestUserContext(secondUser))
            .DashboardAsync(new DateOnly(2026, 8, 18), 2, Berlin, TestContext.CancellationToken);
        Assert.AreEqual(0, isolated.Nutrition.ObservedDays);
        Assert.AreEqual(0, isolated.Nutrition.MealDiaryDays);
    }

    [TestMethod]
    public async Task ExerciseProgressUsesStableExerciseIdTimezoneWindowAndDeterministicTieBreaker()
    {
        (string connectionString, Guid userId, _) = await CreateDatabaseAsync();
        Guid exerciseId = Guid.NewGuid();
        await SeedCheckInsAndWorkoutAsync(connectionString, userId, exerciseId);
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        ExerciseProgressSnapshot result = await new InsightQueries(context, new TestUserContext(userId)).ExerciseProgressAsync(
            exerciseId,
            7,
            new DateTime(2026, 8, 18, 22, 30, 0, DateTimeKind.Utc),
            Berlin, TestContext.CancellationToken);
        Assert.HasCount(1, result.Points);
        Assert.AreEqual(1800m, result.Points[0].VolumeKgRepetitions);
        Assert.AreEqual(140m, result.BestSet!.EstimatedOneRepMaxKg);

        ExerciseProgressSnapshot missing = await new InsightQueries(context, new TestUserContext(userId)).ExerciseProgressAsync(
            Guid.NewGuid(), 30, new DateTime(2026, 8, 18, 22, 30, 0, DateTimeKind.Utc), TimeZoneInfo.Utc, TestContext.CancellationToken);
        Assert.IsEmpty(missing.Points);
        Assert.IsNull(missing.BestSet);
    }

    [TestMethod]
    public async Task RepeatableReadKeepsRevisionAndDashboardRowsAtOneDataSnapshot()
    {
        (string connectionString, Guid userId, _) = await CreateDatabaseAsync();
        await using (AppDbContext seed = PostgreSqlTestFixture.CreateContext(connectionString, userId))
        {
            seed.DailyCheckIns.Add(CheckIn(new DateOnly(2026, 8, 17), 80m));
            await seed.SaveChangesAsync(TestContext.CancellationToken);
        }
        await using AppDbContext reader = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        await using var transaction = await reader.Database.BeginTransactionAsync(IsolationLevel.RepeatableRead, TestContext.CancellationToken);
        int before = await reader.DailyCheckIns.CountAsync(TestContext.CancellationToken);
        long revisionBefore = await reader.UserSyncStates.Select(item => (long?)item.CurrentRevision).SingleOrDefaultAsync(TestContext.CancellationToken) ?? 0;

        await using (AppDbContext writer = PostgreSqlTestFixture.CreateContext(connectionString, userId))
        {
            writer.DailyCheckIns.Add(CheckIn(new DateOnly(2026, 8, 18), 81m));
            writer.UserSyncStates.Add(new Gainer.Core.Sync.UserSyncState
            {
                CurrentRevision = 1,
                UpdatedAtUtc = DateTime.UtcNow,
                Version = 1,
            });
            await writer.SaveChangesAsync(TestContext.CancellationToken);
        }

        Assert.AreEqual(before, await reader.DailyCheckIns.CountAsync(TestContext.CancellationToken));
        Assert.AreEqual(revisionBefore,
            await reader.UserSyncStates.Select(item => (long?)item.CurrentRevision).SingleOrDefaultAsync(TestContext.CancellationToken) ?? 0);
        await transaction.CommitAsync(TestContext.CancellationToken);
    }

    [TestMethod]
    public async Task EnergyExpenditureCountsOwnCompleteDaysWithDayTargetsAndKeepsTheFormulaBasis()
    {
        (string connectionString, Guid firstUser, Guid secondUser) = await CreateDatabaseAsync();
        DateOnly through = new(2026, 11, 29);
        await using (AppDbContext seed = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            // An adopted target whose total was already blended; the formula basis stays 2587.
            seed.NutritionTargetSchedules.Add(Schedule(
                Version(new DateOnly(2026, 10, 1), NutritionTargetOrigin.Calculated,
                    """{"results":{"tdeeKcal":2573,"formulaTdeeKcal":2587,"tdeeSource":"blended"}}""")));
            for (int back = 0; back < 20; back++)
            {
                seed.NutritionDays.Add(Day(through.AddDays(-back), null, (MealType.Breakfast, 1000m), (MealType.Dinner, 1200m)));
                seed.DailyCheckIns.Add(Weighing(through.AddDays(-back), 80m, back == 0 ? 5000m : null));
            }

            // 1100 kcal reach half of the rest-day target (2000) but not of the training-day target (3000).
            seed.NutritionDays.Add(Day(through.AddDays(-20), NutritionDayKind.Rest, (MealType.Lunch, 600m), (MealType.Dinner, 500m)));
            seed.NutritionDays.Add(Day(through.AddDays(-21), NutritionDayKind.Training, (MealType.Lunch, 600m), (MealType.Dinner, 500m)));
            // Without a choice the automatic day kind decides: rest without a workout (check-in kcal only), training
            // on a day with a finished workout. 1100 kcal reach half of the rest-day target only.
            seed.DailyCheckIns.Add(Weighing(through.AddDays(-22), 80m, 1100m));
            seed.NutritionDays.Add(Day(through.AddDays(-23), null, (MealType.Lunch, 600m), (MealType.Dinner, 500m)));
            DateTime workoutStart = LocalDays.StartOfDayUtc(through.AddDays(-23), Berlin).AddHours(12);
            seed.Workouts.Add(new Workout
            {
                Id = Guid.NewGuid(),
                Title = "Kraft",
                StartedAtUtc = workoutStart,
                EndedAtUtc = workoutStart.AddHours(1),
                PreviousValueSource = PreviousValueSource.Exercise,
                CreatedAtUtc = workoutStart,
                UpdatedAtUtc = workoutStart.AddHours(1),
                Version = 2,
            });
            await seed.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, secondUser))
        {
            for (int back = 0; back < 28; back++)
            {
                foreign.NutritionDays.Add(Day(through.AddDays(-back), null, (MealType.Breakfast, 3000m), (MealType.Dinner, 3000m)));
                foreign.DailyCheckIns.Add(Weighing(through.AddDays(-back), 120m - back, null));
            }

            await foreign.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using AppDbContext first = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
        EnergyExpenditureResult result = await new InsightQueries(first, new TestUserContext(firstUser))
            .EnergyExpenditureAsync(through, through.AddDays(1), Berlin, TestContext.CancellationToken);

        // The diary wins over the 5000 kcal of the check-in on the same day; flat weight, so observed = average.
        EnergyExpenditureEstimate current = result.Current;
        Assert.AreEqual(22, current.CompleteDays);
        Assert.AreEqual(21, current.WeighIns);
        Assert.AreEqual(46200m / 22m, current.AvgIntakeKcal);
        Assert.AreEqual(current.AvgIntakeKcal, current.ObservedTdeeKcal);
        Assert.AreEqual(7700m, current.EnergyDensityKcalPerKg);
        Assert.AreEqual(2587m, current.FormulaTdeeKcal);
        Assert.AreEqual(8m / 14m * 0.8m, current.ObservedWeight);
        Assert.AreEqual(new DateOnly(2026, 11, 22), result.PreviousWeek.WindowThrough);
        Assert.AreEqual(15, result.PreviousWeek.CompleteDays);
        Assert.AreEqual(14, result.PreviousWeek.WeighIns);
        Assert.AreEqual(2587m, result.PreviousWeek.FormulaTdeeKcal);

        await using AppDbContext second = PostgreSqlTestFixture.CreateContext(connectionString, secondUser);
        EnergyExpenditureResult isolated = await new InsightQueries(second, new TestUserContext(secondUser))
            .EnergyExpenditureAsync(through, through.AddDays(1), Berlin, TestContext.CancellationToken);
        Assert.AreEqual(28, isolated.Current.CompleteDays);
        Assert.AreEqual(6000m, isolated.Current.AvgIntakeKcal);
        Assert.IsNull(isolated.Current.FormulaTdeeKcal);
    }

    [TestMethod]
    public async Task EnergyExpenditureCalculatesTheFormulaFromOwnProfileWithoutACalculatedTarget()
    {
        (string connectionString, Guid firstUser, Guid secondUser) = await CreateDatabaseAsync();
        DateOnly through = new(2026, 11, 29);
        await using (AppDbContext seed = PostgreSqlTestFixture.CreateContext(connectionString, firstUser))
        {
            seed.NutritionTargetSchedules.Add(Schedule(Version(new DateOnly(2026, 10, 1), NutritionTargetOrigin.Manual, null)));
            seed.UserProfiles.Add(new Gainer.Core.Profile.UserProfile
            {
                Id = Guid.NewGuid(),
                BirthDate = new DateOnly(1990, 5, 1),
                HeightCm = 180m,
                Sex = Gainer.Core.Profile.ProfileSex.Male,
                InitializedFields = Gainer.Core.Profile.UserProfileFields.BirthDate |
                    Gainer.Core.Profile.UserProfileFields.HeightCm | Gainer.Core.Profile.UserProfileFields.Sex,
                CreatedAtUtc = DateTime.UtcNow,
                UpdatedAtUtc = DateTime.UtcNow,
                Version = 1,
            });
            // A weight before both windows is read but not the newest.
            seed.DailyCheckIns.Add(Weighing(through.AddDays(-60), 90m, null));
            // 9000 steps on 20 days suggest an active daily life; the newest weight is 82 kg.
            for (int back = 0; back < 20; back++)
            {
                DailyCheckIn checkIn = Weighing(through.AddDays(-back), back == 0 ? 82m : 80m, null);
                checkIn.Steps = 9000;
                seed.DailyCheckIns.Add(checkIn);
            }

            await seed.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using AppDbContext first = PostgreSqlTestFixture.CreateContext(connectionString, firstUser);
        EnergyExpenditureResult result = await new InsightQueries(first, new TestUserContext(firstUser))
            .EnergyExpenditureAsync(through, through.AddDays(1), Berlin, TestContext.CancellationToken);

        int expected = EnergyCalculator.Calculate(new EnergyCalculatorInput
        {
            Sex = EnergySex.Male,
            BirthDate = new DateOnly(1990, 5, 1),
            OnDate = through,
            HeightCm = 180,
            WeightKg = 82,
            Mode = EnergyMode.Detailed,
            DailyActivityLevel = EnergyDailyActivityLevel.Active,
            Goal = EnergyGoal.Maintain,
        }).Results.TdeeKcal;
        Assert.AreEqual(expected, result.Current.FormulaTdeeKcal);
        Assert.AreSequenceEqual(new[] { EnergyExpenditureReasons.NotEnoughCompleteDays }, result.Current.Reasons.ToArray());
        Assert.IsNull(result.Current.BlendedTdeeKcal);

        await using AppDbContext second = PostgreSqlTestFixture.CreateContext(connectionString, secondUser);
        EnergyExpenditureResult isolated = await new InsightQueries(second, new TestUserContext(secondUser))
            .EnergyExpenditureAsync(through, through.AddDays(1), Berlin, TestContext.CancellationToken);
        Assert.IsNull(isolated.Current.FormulaTdeeKcal);
        Assert.AreEqual(0, isolated.Current.WeighIns);
    }

    [TestMethod]
    public async Task EnergyExpenditureIgnoresTheActivityAdjustment()
    {
        (string connectionString, Guid withAdjustment, Guid withoutAdjustment) = await CreateDatabaseAsync();
        DateOnly through = new(2026, 11, 29);
        DateOnly rest = through.AddDays(-1);
        foreach ((Guid user, bool enabled) in new[] { (withAdjustment, true), (withoutAdjustment, false) })
        {
            await using AppDbContext seed = PostgreSqlTestFixture.CreateContext(connectionString, user);
            NutritionTargetVersion version = Version(new DateOnly(2026, 10, 1), NutritionTargetOrigin.Manual, null);
            version.ActivityAdjustment = enabled;
            seed.NutritionTargetSchedules.Add(Schedule(version));
            // 1100 kcal reach half of the rest-day target (2000). The very active previous day would add the maximum
            // of +1000 kcal, and 1100 kcal would miss half of 3000; the complete days must not see it.
            seed.NutritionDays.Add(Day(rest, NutritionDayKind.Rest, (MealType.Lunch, 600m), (MealType.Dinner, 500m)));
            seed.DailyCheckIns.Add(Weighing(rest, 80m, null));
            for (int back = 1; back <= ActivityAdjustmentRule.WindowDays; back++)
            {
                seed.DailyActivityDays.Add(ActiveEnergy(rest.AddDays(-1 - back), 500));
            }
            seed.DailyActivityDays.Add(ActiveEnergy(rest.AddDays(-1), 2500));
            await seed.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using AppDbContext first = PostgreSqlTestFixture.CreateContext(connectionString, withAdjustment);
        EnergyExpenditureEstimate adjusted = (await new InsightQueries(first, new TestUserContext(withAdjustment))
            .EnergyExpenditureAsync(through, through.AddDays(1), Berlin, TestContext.CancellationToken)).Current;
        await using AppDbContext second = PostgreSqlTestFixture.CreateContext(connectionString, withoutAdjustment);
        EnergyExpenditureEstimate plain = (await new InsightQueries(second, new TestUserContext(withoutAdjustment))
            .EnergyExpenditureAsync(through, through.AddDays(1), Berlin, TestContext.CancellationToken)).Current;

        Assert.AreEqual(1, adjusted.CompleteDays);
        Assert.AreEqual(1100m, adjusted.AvgIntakeKcal);
        string[] noReasons = [];
        Assert.AreEqual(plain with { Reasons = noReasons }, adjusted with { Reasons = noReasons });
        Assert.AreSequenceEqual(plain.Reasons, adjusted.Reasons);
    }

    private static DailyActivityDay ActiveEnergy(DateOnly date, int kilocalories) => new()
    {
        Id = Guid.NewGuid(),
        LocalDate = date,
        ActiveEnergyKcal = kilocalories,
        CreatedAtUtc = DateTime.UtcNow,
        UpdatedAtUtc = DateTime.UtcNow,
        Version = 1,
    };

    private static NutritionTargetSchedule Schedule(NutritionTargetVersion version)
    {
        var schedule = new NutritionTargetSchedule
        {
            Id = version.NutritionTargetScheduleId,
            CreatedAtUtc = DateTime.UtcNow,
            UpdatedAtUtc = DateTime.UtcNow,
            Version = 1,
        };
        schedule.Versions.Add(version);
        return schedule;
    }

    /// <summary>3000 kcal on training days and 2000 kcal on rest days.</summary>
    private static NutritionTargetVersion Version(DateOnly from, NutritionTargetOrigin origin, string? derivation) => new()
    {
        Id = Guid.NewGuid(),
        NutritionTargetScheduleId = Guid.NewGuid(),
        EffectiveFrom = from,
        Name = "Ziel",
        Category = NutritionGoalCategory.Custom,
        InputMode = NutritionTargetInputMode.Grams,
        Kilocalories = 3000m,
        ProteinGrams = 180m,
        CarbohydrateGrams = 380m,
        FatGrams = 85m,
        RestInputMode = NutritionTargetInputMode.Grams,
        RestKilocalories = 2000m,
        RestProteinGrams = 180m,
        RestCarbohydrateGrams = 150m,
        RestFatGrams = 85m,
        Origin = origin,
        AlgorithmVersion = origin == NutritionTargetOrigin.Calculated ? EnergyCalculator.AlgorithmVersion : null,
        Reason = origin == NutritionTargetOrigin.Calculated ? "Mifflin-St Jeor" : null,
        Derivation = derivation,
    };

    private static NutritionDay Day(DateOnly date, NutritionDayKind? kind, params (MealType Meal, decimal Kcal)[] entries)
    {
        var day = new NutritionDay
        {
            Id = Guid.NewGuid(),
            LocalDate = date,
            DayKind = kind,
            CreatedAtUtc = DateTime.UtcNow,
            UpdatedAtUtc = DateTime.UtcNow,
            Version = 1,
        };
        for (int position = 0; position < entries.Length; position++)
        {
            day.Entries.Add(new NutritionEntry
            {
                Id = Guid.NewGuid(),
                NutritionDayId = day.Id,
                Meal = entries[position].Meal,
                Position = position,
                ProductName = "Meal",
                AmountGrams = 100m,
                Kilocalories = entries[position].Kcal,
                BasisGrams = 100m,
                KilocaloriesPerBasis = entries[position].Kcal,
            });
        }

        return day;
    }

    private static DailyCheckIn Weighing(DateOnly date, decimal weight, decimal? kilocalories) => new()
    {
        Id = Guid.NewGuid(),
        LocalDate = date,
        WeightKg = weight,
        CaloriesKcal = kilocalories,
        CreatedAtUtc = DateTime.UtcNow,
        UpdatedAtUtc = DateTime.UtcNow,
        Version = 1,
    };

    private static async Task SeedCheckInsAndWorkoutAsync(string connectionString, Guid userId, Guid exerciseId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.Exercises.Add(new Exercise
        {
            Id = exerciseId,
            OwnerUserId = userId,
            Name = "Bench",
            CreatedAtUtc = DateTime.UtcNow,
            UpdatedAtUtc = DateTime.UtcNow,
            Version = 1,
        });
        context.DailyCheckIns.AddRange(
            CheckIn(new DateOnly(2026, 8, 17), 80m),
            CheckIn(new DateOnly(2026, 8, 18), 81m));
        Guid workoutId = Guid.NewGuid();
        Guid workoutExerciseId = Guid.NewGuid();
        DateTime completed = new(2026, 8, 18, 20, 0, 0, DateTimeKind.Utc);
        context.Workouts.Add(new Workout
        {
            Id = workoutId,
            Title = "Snapshot",
            StartedAtUtc = completed.AddHours(-1),
            EndedAtUtc = completed,
            PreviousValueSource = PreviousValueSource.Exercise,
            CreatedAtUtc = completed.AddHours(-1),
            UpdatedAtUtc = completed,
            Version = 2,
        });
        context.WorkoutExercises.Add(new WorkoutExercise
        {
            Id = workoutExerciseId,
            WorkoutId = workoutId,
            SourceExerciseId = exerciseId,
            ExerciseNameSnapshot = "Bench",
            ExerciseTypeSnapshot = ExerciseType.Strength,
            Position = 0,
        });
        context.WorkoutSets.AddRange(
            Set(workoutId, workoutExerciseId, 0, 100m, 6),
            Set(workoutId, workoutExerciseId, 1, 100m, 12));
        await context.SaveChangesAsync();
    }

    private static DailyCheckIn CheckIn(DateOnly date, decimal weight) => new()
    {
        Id = Guid.NewGuid(),
        LocalDate = date,
        WeightKg = weight,
        CaloriesKcal = 2500m,
        ProteinGrams = 180m,
        CreatedAtUtc = DateTime.UtcNow,
        UpdatedAtUtc = DateTime.UtcNow,
        Version = 1,
    };

    private static DailyCheckIn BodyCheckIn(DateOnly date, decimal? bodyFatPercent, decimal? leanBodyMassKg)
    {
        DailyCheckIn checkIn = CheckIn(date, 80m);
        checkIn.BodyFatPercent = bodyFatPercent;
        checkIn.LeanBodyMassKg = leanBodyMassKg;
        return checkIn;
    }

    private static WorkoutSet Set(Guid workoutId, Guid exerciseId, int position, decimal weight, int reps) => new()
    {
        Id = Guid.NewGuid(),
        WorkoutId = workoutId,
        WorkoutExerciseId = exerciseId,
        Position = position,
        SetType = WorkoutSetType.Normal,
        WeightKg = weight,
        Repetitions = reps,
    };

    private sealed record TestUserContext(Guid? UserId) : IUserContext;

    private static async Task<(string ConnectionString, Guid FirstUser, Guid SecondUser)> CreateDatabaseAsync()
    {
        string connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        Guid first = Guid.NewGuid();
        Guid second = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        context.Users.AddRange(User(first), User(second));
        await context.SaveChangesAsync();
        return (connectionString, first, second);
    }

    private static AppUser User(Guid id) => new()
    {
        Id = id,
        UserName = $"{id:N}@example.test",
        NormalizedUserName = $"{id:N}@EXAMPLE.TEST",
        Email = $"{id:N}@example.test",
        NormalizedEmail = $"{id:N}@EXAMPLE.TEST",
        IsActive = true,
        SecurityStamp = Guid.NewGuid().ToString("N"),
        ConcurrencyStamp = Guid.NewGuid().ToString("N"),
    };
}
