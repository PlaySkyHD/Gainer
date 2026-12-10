using Gainer.Core.Sharing;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

namespace Gainer.Infrastructure.Sharing;

/// <summary>Deletes expired share links of all accounts every hour, so none outlives its expiry by more than an hour.</summary>
public sealed partial class ShareLinkCleanupWorker(
    IServiceScopeFactory scopes,
    TimeProvider timeProvider,
    ILogger<ShareLinkCleanupWorker> logger) : BackgroundService
{
    /// <summary>Lets the API start and migrate first; tests and short-lived processes end before the first pass.</summary>
    internal static readonly TimeSpan StartDelay = TimeSpan.FromMinutes(5);

    internal static readonly TimeSpan Interval = TimeSpan.FromHours(1);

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
            await scope.ServiceProvider.GetRequiredService<IShareLinkRetention>().RemoveExpiredAsync(cancellationToken);
        }
        catch (Exception exception) when (exception is not OperationCanceledException)
        {
            LogCleanupFailed(logger, exception);
        }
    }

    [LoggerMessage(Level = LogLevel.Warning, Message = "Removing expired share links failed; the next pass retries.")]
    private static partial void LogCleanupFailed(ILogger logger, Exception exception);
}
