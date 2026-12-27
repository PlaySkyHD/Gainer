using Gainer.Core.Usage;
using Gainer.Infrastructure.Persistence;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

namespace Gainer.Infrastructure.Usage;

/// <summary>
/// Writes sums about accounts and used functions to the log every 15 minutes, for the dashboard
/// <c>deploy/grafana/gainer-usage.json</c>. The lines carry no account and no entered values; the dashboard parses their
/// wording.
/// </summary>
public sealed partial class UsageReportWorker(
    IServiceScopeFactory scopes,
    UsageCounters counters,
    TimeProvider timeProvider,
    ILogger<UsageReportWorker> logger) : BackgroundService
{
    /// <summary>Lets the API start first; short-lived processes end before the first report.</summary>
    internal static readonly TimeSpan StartDelay = TimeSpan.FromMinutes(1);

    internal static readonly TimeSpan Interval = TimeSpan.FromMinutes(15);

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

    /// <summary>Writes the counts that are still open, so a deployment loses none.</summary>
    public override async Task StopAsync(CancellationToken cancellationToken)
    {
        await base.StopAsync(cancellationToken);
        ReportCounters();
    }

    /// <summary>One report; a database failure is logged and does not lose the counts.</summary>
    public async Task RunOnceAsync(CancellationToken cancellationToken)
    {
        ReportCounters();
        try
        {
            await using AsyncServiceScope scope = scopes.CreateAsyncScope();
            UsageAccounts accounts = await UsageAccounts.ReadAsync(
                scope.ServiceProvider.GetRequiredService<AppDbContext>(), timeProvider.GetUtcNow(), cancellationToken);
            LogAccounts(logger, accounts);
        }
        catch (Exception exception) when (!cancellationToken.IsCancellationRequested)
        {
            LogAccountsFailed(logger, exception);
        }
        catch (OperationCanceledException)
        {
            // The API is stopping; the next start reports again.
        }
    }

    private void ReportCounters()
    {
        foreach (UsageCount count in counters.Take())
        {
            LogCounter(logger, count.Area, count.Name, count.Outcome, count.Count, count.TotalMilliseconds);
        }
    }

    private static void LogAccounts(ILogger logger, UsageAccounts accounts)
    {
        if (!logger.IsEnabled(LogLevel.Information)) return;
        logger.Log(
            LogLevel.Information,
            new EventId(4000, "UsageAccounts"),
            "Usage accounts: total {Total}; new_30d {New30Days}; active_24h {Active24Hours}; active_7d {Active7Days}; " +
            "active_30d {Active30Days}; app_24h {App24Hours}; app_7d {App7Days}; assistant_24h {Assistant24Hours}; " +
            "assistant_7d {Assistant7Days}",
            accounts.Total,
            accounts.New30Days,
            accounts.Active24Hours,
            accounts.Active7Days,
            accounts.Active30Days,
            accounts.App24Hours,
            accounts.App7Days,
            accounts.Assistant24Hours,
            accounts.Assistant7Days);
    }

    [LoggerMessage(
        EventId = 4001,
        Level = LogLevel.Information,
        Message = "Usage counter: {Area} {Name} {Outcome}; count {Count}; total_ms {TotalMilliseconds}")]
    private static partial void LogCounter(
        ILogger logger, string area, string name, string outcome, long count, long totalMilliseconds);

    [LoggerMessage(EventId = 4002, Level = LogLevel.Warning, Message = "Counting accounts for the usage report failed; the next report retries.")]
    private static partial void LogAccountsFailed(ILogger logger, Exception exception);
}
