using System.Diagnostics;
using System.Net;
using Gainer.Core.Sharing;
using Gainer.ServiceDefaults;
using Microsoft.Extensions.Logging;
using OpenTelemetry;
using OpenTelemetry.Logs;

namespace Gainer.IntegrationTests;

/// <summary>The share token never reaches logs, log scopes, the OpenTelemetry log export or span names and tags.</summary>
[TestClass]
public sealed class SharePageLoggingTests
{
    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task ValidInvalidAndLimitedCallsLogOnlyTheRouteTemplate()
    {
        var messages = new List<string>();
        var exported = new List<string>();
        var spans = new List<string>();
        using var listener = new ActivityListener
        {
            ShouldListenTo = _ => true,
            Sample = static (ref ActivityCreationOptions<ActivityContext> _) => ActivitySamplingResult.AllDataAndRecorded,
            ActivityStopped = activity =>
            {
                lock (spans)
                {
                    spans.Add(activity.DisplayName);
                    spans.AddRange(activity.TagObjects.Select(tag => $"{tag.Key}={tag.Value}"));
                }
            },
        };
        ActivitySource.AddActivityListener(listener);
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(
            TestContext.CancellationToken,
            builder =>
            {
                builder.Configuration["OTEL_SDK_DISABLED"] = "false";
                builder.AddGainerServiceDefaults();
                builder.Logging.AddOpenTelemetry(logging => logging.AddProcessor(new CapturingLogProcessor(exported)));
            },
            new CollectingLoggerProvider(messages));
        (Guid owner, HttpClient client) = await host.SignedInAsync("owner@example.test");
        Guid workout = await host.SeedSimpleWorkoutAsync(owner);
        (_, string path) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.WorkoutLink(workout));
        string validToken = path["/s/".Length..];
        string invalidToken = ShareLinkRules.NewToken();
        using HttpClient anonymous = host.Client();

        using (HttpResponseMessage valid = await anonymous.GetAsync(path, TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, valid.StatusCode);
        }

        HttpStatusCode last = HttpStatusCode.OK;
        for (int call = 0; call < ShareLinkRules.PagePermitsPerMinute && last != HttpStatusCode.TooManyRequests; call++)
        {
            using HttpResponseMessage response = await anonymous.GetAsync("/s/" + invalidToken, TestContext.CancellationToken);
            last = response.StatusCode;
        }

        Assert.AreEqual(HttpStatusCode.TooManyRequests, last);
        await WaitForAsync(() =>
        {
            lock (spans)
            {
                return spans.Contains("url.path=/s/{token}");
            }
        });

        lock (messages)
        {
            Assert.Contains(message => message.Contains("GET /s/{token}", StringComparison.Ordinal), messages);
            AssertNoToken(messages, validToken, invalidToken);
        }

        lock (exported)
        {
            AssertNoToken(exported, validToken, invalidToken);
        }

        lock (spans)
        {
            AssertNoToken(spans, validToken, invalidToken);
        }
    }

    private static void AssertNoToken(IEnumerable<string> values, params string[] tokens)
    {
        foreach (string token in tokens)
        {
            Assert.DoesNotContain(value => value.Contains(token, StringComparison.Ordinal), values, token);
        }
    }

    private async Task WaitForAsync(Func<bool> condition)
    {
        for (int attempt = 0; attempt < 50 && !condition(); attempt++)
        {
            await Task.Delay(100, TestContext.CancellationToken);
        }

        Assert.IsTrue(condition());
    }

    private sealed class CollectingLoggerProvider(List<string> messages) : ILoggerProvider
    {
        public ILogger CreateLogger(string categoryName) => new CollectingLogger(messages);

        public void Dispose()
        {
        }
    }

    private sealed class CollectingLogger(List<string> messages) : ILogger
    {
        public IDisposable BeginScope<TState>(TState state)
            where TState : notnull
        {
            Add(Describe(state));
            return NoScope.Instance;
        }

        public bool IsEnabled(LogLevel logLevel) => true;

        public void Log<TState>(
            LogLevel logLevel,
            EventId eventId,
            TState state,
            Exception? exception,
            Func<TState, Exception?, string> formatter)
        {
            Add(formatter(state, exception));
            Add(Describe(state));
            if (exception is not null)
            {
                Add(exception.ToString());
            }
        }

        private void Add(string value)
        {
            lock (messages)
            {
                messages.Add(value);
            }
        }

        private static string Describe<TState>(TState state) =>
            state is IEnumerable<KeyValuePair<string, object?>> values
                ? string.Join(" ", values.Select(value => $"{value.Key}={value.Value}"))
                : state?.ToString() ?? string.Empty;
    }

    private sealed class NoScope : IDisposable
    {
        public static NoScope Instance { get; } = new();

        public void Dispose()
        {
        }
    }

    private sealed class CapturingLogProcessor(List<string> records) : BaseProcessor<LogRecord>
    {
        public override void OnEnd(LogRecord data)
        {
            lock (records)
            {
                records.Add(data.FormattedMessage ?? string.Empty);
                foreach (KeyValuePair<string, object?> attribute in data.Attributes ?? [])
                {
                    records.Add($"{attribute.Key}={attribute.Value}");
                }

                data.ForEachScope(
                    static (scope, state) =>
                    {
                        state.Add(scope.Scope?.ToString() ?? string.Empty);
                        foreach (KeyValuePair<string, object?> item in scope)
                        {
                            state.Add($"{item.Key}={item.Value}");
                        }
                    },
                    records);
            }
        }
    }
}
