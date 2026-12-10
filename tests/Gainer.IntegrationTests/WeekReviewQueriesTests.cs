using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using Gainer.Core.Mutations;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using Gainer.Core.Security;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;

namespace Gainer.IntegrationTests;

/// <summary>The inputs of the week review come from the signed-in user's data only.</summary>
[TestClass]
public sealed class WeekReviewQueriesTests
{
    public TestContext TestContext { get; set; } = null!;

    private static readonly TimeZoneInfo Berlin = TimeZoneInfo.FindSystemTimeZoneById("Europe/Berlin");
    private static readonly Guid BenchPress = Guid.Parse("0159d8e1-ec7a-527a-9887-5cb4f70b1c83");
    private static readonly DateOnly WeekStart = new(2026, 8, 17);
    private static readonly DateOnly Today = new(2026, 8, 26);

    [TestMethod]
    public async Task LoadsTheOwnWeekWithHistoryPreviousWeekAndAllAreas()
    {
        (string connectionString, Guid owner, Guid other) = await CreateDatabaseAsync();
        await using (AppDbContext seed = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            // Two weeks before: only the history of the record.
            AddWorkout(seed, Local(WeekStart.AddDays(-14), 18), 120m);
            AddWorkout(seed, Local(WeekStart.AddDays(-6), 18), 100m);
            AddWorkout(seed, Local(WeekStart.AddDays(1), 18), 110m);
            // Started on the following Monday: not part of the week.
            AddWorkout(seed, Local(WeekStart.AddDays(7), 0).AddMinutes(30), 300m);
            seed.DailyCheckIns.Add(CheckIn(WeekStart.AddDays(-5), 80m, null));
            seed.DailyCheckIns.Add(CheckIn(WeekStart.AddDays(2), 79m, 8000));
            seed.DailyActivityDays.Add(Activity(WeekStart.AddDays(2), 10_000, activeEnergyKcal: null));
            seed.WaterIntakeDays.Add(Water(WeekStart.AddDays(3), 1800));
            // 30 minutes clock time with a pause of 2:00: 28 active minutes count.
            CardioSession paused = Cardio(Local(WeekStart.AddDays(4), 7));
            paused.Pauses = [new CardioPauseValues(600, 720)];
            seed.CardioSessions.Add(paused);
            seed.NutritionDays.Add(NutritionDay(WeekStart.AddDays(1), 2050m, 140m));
            seed.BodyGoals.Add(Goal(WeekStart.AddDays(-30), endedAtUtc: null));
            // Ended on Monday 00:30 local time, still Sunday in UTC: the local day counts.
            seed.BodyGoals.Add(Goal(WeekStart.AddDays(-60), Local(WeekStart.AddDays(7), 0).AddMinutes(30)));
            seed.UserProfiles.Add(new UserProfile
            {
                Id = Guid.NewGuid(),
                WeightUnit = ProfileWeightUnit.Lb,
                CreatedAtUtc = DateTime.UtcNow,
                UpdatedAtUtc = DateTime.UtcNow,
                Version = 1,
            });
            await seed.SaveChangesAsync(TestContext.CancellationToken);
            await SaveTargetAsync(seed, owner);
        }
        await using (AppDbContext seed = PostgreSqlTestFixture.CreateContext(connectionString, other))
        {
            AddWorkout(seed, Local(WeekStart.AddDays(2), 18), 500m);
            seed.DailyCheckIns.Add(CheckIn(WeekStart.AddDays(2), 120m, 30_000));
            seed.WaterIntakeDays.Add(Water(WeekStart.AddDays(3), 5000));
            seed.CardioSessions.Add(Cardio(Local(WeekStart.AddDays(4), 9)));
            seed.NutritionDays.Add(NutritionDay(WeekStart.AddDays(1), 9999m, 10m));
            await seed.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        WeekReviewData data = await new WeekReviewQueries(context, new TestUserContext(owner))
            .InputAsync(WeekStart, Today, Berlin, TestContext.CancellationToken);
        WeekReview review = WeekReviewCalculator.Compute(data.Input);

        Assert.AreEqual(ProfileWeightUnit.Lb, data.WeightUnit);
        Assert.HasCount(3, data.Input.Workouts);
        WeekReviewTraining training = review.Training!;
        Assert.AreEqual(1, training.Workouts);
        Assert.AreEqual(550m, training.VolumeKg);
        Assert.AreEqual(500m, training.PreviousVolumeKg);
        Assert.AreEqual(10, training.VolumeChangePercent);
        // 110 kg beats last week's 100 kg but not the 120 kg of the history, which only the full history knows.
        Assert.IsEmpty(training.Records);
        Assert.IsTrue(data.Input.ExerciseNames.ContainsKey(BenchPress));

        WeekReviewNutrition nutrition = review.Nutrition!;
        Assert.AreEqual(1, nutrition.LoggedDays);
        Assert.AreEqual(2050, nutrition.AverageKilocalories);
        Assert.AreEqual(1, nutrition.CaloriesHitDays);
        Assert.AreEqual(1, nutrition.ProteinTargetDays);
        Assert.AreEqual(1, nutrition.ProteinHitDays);

        WeekReviewWeight weight = review.Weight!;
        Assert.AreEqual(79m, weight.AverageWeightKg);
        Assert.AreEqual(-1m, weight.ChangeKg);
        Assert.IsNotNull(weight.Goal);
        Assert.IsNull(data.Input.BodyGoals.Single(item => item.Goal.StartDate == WeekStart.AddDays(-30)).EndedOn);
        Assert.AreEqual(WeekStart.AddDays(7), data.Input.BodyGoals.Single(item => item.Goal.StartDate == WeekStart.AddDays(-60)).EndedOn);

        Assert.AreEqual(1, review.Cardio!.Sessions);
        Assert.AreEqual(28, review.Cardio.TotalMinutes);
        Assert.AreEqual(new WeekReviewAverage(10_000, 1), review.Steps);
        Assert.AreEqual(new WeekReviewAverage(1800, 1), review.Water);
        Assert.IsNull(training.WeeklyGoal);
    }

    [TestMethod]
    public async Task TheCalorieTargetIncludesTheActivityAdjustmentFromTheOwnActiveEnergy()
    {
        (string connectionString, Guid owner, Guid other) = await CreateDatabaseAsync();
        DateOnly logged = WeekStart.AddDays(1);
        await using (AppDbContext seed = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            // 28 days of 500 kcal before the previous day, 900 kcal on it: 3/4 of the 400 kcal above is +300 kcal.
            for (int day = 1; day <= ActivityAdjustmentRule.WindowDays; day++)
            {
                seed.DailyActivityDays.Add(Activity(logged.AddDays(-1 - day), steps: null, activeEnergyKcal: 500));
            }
            seed.DailyActivityDays.Add(Activity(logged.AddDays(-1), steps: null, activeEnergyKcal: 900));
            // 2250 kcal misses the 2000 kcal target but hits 2300 kcal.
            seed.NutritionDays.Add(NutritionDay(logged, 2250m, 150m));
            await seed.SaveChangesAsync(TestContext.CancellationToken);
            await SaveTargetAsync(seed, owner, activityAdjustment: true);
        }
        await using (AppDbContext seed = PostgreSqlTestFixture.CreateContext(connectionString, other))
        {
            seed.DailyActivityDays.Add(Activity(logged.AddDays(-1), steps: null, activeEnergyKcal: 3000));
            seed.NutritionDays.Add(NutritionDay(logged, 2250m, 150m));
            await seed.SaveChangesAsync(TestContext.CancellationToken);
            await SaveTargetAsync(seed, other, activityAdjustment: false);
        }

        await using AppDbContext ownContext = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        WeekReviewData own = await new WeekReviewQueries(ownContext, new TestUserContext(owner))
            .InputAsync(WeekStart, Today, Berlin, TestContext.CancellationToken);
        await using AppDbContext otherContext = PostgreSqlTestFixture.CreateContext(connectionString, other);
        WeekReviewData others = await new WeekReviewQueries(otherContext, new TestUserContext(other))
            .InputAsync(WeekStart, Today, Berlin, TestContext.CancellationToken);

        Assert.AreEqual(900, own.Input.ActiveEnergyKcal[logged.AddDays(-1)]);
        Assert.AreEqual(500, own.Input.ActiveEnergyKcal[logged.AddDays(-1 - ActivityAdjustmentRule.WindowDays)]);
        Assert.AreEqual(1, WeekReviewCalculator.Compute(own.Input).Nutrition!.CaloriesHitDays);
        Assert.AreEqual(3000, others.Input.ActiveEnergyKcal[logged.AddDays(-1)]);
        Assert.HasCount(1, others.Input.ActiveEnergyKcal);
        // The switch is off for the other user: 2250 kcal misses the plain 2000 kcal target.
        Assert.AreEqual(0, WeekReviewCalculator.Compute(others.Input).Nutrition!.CaloriesHitDays);
    }

    [TestMethod]
    public async Task AnotherUserWithoutDataGetsAnEmptyWeek()
    {
        (string connectionString, Guid owner, Guid other) = await CreateDatabaseAsync();
        await using (AppDbContext seed = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            AddWorkout(seed, Local(WeekStart.AddDays(1), 18), 110m);
            seed.DailyCheckIns.Add(CheckIn(WeekStart.AddDays(2), 79m, 8000));
            seed.WaterIntakeDays.Add(Water(WeekStart.AddDays(3), 1800));
            seed.CardioSessions.Add(Cardio(Local(WeekStart.AddDays(4), 7)));
            seed.NutritionDays.Add(NutritionDay(WeekStart.AddDays(1), 2050m, 140m));
            await seed.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, other);
        WeekReviewData data = await new WeekReviewQueries(context, new TestUserContext(other))
            .InputAsync(WeekStart, Today, Berlin, TestContext.CancellationToken);

        Assert.AreEqual(ProfileWeightUnit.Kg, data.WeightUnit);
        Assert.IsFalse(WeekReviewCalculator.Compute(data.Input).HasData);
        Assert.IsEmpty(data.Input.Workouts);
        Assert.IsEmpty(data.Input.CheckIns);
    }

    [TestMethod]
    public async Task RejectsAWeekNotStartingOnMonday()
    {
        (string connectionString, Guid owner, _) = await CreateDatabaseAsync();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        await Assert.ThrowsExactlyAsync<ArgumentException>(() => new WeekReviewQueries(context, new TestUserContext(owner))
            .InputAsync(WeekStart.AddDays(2), Today, Berlin, TestContext.CancellationToken));
    }

    private static DateTime Local(DateOnly date, int hour) => LocalDays.StartOfDayUtc(date, Berlin).AddHours(hour);

    private async Task SaveTargetAsync(AppDbContext context, Guid userId, bool activityAdjustment = false)
    {
        NutritionTargetVersionDraft version = NutritionTargetVersionDraft.Create(Guid.NewGuid(), WeekStart.AddDays(-30),
            new NutritionMacroTargets(2000m, 150m, 220m, 70m), new NutritionTargetOptions());
        await new NutritionTargetScheduleMutationHandler(context, new TestUserContext(userId), TimeProvider.System).SaveAsync(
            SaveNutritionTargetScheduleMutation.Create(
                MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
                Guid.NewGuid(),
                0,
                NutritionTargetScheduleDraft.Create([version with { ActivityAdjustment = activityAdjustment }])),
            TestContext.CancellationToken);
    }

    private static void AddWorkout(AppDbContext context, DateTime startedAtUtc, decimal weightKg)
    {
        Guid workoutId = Guid.NewGuid();
        Guid blockId = Guid.NewGuid();
        context.Workouts.Add(new Workout
        {
            Id = workoutId,
            Title = "Woche",
            StartedAtUtc = startedAtUtc,
            EndedAtUtc = startedAtUtc.AddHours(1),
            PreviousValueSource = PreviousValueSource.Exercise,
            CreatedAtUtc = startedAtUtc,
            UpdatedAtUtc = startedAtUtc,
            Version = 1,
        });
        context.WorkoutExercises.Add(new WorkoutExercise
        {
            Id = blockId,
            WorkoutId = workoutId,
            SourceExerciseId = BenchPress,
            ExerciseNameSnapshot = "Übung",
            ExerciseTypeSnapshot = ExerciseType.Strength,
            Position = 0,
        });
        context.WorkoutSets.Add(new WorkoutSet
        {
            Id = Guid.NewGuid(),
            WorkoutId = workoutId,
            WorkoutExerciseId = blockId,
            Position = 0,
            SetType = WorkoutSetType.Normal,
            WeightKg = weightKg,
            Repetitions = 5,
        });
    }

    private static DailyCheckIn CheckIn(DateOnly date, decimal weight, int? steps) => new()
    {
        Id = Guid.NewGuid(),
        LocalDate = date,
        WeightKg = weight,
        Steps = steps,
        CreatedAtUtc = DateTime.UtcNow,
        UpdatedAtUtc = DateTime.UtcNow,
        Version = 1,
    };

    private static DailyActivityDay Activity(DateOnly date, int? steps, int? activeEnergyKcal) => new()
    {
        Id = Guid.NewGuid(),
        LocalDate = date,
        Steps = steps,
        ActiveEnergyKcal = activeEnergyKcal,
        CreatedAtUtc = DateTime.UtcNow,
        UpdatedAtUtc = DateTime.UtcNow,
        Version = 1,
    };

    private static WaterIntakeDay Water(DateOnly date, int amountMl) => new()
    {
        Id = Guid.NewGuid(),
        LocalDate = date,
        AmountMl = amountMl,
        CreatedAtUtc = DateTime.UtcNow,
        UpdatedAtUtc = DateTime.UtcNow,
        Version = 1,
    };

    private static CardioSession Cardio(DateTime startedAtUtc) => new()
    {
        Id = Guid.NewGuid(),
        ActivityType = CardioActivityTypes.Running,
        StartedAtUtc = startedAtUtc,
        EndedAtUtc = startedAtUtc.AddMinutes(30),
        TargetZoneLowBpm = 110,
        TargetZoneHighBpm = 140,
        SampleIntervalSeconds = 5,
        HeartRateBpm = [0, 120, 130, 150],
        CreatedAtUtc = DateTime.UtcNow,
        UpdatedAtUtc = DateTime.UtcNow,
        Version = 1,
    };

    private static NutritionDay NutritionDay(DateOnly date, decimal kilocalories, decimal proteinGrams)
    {
        var day = new NutritionDay
        {
            Id = Guid.NewGuid(),
            LocalDate = date,
            CreatedAtUtc = DateTime.UtcNow,
            UpdatedAtUtc = DateTime.UtcNow,
            Version = 1,
        };
        day.Entries.Add(new NutritionEntry
        {
            Id = Guid.NewGuid(),
            NutritionDayId = day.Id,
            Meal = MealType.Lunch,
            Position = 0,
            ProductName = "Woche",
            AmountGrams = 100m,
            Kilocalories = kilocalories,
            ProteinGrams = proteinGrams,
            BasisGrams = 100m,
            KilocaloriesPerBasis = kilocalories,
            ProteinGramsPerBasis = proteinGrams,
        });
        return day;
    }

    private static BodyGoal Goal(DateOnly startDate, DateTime? endedAtUtc) => new()
    {
        Id = Guid.NewGuid(),
        Kind = BodyGoalKind.Cut,
        StartWeightKg = 85m,
        TargetWeightKg = 75m,
        StartDate = startDate,
        CreatedAtUtc = DateTime.UtcNow,
        EndedAtUtc = endedAtUtc,
        Version = 1,
    };

    private static async Task<(string ConnectionString, Guid Owner, Guid Other)> CreateDatabaseAsync()
    {
        string connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        Guid owner = Guid.NewGuid();
        Guid other = Guid.NewGuid();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        context.Users.AddRange(User(owner), User(other));
        await context.SaveChangesAsync();
        return (connectionString, owner, other);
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

    private sealed record TestUserContext(Guid? UserId) : IUserContext;
}
