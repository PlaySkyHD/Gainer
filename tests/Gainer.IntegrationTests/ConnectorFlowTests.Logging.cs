using Gainer.Core.Nutrition;
using Microsoft.AspNetCore.Builder;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>What a client sends stays out of the log; an unexpected failure of a tool does not.</summary>
public sealed partial class ConnectorFlowTests
{
    private readonly List<string> logLines = [];

    [TestMethod]
    public async Task TextSentByAClientStaysOutOfTheLog()
    {
        const string sent = "client-text-4711";
        const string rejection = "The workout was not found.";
        await using WebApplication app = await CreateLoggedApplicationAsync(_ => { });
        await using McpClient mcp = await ConnectOwnerAsync(app);

        await Assert.ThrowsAsync<Exception>(() => CallAsync(mcp, sent, []));
        await Assert.ThrowsAsync<Exception>(async () =>
            await mcp.ReadResourceAsync($"skill://{sent}/SKILL.md", cancellationToken: TestContext.CancellationToken));
        await Assert.ThrowsAsync<Exception>(async () =>
            await mcp.SendRequestAsync(new JsonRpcRequest { Method = sent }, TestContext.CancellationToken));
        CallToolResult rejected = await CallAsync(mcp, "get_workout", new() { ["workoutId"] = Guid.NewGuid() });
        Assert.IsTrue(rejected.IsError);
        Assert.Contains(rejection, Text(rejected));

        string[] lines = LogLines();
        Assert.Contains(line => line.Contains("/api/v1/mcp", StringComparison.Ordinal), lines, "Requests are still logged.");
        Assert.DoesNotContain(line => line.Contains(sent, StringComparison.Ordinal), lines);
        Assert.DoesNotContain(line => line.Contains(rejection, StringComparison.Ordinal), lines);
    }

    [TestMethod]
    public async Task UnexpectedToolFailureIsLoggedOnceWithItsException()
    {
        await using WebApplication app = await CreateLoggedApplicationAsync(services =>
            services.AddScoped<IWaterIntakeQueries, BrokenWater>());
        await using McpClient mcp = await ConnectOwnerAsync(app);

        CallToolResult failed = await CallAsync(mcp, "get_water", []);

        Assert.IsTrue(failed.IsError);
        Assert.DoesNotContain(BrokenWater.Failure, Text(failed));
        string line = LogLines().Single(item => item.Contains(BrokenWater.Failure, StringComparison.Ordinal));
        Assert.StartsWith("Error MCP tool get_water failed", line);
    }

    private Task<WebApplication> CreateLoggedApplicationAsync(Action<IServiceCollection> configure) =>
        CreateApplicationAsync(services =>
        {
            services.AddSingleton<ILoggerProvider>(new LineLoggerProvider(logLines));
            configure(services);
        });

    private async Task<McpClient> ConnectOwnerAsync(WebApplication app)
    {
        await CreateUserAsync(app, "owner@example.test");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);
        return await ConnectMcpAsync(app, tokens.AccessToken);
    }

    private string[] LogLines()
    {
        lock (logLines)
        {
            return [.. logLines];
        }
    }

    private sealed class BrokenWater : IWaterIntakeQueries
    {
        public const string Failure = "water store is broken";

        public Task<IReadOnlyList<WaterIntakeDaySnapshot>> GetDaysAsync(
            DateOnly from, DateOnly through, CancellationToken cancellationToken = default) =>
            throw new InvalidOperationException(Failure);
    }

    private sealed class LineLoggerProvider(List<string> lines) : ILoggerProvider, ILogger
    {
        public ILogger CreateLogger(string categoryName) => this;

        public IDisposable? BeginScope<TState>(TState state)
            where TState : notnull => null;

        public bool IsEnabled(LogLevel logLevel) => true;

        public void Log<TState>(
            LogLevel logLevel, EventId eventId, TState state, Exception? exception, Func<TState, Exception?, string> formatter)
        {
            lock (lines)
            {
                lines.Add($"{logLevel} {formatter(state, exception)} {exception}");
            }
        }

        public void Dispose()
        {
        }
    }
}
