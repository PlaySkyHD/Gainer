using Gainer.Core.Access;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

namespace Gainer.Infrastructure.Persistence;

/// <summary>
/// Removes deletion markers and revoked sessions once their signal period has passed, daily, so they never outlive
/// <see cref="AccountSignalPolicy.Retention"/> by more than a day, even when no admin deactivates or deletes anything.
/// </summary>
public sealed partial class AccountSignalCleanupWorker(
    IServiceScopeFactory scopes,
    TimeProvider timeProvider,
    ILogger<AccountSignalCleanupWorker> logger) : BackgroundService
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
            await scope.ServiceProvider.GetRequiredService<IDeviceSessionService>()
                .RemoveExpiredSignalsAsync(cancellationToken);
        }
        catch (Exception exception) when (exception is not OperationCanceledException)
        {
            LogCleanupFailed(logger, exception);
        }
    }

    [LoggerMessage(Level = LogLevel.Warning, Message = "Removing expired account signals failed; the next pass retries.")]
    private static partial void LogCleanupFailed(ILogger logger, Exception exception);
}
