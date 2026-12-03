using System.Collections.Concurrent;
using System.Globalization;
using System.Text.Json;
using System.Text.RegularExpressions;
using Gainer.Api.Mcp;
using Gainer.Contracts.Sync;
using Gainer.Core.BodyTracking;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using ModelContextProtocol.Client;

namespace Gainer.IntegrationTests;

/// <summary>
/// get_body_goals, get_overview and the result of set_body_goal report how far the active body goal is, as of today and
/// computed like the app (contracts/fixtures/body-goal-progress.json), from the signed-in user's own goal and check-ins
/// only.
/// </summary>
public sealed partial class ConnectorFlowTests
{
    private const string ProgressProperty = "progress";
    private const string BodyGoalsTool = "get_body_goals";
    private const string OverviewTool = "get_overview";
    private const string SetBodyGoalTool = "set_body_goal";

    private static readonly string[] ProgressFields =
    [
        "status", "currentWeightKg", "currentDate", "remainingKg", "offsetFromTargetKg", "achievedPercent",
        "trendKgPerWeek", "requiredKgPerWeek", "weighInDays",
    ];

    // Fixture cases cutOnTrack and maintainDrifting, moved to today: every figure depends only on day differences.
    private static readonly decimal[] CutOnTrackWeights = [83.6m, 83.4m, 83.3m, 83.1m, 82.9m, 82.8m, 82.6m, 82.4m];
    private static readonly decimal[] MaintainDriftingWeights = [82.0m, 82.2m, 82.4m, 82.6m, 82.8m, 83.0m, 83.2m, 83.4m];

    [TestMethod]
    public async Task AssistantReadsTheGoalProgressOfItsOwnerOnlyAsOfToday()
    {
        await using WebApplication app = await CreateApplicationAsync();
        var logs = new ProgressLogCollector();
        app.Services.GetRequiredService<ILoggerFactory>().AddProvider(logs);
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        Guid withoutGoal = await CreateUserAsync(app, "nogoal@example.test");
        await SeedProgressGoalAsync(owner, BodyGoalKind.Cut, (84m, 78m), (Today.AddDays(-63), Today.AddDays(60)));
        await SeedProgressGoalAsync(other, BodyGoalKind.Maintain, (82m, 82m), (Today.AddDays(-93), null));
        // Both users weigh in on the same days, so a foreign check-in would change the owner's highest weight per day.
        for (int index = 0; index < CutOnTrackWeights.Length; index++)
        {
            DateOnly day = Today.AddDays(-28 + (4 * index));
            await SeedCheckInAsync(owner, day, CutOnTrackWeights[index]);
            await SeedCheckInAsync(other, day, MaintainDriftingWeights[index]);
        }

        await SeedCheckInAsync(withoutGoal, Today, 70m);
        string ownerProgress = $"OnTrack 82.4 {Iso(Today)} 4.4 null 26 -0.29 -0.51 8";
        string otherProgress = $"WrongDirection 83.4 {Iso(Today)} null 1.4 null 0.35 null 8";

        await using (McpClient mcp = await ConnectAsUserAsync(app, "owner@example.test"))
        {
            Assert.AreEqual(ownerProgress, await BodyGoalsProgressAsync(mcp));
            Assert.AreEqual(ownerProgress, await OverviewProgressAsync(mcp, new() { ["days"] = 30 }));
            // An earlier period does not move the progress: it is always as of today.
            Assert.AreEqual(ownerProgress, await OverviewProgressAsync(mcp, new() { ["days"] = 7, ["endDaysAgo"] = 20 }));
            await AssertMatchesOutputSchemaAsync(mcp, BodyGoalsTool, []);
            await AssertMatchesOutputSchemaAsync(mcp, OverviewTool, new() { ["days"] = 30 });
        }

        await using (McpClient mcp = await ConnectAsUserAsync(app, "other@example.test"))
        {
            Assert.AreEqual(otherProgress, await BodyGoalsProgressAsync(mcp));
            Assert.AreEqual(otherProgress, await OverviewProgressAsync(mcp, new() { ["days"] = 30 }));
        }

        await using (McpClient mcp = await ConnectAsUserAsync(app, "nogoal@example.test"))
        {
            using JsonDocument goals = await JsonAsync(mcp, BodyGoalsTool, []);
            Assert.AreEqual(JsonValueKind.Null, goals.RootElement.GetProperty("active").ValueKind);
            Assert.AreEqual(JsonValueKind.Null, goals.RootElement.GetProperty(ProgressProperty).ValueKind);
            using JsonDocument overview = await JsonAsync(mcp, OverviewTool, new() { ["days"] = 30 });
            Assert.AreEqual(JsonValueKind.Null, overview.RootElement.GetProperty("goal").ValueKind);
            await AssertMatchesOutputSchemaAsync(mcp, BodyGoalsTool, []);
        }

        // No weight, rate or verdict reaches the logs; the collector does see the requests.
        Assert.IsNotEmpty(logs.Messages);
        string[] leaked = logs.Messages.Where(message => FitnessValuePattern().IsMatch(message)).ToArray();
        Assert.IsEmpty(leaked, string.Join("\n", leaked));
    }

    [TestMethod]
    public async Task SetBodyGoalReturnsTheProgressOfTheSavedGoalAsOfToday()
    {
        await using WebApplication app = await CreateApplicationAsync();
        var logs = new ProgressLogCollector();
        app.Services.GetRequiredService<ILoggerFactory>().AddProvider(logs);
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        await SeedProgressGoalAsync(other, BodyGoalKind.Maintain, (82m, 82m), (Today.AddDays(-93), null));
        // Both users weigh in on the same days, so a foreign check-in would change the owner's highest weight per day.
        for (int index = 0; index < CutOnTrackWeights.Length; index++)
        {
            DateOnly day = Today.AddDays(-28 + (4 * index));
            await SeedCheckInAsync(owner, day, CutOnTrackWeights[index]);
            await SeedCheckInAsync(other, day, MaintainDriftingWeights[index]);
        }

        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        // Without an active goal the call saves at once. The cut started 28 days ago, so all eight weigh-ins count.
        using (JsonDocument saved = await CallMatchingOutputSchemaAsync(mcp, SetBodyGoalTool, new()
        {
            ["kind"] = "Cut",
            ["targetWeightKg"] = 78m,
            ["startWeightKg"] = 84m,
            ["startDate"] = Iso(Today.AddDays(-28)),
            ["targetDate"] = Iso(Today.AddDays(60)),
        }))
        {
            string progress = SavedGoalProgress(saved);
            Assert.AreEqual($"OnTrack 82.4 {Iso(Today)} 4.4 null 26 -0.29 -0.51 8", progress);
            Assert.AreEqual(progress, await BodyGoalsProgressAsync(mcp));
        }

        // The confirmed replacement reports the new goal: maintain from today, one weigh-in day, so no trend yet.
        Dictionary<string, object?> maintain = new() { ["kind"] = "Maintain", ["targetWeightKg"] = 82m };
        string token = await ConfirmationTokenAsync(mcp, SetBodyGoalTool, maintain);
        using (JsonDocument saved = await CallMatchingOutputSchemaAsync(
            mcp, SetBodyGoalTool, new(maintain) { ["confirmationToken"] = token }))
        {
            string progress = SavedGoalProgress(saved);
            Assert.AreEqual($"InsufficientData 82.4 {Iso(Today)} null 0.4 null null null 1", progress);
            Assert.AreEqual(progress, await BodyGoalsProgressAsync(mcp));
        }

        // The other user's goal stays; no weight, rate or verdict reaches the logs.
        await using AppDbContext otherContext = PostgreSqlTestFixture.CreateContext(connectionString, other);
        Assert.AreEqual(Today.AddDays(-93), (await otherContext.BodyGoals.SingleAsync(TestContext.CancellationToken)).StartDate);
        Assert.IsNotEmpty(logs.Messages);
        string[] leaked = logs.Messages.Where(message => FitnessValuePattern().IsMatch(message)).ToArray();
        Assert.IsEmpty(leaked, string.Join("\n", leaked));
    }

    [TestMethod]
    public async Task SetBodyGoalStaysDoneWhenTheProgressOfTheSavedGoalCannotBeRead()
    {
        // The progress is read after the commit; a failure there, such as a lost connection, must not turn the saved
        // goal into a tool error.
        await using WebApplication app = await CreateApplicationAsync(services => services.AddScoped(provider =>
            new BodyGoalProgressReader(new FailingBodyTracking(), provider.GetRequiredService<TimeProvider>())));
        var logs = new ProgressLogCollector();
        app.Services.GetRequiredService<ILoggerFactory>().AddProvider(logs);
        Guid owner = await CreateUserAsync(app, "owner@example.test");

        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        using (JsonDocument saved = await CallMatchingOutputSchemaAsync(mcp, SetBodyGoalTool, new()
        {
            ["kind"] = "Cut",
            ["targetWeightKg"] = 78m,
            ["startWeightKg"] = 84m,
        }))
        {
            Assert.AreEqual("Done", saved.RootElement.GetProperty("status").GetString(), saved.RootElement.GetRawText());
            JsonElement result = saved.RootElement.GetProperty("result");
            Assert.AreEqual("Cut", result.GetProperty("kind").GetString());
            Assert.AreEqual(JsonValueKind.Null, result.GetProperty(ProgressProperty).ValueKind);
        }

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        BodyGoal goal = await context.BodyGoals.SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(BodyGoalKind.Cut, goal.Kind);
        Assert.AreEqual(78m, goal.TargetWeightKg);
        // Only the type of the failure reaches the logs: its message names a weight.
        Assert.Contains(
            message => message.Contains("ExceptionType=InvalidOperationException", StringComparison.Ordinal),
            logs.Messages,
            string.Join("\n", logs.Messages));
        string[] leaked = logs.Messages.Where(message => FitnessValuePattern().IsMatch(message)).ToArray();
        Assert.IsEmpty(leaked, string.Join("\n", leaked));
    }

    private static string SavedGoalProgress(JsonDocument saved)
    {
        Assert.AreEqual("Done", saved.RootElement.GetProperty("status").GetString(), saved.RootElement.GetRawText());
        return ProgressSummary(saved.RootElement.GetProperty("result").GetProperty(ProgressProperty));
    }

    private async Task<string> BodyGoalsProgressAsync(McpClient mcp)
    {
        using JsonDocument goals = await JsonAsync(mcp, BodyGoalsTool, []);
        return ProgressSummary(goals.RootElement.GetProperty(ProgressProperty));
    }

    private async Task<string> OverviewProgressAsync(McpClient mcp, Dictionary<string, object?> arguments)
    {
        using JsonDocument overview = await JsonAsync(mcp, OverviewTool, arguments);
        return ProgressSummary(overview.RootElement.GetProperty("goal").GetProperty(ProgressProperty));
    }

    /// <summary>The progress fields in a fixed order; numbers without trailing zeros, empty values as null.</summary>
    private static string ProgressSummary(JsonElement progress) => string.Join(' ', ProgressFields.Select(name =>
    {
        JsonElement value = progress.GetProperty(name);
        return value.ValueKind switch
        {
            JsonValueKind.Null => "null",
            JsonValueKind.Number => value.GetDecimal().ToString("G29", CultureInfo.InvariantCulture),
            _ => value.GetString(),
        };
    }));

    private async Task<McpClient> ConnectAsUserAsync(WebApplication app, string email)
    {
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync(email, Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);
        return await ConnectMcpAsync(app, tokens.AccessToken);
    }

    private async Task SeedProgressGoalAsync(
        Guid userId, BodyGoalKind kind, (decimal Start, decimal Target) weights, (DateOnly Start, DateOnly? Target) dates)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.BodyGoals.Add(new BodyGoal
        {
            Id = Guid.NewGuid(),
            Kind = kind,
            StartWeightKg = weights.Start,
            TargetWeightKg = weights.Target,
            StartDate = dates.Start,
            TargetDate = dates.Target,
            CreatedAtUtc = DateTime.UtcNow,
            Version = 1,
        });
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    /// <summary>A seeded weight (82.4 or 83.4 kg) as a whole number, or a progress field or verdict by name.</summary>
    [GeneratedRegex(@"(?<![\d.,])8[23][.,]4(?!\d)|remainingKg|achievedPercent|trendKgPerWeek|OnTrack|WrongDirection")]
    private static partial Regex FitnessValuePattern();

    /// <summary>Body queries that fail like a lost connection, with a message that names a weight of the user.</summary>
    private sealed class FailingBodyTracking : IBodyTrackingQueries
    {
        public Task<BodyGoalSnapshot?> GetActiveGoalAsync(CancellationToken cancellationToken = default) =>
            throw Failure();

        public Task<IReadOnlyList<BodyGoalSnapshot>> GetGoalHistoryAsync(CancellationToken cancellationToken = default) =>
            throw Failure();

        public Task<IReadOnlyList<DailyCheckInSnapshot>> GetCheckInsAsync(
            int offset, int limit, CancellationToken cancellationToken = default) => throw Failure();

        public Task<DailyCheckInSnapshot?> GetLatestCheckInAsync(
            DateOnly through, CancellationToken cancellationToken = default) => throw Failure();

        public Task<IReadOnlyList<DailyCheckInSnapshot>> GetCheckInsBetweenAsync(
            DateOnly from, DateOnly through, CancellationToken cancellationToken = default) => throw Failure();

        private static InvalidOperationException Failure() => new("The check-in with 82.4 kg could not be read.");
    }

    /// <summary>Collects every log message with its structured values and scopes, at the levels the host enables.</summary>
    private sealed class ProgressLogCollector : ILoggerProvider
    {
        private readonly ConcurrentQueue<string> messages = new();

        public IReadOnlyCollection<string> Messages => messages;

        public ILogger CreateLogger(string categoryName) => new QueueLogger(messages);

        public void Dispose()
        {
            // Nothing to release: the messages stay readable after the host stops.
        }

        private sealed class QueueLogger(ConcurrentQueue<string> messages) : ILogger
        {
            public IDisposable? BeginScope<TState>(TState state)
                where TState : notnull
            {
                messages.Enqueue(Describe(state));
                return null;
            }

            public bool IsEnabled(LogLevel logLevel) => true;

            public void Log<TState>(
                LogLevel logLevel,
                EventId eventId,
                TState state,
                Exception? exception,
                Func<TState, Exception?, string> formatter) =>
                messages.Enqueue($"{formatter(state, exception)} {Describe(state)} {exception}");

            private static string Describe<TState>(TState state) =>
                state is IEnumerable<KeyValuePair<string, object?>> values
                    ? string.Join(" ", values.Select(value => $"{value.Key}={value.Value}"))
                    : state?.ToString() ?? string.Empty;
        }
    }
}
