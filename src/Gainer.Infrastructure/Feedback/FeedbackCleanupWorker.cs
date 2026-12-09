using Gainer.Core.Feedback;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

namespace Gainer.Infrastructure.Feedback;

/// <summary>
/// Deletes feedback whose retention ended, daily, so it never outlives <see cref="FeedbackRules.FinishedRetention" /> or
/// <see cref="FeedbackRules.OpenRetention" /> by more than a day.
/// </summary>
public sealed partial class FeedbackCleanupWorker(
    IServiceScopeFactory scopes,
    TimeProvider timeProvider,
    ILogger<FeedbackCleanupWorker> logger) : BackgroundService
{
    /// <summary>Lets the API start and migrate first; tests and short-lived processes end before the first pass.</summary>
    internal static readonly TimeSpan StartDelay = TimeSpan.FromMinutes(5);

    internal static readonly TimeSpan Interval = TimeSpan.FromDays(1);

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        TimeSpan delay = StartDelay;
        while (!stoppingToken.IsCancellationRequested)
        {
            await Task.Delay(delay, timeProvider, stoppingToken).ConfigureAwait(ConfigureAwaitOptions.SuppressThrowing);
            if (stoppingToken.IsCancellationRequested)
            {
                return;
            }

            await RunOnceAsync(stoppingToken);
            delay = Interval;
        }
    }

    /// <summary>One cleanup pass; a failure is logged and retried with the next pass.</summary>
    public async Task RunOnceAsync(CancellationToken cancellationToken)
    {
        try
        {
            await using AsyncServiceScope scope = scopes.CreateAsyncScope();
            await scope.ServiceProvider.GetRequiredService<IFeedbackRetention>().RemoveExpiredAsync(cancellationToken);
        }
        catch (Exception exception) when (exception is not OperationCanceledException)
        {
            LogCleanupFailed(logger, exception);
        }
    }

    [LoggerMessage(Level = LogLevel.Warning, Message = "Removing expired feedback failed; the next pass retries.")]
    private static partial void LogCleanupFailed(ILogger logger, Exception exception);
}
