using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Access;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Gainer.Core.Usage;
using Gainer.Infrastructure.Persistence;
using Gainer.Infrastructure.Usage;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;

namespace Gainer.IntegrationTests;

/// <summary>The sums for the usage dashboard: right numbers, no account, nothing lost.</summary>
[TestClass]
public sealed class UsageReportTests
{
    private static readonly DateTimeOffset Now = new(2026, 12, 27, 12, 0, 0, TimeSpan.Zero);
    private static readonly string[] ExpectedWithoutDatabase =
    [
        "Information Usage counter: mcp get_overview ok; count 2; total_ms 50",
        "Warning Counting accounts for the usage report failed; the next report retries.",
        "Warning Counting accounts for the usage report failed; the next report retries.",
    ];
    private readonly UsageCounters counters = new();
    private readonly LineLogger log = new();

    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task ReportCountsEnabledAccountsOncePerWindow()
    {
        string connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        TimeSpan tick = TimeSpan.FromSeconds(1);
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString))
        {
            // Two app sessions and the assistant on the same day are one active account.
            AddAccount(context, "today", isActive: true, joined: Now.AddDays(-30),
                (DeviceSessionKind.App, Now), (DeviceSessionKind.App, Now.AddDays(-1)), (DeviceSessionKind.Connector, Now.AddDays(-1)));
            AddAccount(context, "week", isActive: true, joined: Now.AddDays(-30) - tick,
                (DeviceSessionKind.App, Now.AddDays(-1) - tick), (DeviceSessionKind.Connector, Now.AddDays(-7)));
            AddAccount(context, "month", isActive: true, joined: null, (DeviceSessionKind.App, Now.AddDays(-7) - tick));
            AddAccount(context, "away", isActive: true, joined: null, (DeviceSessionKind.App, Now.AddDays(-30) - tick));
            AddAccount(context, "blocked", isActive: false, joined: Now, (DeviceSessionKind.App, Now));
            // An admin can enable an account whose invitation is still open.
            AddAccount(context, "invited", isActive: true, joined: null).EmailConfirmed = false;
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using ServiceProvider services = new ServiceCollection()
            .AddScoped(_ => PostgreSqlTestFixture.CreateContext(connectionString))
            .BuildServiceProvider();
        using UsageReportWorker worker = Worker(services);
        await worker.RunOnceAsync(TestContext.CancellationToken);

        Assert.AreSequenceEqual(
            new[]
            {
                "Information Usage accounts: total 4; new_30d 1; active_24h 1; active_7d 2; active_30d 3; " +
                "app_24h 1; app_7d 2; assistant_24h 1; assistant_7d 2",
            },
            log.Lines);
    }

    [TestMethod]
    public async Task CountersAreWrittenOnceEvenWhenTheDatabaseFails()
    {
        counters.Add(UsageCounters.AssistantArea, "get_overview", UsageCounters.Ok, TimeSpan.FromMilliseconds(20));
        counters.Add(UsageCounters.AssistantArea, "get_overview", UsageCounters.Ok, TimeSpan.FromMilliseconds(30));
        await using ServiceProvider withoutDatabase = new ServiceCollection().BuildServiceProvider();
        using UsageReportWorker worker = Worker(withoutDatabase);

        await worker.RunOnceAsync(TestContext.CancellationToken);
        await worker.RunOnceAsync(TestContext.CancellationToken);

        Assert.AreSequenceEqual(ExpectedWithoutDatabase, log.Lines);
    }

    [TestMethod]
    public async Task StoppingWritesOpenCounters()
    {
        await using ServiceProvider services = new ServiceCollection().BuildServiceProvider();
        using UsageReportWorker worker = Worker(services);
        await worker.StartAsync(TestContext.CancellationToken);
        counters.Add(UsageCounters.StravaArea, UsageCounters.StravaExport, UsageCounters.Failed);

        await worker.StopAsync(TestContext.CancellationToken);

        Assert.AreEqual("Information Usage counter: strava export failed; count 1; total_ms 0", log.Lines.Single());
    }

    /// <summary>A name the executor does not know would let a typo in the list hide rejected mutations.</summary>
    [TestMethod]
    public async Task EveryListedSyncOperationIsExecutable()
    {
        string connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();
        var user = new NoUser();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, user);
        var executor = new SyncMutationExecutor(context, user, TimeProvider.System);
        foreach (string operation in SyncOperations.All)
        {
            var content = new CanonicalMutationContent(
                SyncProtocol.CurrentVersion, Guid.NewGuid(), 1, operation, [], null, JsonSerializer.SerializeToElement<object?>(null));
            SyncMutationValidationException rejected = await Assert.ThrowsExactlyAsync<SyncMutationValidationException>(
                () => executor.ExecuteAsync(Guid.NewGuid(), content, TestContext.CancellationToken), operation);
            Assert.AreNotEqual("unsupported_operation", rejected.Code, operation);
        }
    }

    private UsageReportWorker Worker(ServiceProvider services) =>
        new(services.GetRequiredService<IServiceScopeFactory>(), counters, new FixedTime(), log);

    private static AppUser AddAccount(
        AppDbContext context,
        string name,
        bool isActive,
        DateTimeOffset? joined,
        params (DeviceSessionKind Kind, DateTimeOffset LastUsedAt)[] sessions)
    {
        var user = new AppUser
        {
            Id = Guid.NewGuid(),
            UserName = name,
            NormalizedUserName = name,
            IsActive = isActive,
            EmailConfirmed = true,
        };
        context.Users.Add(user);
        if (joined is not null)
        {
            context.AccountInvitations.Add(new AccountInvitation
            {
                Id = Guid.NewGuid(),
                UserId = user.Id,
                TokenHash = Hash(),
                CreatedAt = joined.Value.AddDays(-1),
                ExpiresAt = joined.Value.AddDays(1),
                UsedAt = joined,
                Version = 1,
            });
        }

        foreach ((DeviceSessionKind kind, DateTimeOffset lastUsedAt) in sessions)
        {
            context.DeviceSessions.Add(new DeviceSession
            {
                Id = Guid.NewGuid(),
                UserId = user.Id,
                DeviceName = "Gerät",
                Kind = kind,
                ConnectorClientHash = kind == DeviceSessionKind.Connector ? Hash() : null,
                RefreshTokenHash = Hash(),
                CreatedAt = lastUsedAt,
                LastUsedAt = lastUsedAt,
                ExpiresAt = lastUsedAt.AddDays(60),
                Version = 1,
            });
        }

        return user;
    }

    private static byte[] Hash() => [.. Guid.NewGuid().ToByteArray(), .. Guid.NewGuid().ToByteArray()];

    private sealed class NoUser : IUserContext
    {
        public Guid? UserId { get; } = Guid.NewGuid();
    }

    private sealed class FixedTime : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => Now;
    }

    private sealed class LineLogger : ILogger<UsageReportWorker>
    {
        public List<string> Lines { get; } = [];

        public IDisposable? BeginScope<TState>(TState state)
            where TState : notnull => null;

        public bool IsEnabled(LogLevel logLevel) => true;

        public void Log<TState>(
            LogLevel logLevel,
            EventId eventId,
            TState state,
            Exception? exception,
            Func<TState, Exception?, string> formatter) => Lines.Add($"{logLevel} {formatter(state, exception)}");
    }
}
