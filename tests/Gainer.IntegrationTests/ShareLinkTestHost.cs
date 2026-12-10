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

    public static object DayLink(DateOnly date, bool meals = true, bool bodyWeight = false, bool notes = false) => new
    {
        kind = "day",
        localDate = date,
        expiresInDays = 7,
        includeNotes = notes,
        includeBodyWeight = bodyWeight,
        includeMeals = meals,
    };

    /// <summary>A week (its Monday) or month (its first day); the notes switch is sent on and must come back off.</summary>
    public static object PeriodLink(string kind, DateOnly date, bool meals = true, bool bodyWeight = false) => new
    {
        kind,
        localDate = date,
        expiresInDays = 7,
        includeNotes = true,
        includeBodyWeight = bodyWeight,
        includeMeals = meals,
    };

    private sealed record FixedUser(Guid Value) : IUserContext
    {
        Guid? IUserContext.UserId => Value;
    }
}
