using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Gainer.Api.Composition;
using Gainer.Api.Security;
using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using Gainer.Core.Mutations;
using Gainer.Core.Nutrition;
using Gainer.Core.Security;
using Gainer.Core.Sharing;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;

namespace Gainer.IntegrationTests;

/// <summary>The API with Postgres for the share link tests: accounts, signed-in clients and seeded data.</summary>
internal sealed class ShareLinkTestHost : IAsyncDisposable
{
    public const string Password = "Correct-horse-42!";
    public const string BaseAddress = "https://gainer.markfort.xyz";
    public const string LinksPath = "/api/v1/share-links";

    private static readonly JsonSerializerOptions WebJson = new(JsonSerializerDefaults.Web);
    private readonly string keyRingPath;

    private ShareLinkTestHost(WebApplication app, string connectionString, string keyRingPath)
    {
        App = app;
        ConnectionString = connectionString;
        this.keyRingPath = keyRingPath;
    }

    public WebApplication App { get; }
    public string ConnectionString { get; }

    /// <summary>Yesterday in Berlin: a finished day the tools accept.</summary>
    public static DateOnly Yesterday { get; } =
        DateOnly.FromDateTime(TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, LocalDays.Default)).AddDays(-1);

    /// <summary>A local time of <see cref="Yesterday" /> in UTC.</summary>
    public static DateTime YesterdayAt(int hour, int minute = 0) =>
        LocalDays.StartOfDayUtc(Yesterday, LocalDays.Default).AddHours(hour).AddMinutes(minute);

    /// <summary>Monday of last week in Berlin: a completed week.</summary>
    public static DateOnly LastWeekMonday { get; } = SharePeriods.Monday(Yesterday.AddDays(1)).AddDays(-7);

    /// <summary>The first day of last month in Berlin: a completed month.</summary>
    public static DateOnly LastMonthFirst { get; } =
        new DateOnly(Yesterday.AddDays(1).Year, Yesterday.AddDays(1).Month, 1).AddMonths(-1);

    /// <summary>A local time of <paramref name="date" /> in Berlin as UTC.</summary>
    public static DateTime LocalAt(DateOnly date, int hour, int minute = 0) =>
        LocalDays.StartOfDayUtc(date, LocalDays.Default).AddHours(hour).AddMinutes(minute);

    public static async Task<ShareLinkTestHost> StartAsync(
        CancellationToken cancellationToken,
        Action<WebApplicationBuilder>? configure = null,
        ILoggerProvider? logs = null)
    {
        string connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        string keyRingPath = Path.Combine(Path.GetTempPath(), $"gainer-share-links-{Guid.NewGuid():N}");
        var builder = WebApplication.CreateBuilder();
        builder.Logging.ClearProviders();
        if (logs is not null)
        {
            builder.Logging.AddProvider(logs);
        }

        builder.WebHost.UseTestServer();
        builder.Configuration["ConnectionStrings:gainer-db"] = connectionString;
        builder.Configuration[GainerIdentityOptions.DataProtectionKeysPathConfigurationKey] = keyRingPath;
        builder.Configuration[GainerIdentityOptions.PasskeyServerDomainConfigurationKey] = "gainer.markfort.xyz";
        configure?.Invoke(builder);
        builder.AddGainerApi();
        builder.AddGainerPersistence();
        builder.AddGainerIdentity();
        WebApplication app = builder.Build();
        app.MapGainerApi();
        await app.StartAsync(cancellationToken);
        return new ShareLinkTestHost(app, connectionString, keyRingPath);
    }

    public async ValueTask DisposeAsync()
    {
        await App.DisposeAsync();
        if (Directory.Exists(keyRingPath))
        {
            Directory.Delete(keyRingPath, recursive: true);
        }
    }

    public HttpClient Client()
    {
        HttpClient client = App.GetTestClient();
        client.BaseAddress = new Uri(BaseAddress);
        return client;
    }

    /// <summary>A new account and a client signed in with it.</summary>
    public async Task<(Guid Id, HttpClient Client)> SignedInAsync(string email, params string[] roles)
    {
        Guid id;
        await using (AsyncServiceScope scope = App.Services.CreateAsyncScope())
        {
            UserManager<AppUser> users = scope.ServiceProvider.GetRequiredService<UserManager<AppUser>>();
            var user = new AppUser { Id = Guid.NewGuid(), UserName = email, Email = email, EmailConfirmed = true, IsActive = true };
            IdentityResult created = await users.CreateAsync(user, Password);
            Assert.IsTrue(created.Succeeded, string.Join(", ", created.Errors.Select(error => error.Code)));
            foreach (string role in roles)
            {
                RoleManager<IdentityRole<Guid>> roleManager = scope.ServiceProvider.GetRequiredService<RoleManager<IdentityRole<Guid>>>();
                if (!await roleManager.RoleExistsAsync(role))
                {
                    await roleManager.CreateAsync(new IdentityRole<Guid>(role) { Id = Guid.NewGuid() });
                }

                IdentityResult added = await users.AddToRoleAsync(user, role);
                Assert.IsTrue(added.Succeeded, string.Join(", ", added.Errors.Select(error => error.Code)));
            }

            id = user.Id;
        }

        HttpClient client = Client();
        await client.AuthenticateAsync(email, Password);
        return (id, client);
    }

    public AppDbContext Context(Guid? userId = null) => PostgreSqlTestFixture.CreateContext(ConnectionString, userId);

    public async Task<(Guid Id, string Name)> BaseExerciseAsync(Guid userId, bool bodyweight = false)
    {
        await using AppDbContext context = Context(userId);
        var exercise = await context.Exercises.AsNoTracking()
            .Where(item => item.OwnerUserId == null && item.PrimaryMuscles.Length > 0
                && (bodyweight
                    ? item.ExerciseType == ExerciseType.BodyweightLoaded || item.ExerciseType == ExerciseType.BodyweightOnly
                    : item.ExerciseType == ExerciseType.Strength && item.BodyweightFactor == null && item.WeightFactor == null))
            .OrderBy(item => item.Name)
            .Select(item => new { item.Id, item.Name })
            .FirstAsync();
        return (exercise.Id, exercise.Name);
    }

    /// <summary>A finished workout; <paramref name="endedAtUtc" /> null leaves it running.</summary>
    public async Task<Guid> SeedWorkoutAsync(
        Guid userId,
        string title,
        DateTime startedAtUtc,
        DateTime? endedAtUtc,
        string? notes,
        params (Guid ExerciseId, string Name, string? Notes, (string Type, decimal Weight, int Reps, string? Notes)[] Sets)[] exercises)
    {
        await using AppDbContext context = Context(userId);
        var handler = new WorkoutMutationHandler(context, new FixedUser(userId), TimeProvider.System, null);
        Guid workoutId = Guid.NewGuid();
        Guid[] exerciseIds = exercises.Select(exercise => exercise.ExerciseId).ToArray();
        Dictionary<Guid, ExerciseType> types = await context.Exercises.AsNoTracking()
            .Where(item => exerciseIds.Contains(item.Id))
            .ToDictionaryAsync(item => item.Id, item => item.ExerciseType);
        WorkoutExerciseValues[] blocks = exercises
            .Select(exercise => new WorkoutExerciseValues(
                Guid.NewGuid(),
                exercise.ExerciseId,
                exercise.Name,
                ExerciseTypes.ToStorageValue(types.GetValueOrDefault(exercise.ExerciseId)),
                exercise.Notes,
                null,
                exercise.Sets
                    .Select(set => new WorkoutSetValues(Guid.NewGuid(), set.Type, set.Weight, set.Reps, null, set.Notes))
                    .ToList()))
            .ToArray();
        await handler.CreateAsync(CreateWorkoutMutation.Create(
            MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
            new WorkoutValues(workoutId, title, notes, startedAtUtc, endedAtUtc, "exercise", null, null, blocks)));
        return workoutId;
    }

    /// <summary>A workout of <see cref="Yesterday" /> at 18:00 with one exercise and three sets.</summary>
    public async Task<Guid> SeedSimpleWorkoutAsync(Guid userId, string title = "Push A", string? notes = null)
    {
        (Guid exerciseId, string name) = await BaseExerciseAsync(userId);
        return await SeedWorkoutAsync(userId, title, YesterdayAt(18), YesterdayAt(19, 5), notes,
            (exerciseId, name, null, [("warmup", 40m, 10, null), ("normal", 80m, 8, null), ("normal", 82.5m, 8, null)]));
    }

    /// <summary>
    /// Gives a stored workout a 5-s heart rate series from its start to its end, the completion times of its sets in
    /// their order (exercise, then set; null leaves a set without time) and the energy. The series is 100 bpm, with the
    /// 25 s before each completion at that set's peak.
    /// </summary>
    public static async Task AddHeartRateAsync(
        AppDbContext context,
        Guid workoutId,
        (int Second, int Peak)?[] sets,
        decimal? energyKcal = 295m,
        string? energyMethod = "met")
    {
        Workout workout = await context.Workouts.SingleAsync(item => item.Id == workoutId);
        int count = (int)Math.Ceiling((workout.EndedAtUtc!.Value - workout.StartedAtUtc).TotalSeconds / 5);
        int[] bpm = Enumerable.Repeat(100, count).ToArray();
        List<WorkoutSet> stored = await context.WorkoutSets
            .Where(item => item.WorkoutId == workoutId)
            .Join(context.WorkoutExercises, set => set.WorkoutExerciseId, exercise => exercise.Id, (set, exercise) => new { set, exercise.Position })
            .OrderBy(item => item.Position)
            .ThenBy(item => item.set.Position)
            .Select(item => item.set)
            .ToListAsync();
        for (int index = 0; index < stored.Count && index < sets.Length; index++)
        {
            if (sets[index] is not { } set) continue;
            stored[index].CompletedAtUtc = workout.StartedAtUtc.AddSeconds(set.Second);
            for (int sample = Math.Max((set.Second - 25) / 5, 0); sample <= Math.Min(set.Second / 5, count - 1); sample++)
            {
                bpm[sample] = set.Peak;
            }
        }

        workout.SampleIntervalSeconds = 5;
        workout.HeartRateBpm = bpm;
        workout.HeartRateSensorName = "Polar H10";
        workout.EnergyKcal = energyKcal;
        workout.EnergyMethod = energyKcal is null ? null : energyMethod;
        workout.EnergyAlgorithm = energyKcal is not null && UnitEnergyMethods.IsEstimate(energyMethod) ? UnitEnergy.AlgorithmVersion : null;
        await context.SaveChangesAsync();
    }

    public async Task SeedNutritionAsync(
        Guid userId,
        DateOnly date,
        params (MealType Meal, string Product, decimal Grams, decimal Kilocalories, decimal Protein, TimeOnly Time)[] entries)
    {
        await using AppDbContext context = Context(userId);
        DateTime now = DateTime.UtcNow;
        var day = new NutritionDay { Id = Guid.NewGuid(), LocalDate = date, CreatedAtUtc = now, UpdatedAtUtc = now, Version = 1 };
        int position = 0;
        foreach ((MealType meal, string product, decimal grams, decimal kilocalories, decimal protein, TimeOnly time) in entries)
        {
            day.Entries.Add(new NutritionEntry
            {
                Id = Guid.NewGuid(),
                NutritionDayId = day.Id,
                Meal = meal,
                Position = position++,
                ProductName = product,
                AmountGrams = grams,
                Kilocalories = kilocalories,
                ProteinGrams = protein,
                BasisGrams = grams,
                KilocaloriesPerBasis = kilocalories,
                ProteinGramsPerBasis = protein,
                LocalTime = time,
            });
        }

        context.NutritionDays.Add(day);
        await context.SaveChangesAsync();
    }

    /// <summary>
    /// A 5.2 km run of 50 min from <paramref name="startedAtUtc" /> with six splits, two best efforts, a 5-s heart rate
    /// series (none with <paramref name="heartRate" /> off) and a note. With <paramref name="track" /> it stores a
    /// made-up track of 520 points 10 m apart going north; <paramref name="configure" /> changes the session before it
    /// is stored.
    /// </summary>
    public async Task<Guid> SeedRunAsync(
        Guid userId,
        DateTime startedAtUtc,
        bool track,
        bool heartRate = false,
        Action<CardioSession>? configure = null)
    {
        await using AppDbContext context = Context(userId);
        DateTime now = DateTime.UtcNow;
        var session = new CardioSession
        {
            Id = Guid.NewGuid(),
            ActivityType = CardioActivityTypes.Running,
            StartedAtUtc = startedAtUtc,
            EndedAtUtc = startedAtUtc.AddMinutes(50),
            TargetZoneLowBpm = 140,
            TargetZoneHighBpm = 165,
            SampleIntervalSeconds = 5,
            HeartRateBpm = heartRate ? Enumerable.Range(0, 600).Select(index => 140 + index % 25).ToArray() : [],
            SensorName = heartRate ? "Brustgurt Test" : null,
            DistanceKm = 5.2m,
            EnergyKcal = 410m,
            EnergyMethod = UnitEnergyMethods.Manual,
            Notes = "Runde am Kanal",
            TrackRecorded = track,
            ElevationGainM = 42,
            ElevationLossM = 40,
            Splits = Enumerable.Range(1, 6)
                .Select(index => new CardioSplitValues(index, index < 6 ? 1_000 : 200, index < 6 ? 300 : 60, 7, 6, heartRate ? 152 : null))
                .ToArray(),
            BestEfforts = [new CardioBestEffortValues(1_000, 290, 300), new CardioBestEffortValues(5_000, 1_500, 0)],
            CreatedAtUtc = now,
            UpdatedAtUtc = now,
            Version = 1,
        };
        configure?.Invoke(session);
        context.CardioSessions.Add(session);
        if (track)
        {
            const int points = 520;
            context.CardioTracks.Add(new CardioTrack
            {
                SessionId = session.Id,
                OffsetsMs = Enumerable.Range(0, points).Select(index => index * 5_000).ToArray(),
                LatitudesE6 = Enumerable.Range(0, points).Select(index => TrackLatitudeE6 + index * 90).ToArray(),
                LongitudesE6 = Enumerable.Range(0, points).Select(index => TrackLongitudeE6 + index % 3 * 20).ToArray(),
                AltitudesDm = Enumerable.Range(0, points).Select(index => (int?)(1_000 + index % 40)).ToArray(),
                CreatedAtUtc = now,
            });
        }

        await context.SaveChangesAsync();
        return session.Id;
    }

    /// <summary>Latitude of the start of the made-up track, degrees · 10⁶.</summary>
    public const int TrackLatitudeE6 = 47_100_000;

    /// <summary>Longitude of the start of the made-up track, degrees · 10⁶.</summary>
    public const int TrackLongitudeE6 = 9_300_000;

    /// <summary>
    /// One target schedule with the given versions, without rest day and activity adjustment; a calculated version
    /// carries the calculator metadata and a derivation with basal and total expenditure.
    /// </summary>
    public async Task SeedTargetsAsync(
        Guid userId,
        params (DateOnly From, DateOnly? Until, NutritionTargetOrigin Origin, NutritionMacroTargets Macros)[] versions)
    {
        await using AppDbContext context = Context(userId);
        var schedule = new NutritionTargetSchedule
        {
            Id = Guid.NewGuid(),
            CreatedAtUtc = DateTime.UtcNow,
            UpdatedAtUtc = DateTime.UtcNow,
            Version = 1,
        };
        foreach ((DateOnly from, DateOnly? until, NutritionTargetOrigin origin, NutritionMacroTargets macros) in versions)
        {
            bool calculated = origin == NutritionTargetOrigin.Calculated;
            schedule.Versions.Add(new NutritionTargetVersion
            {
                Id = Guid.NewGuid(),
                NutritionTargetScheduleId = schedule.Id,
                EffectiveFrom = from,
                EffectiveUntil = until,
                Name = "Ziel",
                Category = NutritionGoalCategory.Custom,
                InputMode = NutritionTargetInputMode.Grams,
                Kilocalories = macros.Kilocalories,
                ProteinGrams = macros.ProteinGrams,
                CarbohydrateGrams = macros.CarbohydrateGrams,
                FatGrams = macros.FatGrams,
                Origin = origin,
                AlgorithmVersion = calculated ? EnergyCalculator.AlgorithmVersion : null,
                Reason = calculated ? "Mifflin-St Jeor" : null,
                Derivation = calculated ? """{"results":{"bmrKcal":1850,"tdeeKcal":2500}}""" : null,
            });
        }

        context.NutritionTargetSchedules.Add(schedule);
        await context.SaveChangesAsync();
    }

    public async Task SeedCheckInAsync(Guid userId, DateOnly date, decimal weightKg, int? steps)
    {
        await using AppDbContext context = Context(userId);
        context.DailyCheckIns.Add(new DailyCheckIn
        {
            Id = Guid.NewGuid(),
            LocalDate = date,
            WeightKg = weightKg,
            Steps = steps,
            CreatedAtUtc = DateTime.UtcNow,
            UpdatedAtUtc = DateTime.UtcNow,
            Version = 1,
        });
        await context.SaveChangesAsync();
    }

    /// <summary>Stored links straight in the database, e.g. to reach the limit without the hourly rate limit.</summary>
    public async Task SeedLinksAsync(Guid userId, int count, DateTime? expiresAtUtc = null)
    {
        await using AppDbContext context = Context(userId);
        DateTime now = DateTime.UtcNow;
        for (int index = 0; index < count; index++)
        {
            context.ShareLinks.Add(new ShareLink
            {
                Id = Guid.NewGuid(),
                TokenHash = ShareLinkRules.HashToken(ShareLinkRules.NewToken()),
                Kind = ShareLinkKind.Day,
                LocalDate = Yesterday,
                Title = $"Tag {index}",
                Snapshot = "{}",
                CreatedAtUtc = now.AddMinutes(-index - 1),
                ExpiresAtUtc = expiresAtUtc,
            });
        }

        await context.SaveChangesAsync();
    }

    public static async Task<HttpResponseMessage> CreateLinkAsync(HttpClient client, object body) =>
        await client.PostAsJsonAsync(LinksPath, body, WebJson);

    /// <summary>Creates a link and returns its id and path; fails the test on any other answer than 201.</summary>
    public static async Task<(Guid Id, string Path)> CreatedLinkAsync(HttpClient client, object body)
    {
        using HttpResponseMessage response = await CreateLinkAsync(client, body);
        string text = await response.Content.ReadAsStringAsync();
        Assert.AreEqual(HttpStatusCode.Created, response.StatusCode, text);
        using JsonDocument json = JsonDocument.Parse(text);
        return (json.RootElement.GetProperty("id").GetGuid(), json.RootElement.GetProperty("path").GetString()!);
    }

    public static async Task<string?> ProblemCodeAsync(HttpResponseMessage response)
    {
        using JsonDocument json = JsonDocument.Parse(await response.Content.ReadAsStringAsync());
        return json.RootElement.TryGetProperty("code", out JsonElement code) ? code.GetString() : null;
    }

    public async Task<JsonDocument> SnapshotAsync(Guid userId, Guid linkId)
    {
        await using AppDbContext context = Context(userId);
        string snapshot = await context.ShareLinks.Where(link => link.Id == linkId).Select(link => link.Snapshot).SingleAsync();
        return JsonDocument.Parse(snapshot);
    }

    public static object WorkoutLink(Guid workoutId, bool notes = false, bool bodyWeight = false, int? expiresInDays = 30, string? displayName = null) => new
    {
        kind = "workout",
        workoutId,
        expiresInDays,
        includeNotes = notes,
        includeBodyWeight = bodyWeight,
        includeMeals = true,
        displayName,
    };

    /// <summary>A workout or day link with the heart rate switch as the app sends it.</summary>
    public static object HeartRateLink(Guid? workoutId, DateOnly? date, bool heartRate) => new
    {
        kind = workoutId is null ? "day" : "workout",
        workoutId,
        localDate = date,
        expiresInDays = 7,
        includeNotes = false,
        includeBodyWeight = false,
        includeMeals = false,
        includeHeartRate = heartRate,
    };

    /// <summary>
    /// A cardio link as the app sends it; body weight and meals are sent on and must be stored off. Without
    /// <paramref name="heartRate" /> the field is missing, as from an older client.
    /// </summary>
    public static object CardioLink(Guid sessionId, bool? heartRate = null, bool notes = false) => heartRate is { } on
        ? new
        {
            kind = "cardio",
            cardioSessionId = sessionId,
            expiresInDays = 7,
            includeNotes = notes,
            includeBodyWeight = true,
            includeMeals = true,
            includeHeartRate = on,
        }
        : new
        {
            kind = "cardio",
            cardioSessionId = sessionId,
            expiresInDays = 7,
            includeNotes = notes,
            includeBodyWeight = true,
            includeMeals = true,
        };

    public static object DayLink(DateOnly date, bool meals = true, bool bodyWeight = false, bool notes = false) => new
    {
        kind = "day",
        localDate = date,
        expiresInDays = 7,
        includeNotes = notes,
        includeBodyWeight = bodyWeight,
        includeMeals = meals,
    };

    /// <summary>
    /// A week (its Monday) or month (its first day); the notes and heart rate switches are sent on and must come back
    /// off.
    /// </summary>
    public static object PeriodLink(string kind, DateOnly date, bool meals = true, bool bodyWeight = false) => new
    {
        kind,
        localDate = date,
        expiresInDays = 7,
        includeNotes = true,
        includeHeartRate = true,
        includeBodyWeight = bodyWeight,
        includeMeals = meals,
    };

    private sealed record FixedUser(Guid Value) : IUserContext
    {
        Guid? IUserContext.UserId => Value;
    }
}
