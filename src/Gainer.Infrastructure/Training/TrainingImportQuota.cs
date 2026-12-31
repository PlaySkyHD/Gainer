using Gainer.Core.Training;
using Gainer.Infrastructure.Ai;
using Microsoft.Extensions.Options;

namespace Gainer.Infrastructure.Training;

public sealed class TrainingImportOptions
{
    public const string SectionName = "TrainingImport";
    public int DailyRequestsPerUser { get; set; } = 3;
    public int MaximumConcurrentRequests { get; set; } = 1;
}

public interface ITrainingImportQuota
{
    ValueTask<IAsyncDisposable> AcquireAsync(Guid userId, CancellationToken cancellationToken = default);

    /// <summary>Imports the user can still start today.</summary>
    int Remaining(Guid userId);
}

public sealed class TrainingImportQuota(IOptions<TrainingImportOptions> options, TimeProvider timeProvider)
    : ITrainingImportQuota, IDisposable
{
    private readonly DailyRequestQuota quota = new(
        Validate(options.Value).DailyRequestsPerUser,
        options.Value.MaximumConcurrentRequests,
        timeProvider);

    public ValueTask<IAsyncDisposable> AcquireAsync(Guid userId, CancellationToken cancellationToken = default) =>
        quota.AcquireAsync(
            userId,
            () => new TrainingImportException("daily_budget_exhausted", "The daily budget for screenshot imports is exhausted.", 429),
            cancellationToken);

    public int Remaining(Guid userId) => quota.Remaining(userId);

    public void Dispose() => quota.Dispose();

    private static TrainingImportOptions Validate(TrainingImportOptions value)
    {
        if (value.DailyRequestsPerUser is < 1 or > 1_000)
            throw new InvalidOperationException("TrainingImport daily request limit is invalid.");
        if (value.MaximumConcurrentRequests is < 1 or > 32)
            throw new InvalidOperationException("TrainingImport concurrency limit is invalid.");
        return value;
    }
}
