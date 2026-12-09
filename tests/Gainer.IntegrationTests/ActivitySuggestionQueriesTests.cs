using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using Gainer.Core.Nutrition;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class ActivitySuggestionQueriesTests
{
    private static readonly DateOnly OnDate = new(2026, 11, 29);

    private static readonly EnergySession[] OwnSessions =
    [
        new(EnergyActivityKinds.Strength, 0.5, 60, EnergyIntensity.Moderate),
        new(EnergyActivityKinds.IndoorCycling, 0.25, 40, EnergyIntensity.Moderate),
    ];

    private static readonly EnergySession[] OtherSessions =
        [new(EnergyActivityKinds.Strength, 0.25, 120, EnergyIntensity.Moderate)];

    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task EachUserGetsOnlySuggestionsFromTheirOwnData()
    {
        (string connectionString, Guid own, Guid other) = await CreateDatabaseAsync();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, own))
        {
            for (int day = 1; day <= 14; day++) context.DailyCheckIns.Add(CheckIn(new DateOnly(2026, 11, day), 8000));
            // Today and the day before the window do not count, a check-in without steps is no step day.
            context.DailyCheckIns.AddRange(
                CheckIn(OnDate, 40000),
                CheckIn(new DateOnly(2026, 10, 31), 40000),
                CheckIn(new DateOnly(2026, 11, 20), steps: null));
            context.Workouts.AddRange(
                Workout(Utc("2026-11-10T17:00"), 60),
                Workout(Utc("2026-11-12T17:00"), 60),
                Workout(Utc("2026-11-13T17:00"), minutes: null),
                Workout(Utc("2026-11-14T17:00"), 90, deleted: true));
            // 45 minutes clock time with a pause of 5:00: the active 40 minutes count.
            CardioSession paused = Cardio(Utc("2026-11-15T17:00"), 45);
            paused.Pauses = [new CardioPauseValues(600, 900)];
            context.CardioSessions.Add(paused);
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, other))
        {
            for (int day = 1; day <= 15; day++) context.DailyCheckIns.Add(CheckIn(new DateOnly(2026, 11, day), 3000));
            context.Workouts.Add(Workout(Utc("2026-11-11T17:00"), 120));
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        ActivitySuggestion ownSuggestion = await SuggestAsync(connectionString, own);
        ActivitySuggestion otherSuggestion = await SuggestAsync(connectionString, other);

        Assert.AreEqual(EnergyDailyActivityLevel.Active, ownSuggestion.DailyActivityLevel);
        Assert.AreEqual(8000, ownSuggestion.AvgSteps);
        Assert.AreEqual(14, ownSuggestion.StepDays);
        Assert.AreSequenceEqual(OwnSessions, ownSuggestion.Sessions.ToArray());
        Assert.AreEqual(EnergyDailyActivityLevel.Sedentary, otherSuggestion.DailyActivityLevel);
        Assert.AreEqual(3000, otherSuggestion.AvgSteps);
        Assert.AreEqual(15, otherSuggestion.StepDays);
        Assert.AreSequenceEqual(OtherSessions, otherSuggestion.Sessions.ToArray());
    }

    [TestMethod]
    public async Task TrainingsBelongToTheLocalDayOnWhichTheyStarted()
    {
        (string connectionString, Guid own, Guid _) = await CreateDatabaseAsync();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, own))
        {
            // Berlin is UTC+1: the window runs from 2026-10-31T23:00Z up to 2026-11-28T23:00Z.
            context.Workouts.AddRange(
                Workout(Utc("2026-10-31T22:59"), 30),
                Workout(Utc("2026-10-31T23:00"), 60),
                Workout(Utc("2026-11-28T22:59"), 60),
                Workout(Utc("2026-11-28T23:00"), 90));
            context.CardioSessions.AddRange(
                Cardio(Utc("2026-10-31T22:59"), 30),
                Cardio(Utc("2026-11-28T23:00"), 30));
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        ActivitySuggestion suggestion = await SuggestAsync(connectionString, own);

        EnergySession session = Assert.ContainsSingle(suggestion.Sessions);
        Assert.AreEqual(new EnergySession(EnergyActivityKinds.Strength, 0.5, 60, EnergyIntensity.Moderate), session);
        Assert.Contains(ActivitySuggestionNotes.NotEnoughStepDays, suggestion.Notes);
    }

    [TestMethod]
    public async Task AppleHealthStepsGiveADailyLevelWithoutCheckIns()
    {
        (string connectionString, Guid own, Guid other) = await CreateDatabaseAsync();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, own))
        {
            // Only Apple Health days: no weighed check-in needed. Active energy feeds nothing.
            for (int day = 1; day <= 14; day++) context.DailyActivityDays.Add(Activity(new DateOnly(2026, 11, day), 8000, 900));
            // A day with both a check-in and an activity row counts once with its higher steps.
            context.DailyCheckIns.Add(CheckIn(new DateOnly(2026, 11, 10), 4000));
            // Without steps no step day; today and before the window do not count.
            context.DailyActivityDays.AddRange(
                Activity(new DateOnly(2026, 11, 20), steps: null, activeEnergyKcal: 600),
                Activity(OnDate, 40000, 2000),
                Activity(new DateOnly(2026, 10, 31), 40000, 2000));
            // An imported Apple Health session is a normal cardio session and counts.
            CardioSession imported = Cardio(Utc("2026-11-15T17:00"), 45);
            imported.Source = CardioSessionSources.HealthKit;
            imported.SourceName = "Apple Watch";
            context.CardioSessions.Add(imported);
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, other))
        {
            for (int day = 1; day <= 15; day++) context.DailyActivityDays.Add(Activity(new DateOnly(2026, 11, day), 3000, 100));
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        ActivitySuggestion ownSuggestion = await SuggestAsync(connectionString, own);
        ActivitySuggestion otherSuggestion = await SuggestAsync(connectionString, other);

        Assert.AreEqual(EnergyDailyActivityLevel.Active, ownSuggestion.DailyActivityLevel);
        Assert.AreEqual(8000, ownSuggestion.AvgSteps);
        Assert.AreEqual(14, ownSuggestion.StepDays);
        Assert.AreSequenceEqual(
            new[] { new EnergySession(EnergyActivityKinds.IndoorCycling, 0.25, 45, EnergyIntensity.Moderate) },
            ownSuggestion.Sessions.ToArray());
        Assert.AreEqual(EnergyDailyActivityLevel.Sedentary, otherSuggestion.DailyActivityLevel);
        Assert.AreEqual(3000, otherSuggestion.AvgSteps);
        Assert.AreEqual(15, otherSuggestion.StepDays);
        Assert.IsEmpty(otherSuggestion.Sessions);
    }

    private static DailyActivityDay Activity(DateOnly localDate, int? steps, int? activeEnergyKcal) => new()
    {
        Id = Guid.NewGuid(),
        LocalDate = localDate,
        Steps = steps,
        ActiveEnergyKcal = activeEnergyKcal,
        CreatedAtUtc = DateTime.UtcNow,
        UpdatedAtUtc = DateTime.UtcNow,
        Version = 1,
    };

    private async Task<ActivitySuggestion> SuggestAsync(string connectionString, Guid userId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return await new ActivitySuggestionQueries(context)
            .GetAsync(OnDate, LocalDays.Default, TestContext.CancellationToken);
    }

    private static DateTime Utc(string value) =>
        DateTime.SpecifyKind(
            DateTime.Parse(value, System.Globalization.CultureInfo.InvariantCulture),
            DateTimeKind.Utc);

    private static DailyCheckIn CheckIn(DateOnly localDate, int? steps) => new()
    {
        Id = Guid.NewGuid(),
        LocalDate = localDate,
        WeightKg = 80,
        Steps = steps,
        CreatedAtUtc = DateTime.UtcNow,
        UpdatedAtUtc = DateTime.UtcNow,
        Version = 1,
    };

    private static Workout Workout(DateTime startedAtUtc, int? minutes, bool deleted = false) => new()
    {
        Id = Guid.NewGuid(),
        Title = "Training",
        StartedAtUtc = startedAtUtc,
        EndedAtUtc = minutes is { } duration ? startedAtUtc.AddMinutes(duration) : null,
        DeletedAtUtc = deleted ? startedAtUtc.AddDays(1) : null,
        CreatedAtUtc = startedAtUtc,
        UpdatedAtUtc = startedAtUtc,
        Version = 1,
    };

    private static CardioSession Cardio(DateTime startedAtUtc, int minutes) => new()
    {
        Id = Guid.NewGuid(),
        StartedAtUtc = startedAtUtc,
        EndedAtUtc = startedAtUtc.AddMinutes(minutes),
        SampleIntervalSeconds = 5,
        HeartRateBpm = [120],
        CreatedAtUtc = startedAtUtc,
        UpdatedAtUtc = startedAtUtc,
        Version = 1,
    };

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
