using Gainer.Infrastructure.HealthChecks;
using Gainer.Infrastructure.Nutrition;
using Gainer.Infrastructure.Training;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Diagnostics.HealthChecks;
using Microsoft.Extensions.Options;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class AiQuotaConfigurationTests
{
    private const string ReadinessTag = "ready";
    private const string AiQuotaCheck = "ai-quota-configuration";
    private const string MealEstimationCheck = "meal-estimation-configuration";

    [TestMethod]
    [DataRow("TrainingImport", "DailyRequestsPerUser", "0")]
    [DataRow("TrainingImport", "DailyRequestsPerUser", "1001")]
    [DataRow("TrainingImport", "MaximumConcurrentRequests", "0")]
    [DataRow("TrainingImport", "MaximumConcurrentRequests", "33")]
    [DataRow("MuscleSuggestion", "DailyRequestsPerUser", "0")]
    [DataRow("MuscleSuggestion", "DailyRequestsPerUser", "1001")]
    [DataRow("MuscleSuggestion", "MaximumConcurrentRequests", "0")]
    [DataRow("MuscleSuggestion", "MaximumConcurrentRequests", "33")]
    public async Task LimitOutsideTheRangeIsNotReadyAndNamesTheSection(string section, string option, string value)
    {
        HealthReportEntry entry = await CheckAsync(AiQuotaCheck, ($"{section}:{option}", value));

        Assert.AreEqual(HealthStatus.Unhealthy, entry.Status);
        Assert.IsNotNull(entry.Description);
        Assert.Contains(section, entry.Description);
        Assert.DoesNotContain(value, entry.Description);
    }

    [TestMethod]
    public async Task UnreadableLimitIsNotReady()
    {
        HealthReportEntry entry = await CheckAsync(AiQuotaCheck, ("TrainingImport:DailyRequestsPerUser", "abc"));

        Assert.AreEqual(HealthStatus.Unhealthy, entry.Status);
    }

    [TestMethod]
    public async Task DefaultsAreReady()
    {
        HealthReportEntry entry = await CheckAsync(AiQuotaCheck);

        Assert.AreEqual(HealthStatus.Healthy, entry.Status);
    }

    [TestMethod]
    [DataRow("1", "1")]
    [DataRow("1000", "32")]
    public async Task BoundaryValuesAreReady(string daily, string concurrent)
    {
        HealthReportEntry entry = await CheckAsync(
            AiQuotaCheck,
            ("TrainingImport:DailyRequestsPerUser", daily),
            ("TrainingImport:MaximumConcurrentRequests", concurrent),
            ("MuscleSuggestion:DailyRequestsPerUser", daily),
            ("MuscleSuggestion:MaximumConcurrentRequests", concurrent));

        Assert.AreEqual(HealthStatus.Healthy, entry.Status);
    }

    [TestMethod]
    [DataRow("1000", "32", HealthStatus.Healthy)]
    [DataRow("1001", "32", HealthStatus.Unhealthy)]
    [DataRow("1000", "33", HealthStatus.Unhealthy)]
    public async Task MealEstimationCheckUsesTheSameLimits(string daily, string concurrent, HealthStatus expected)
    {
        HealthReportEntry entry = await CheckAsync(
            MealEstimationCheck,
            ("OpenAI:ApiKey", "test-key"),
            ("MealEstimation:DailyRequestsPerUser", daily),
            ("MealEstimation:MaximumConcurrentRequests", concurrent));

        Assert.AreEqual(expected, entry.Status);
    }

    [TestMethod]
    [DataRow(0, 1)]
    [DataRow(1_001, 1)]
    [DataRow(1, 0)]
    [DataRow(1, 33)]
    public void QuotasRejectInvalidLimits(int daily, int concurrent)
    {
        Assert.ThrowsExactly<InvalidOperationException>(() => new TrainingImportQuota(
            Options.Create(new TrainingImportOptions { DailyRequestsPerUser = daily, MaximumConcurrentRequests = concurrent }),
            TimeProvider.System));
        Assert.ThrowsExactly<InvalidOperationException>(() => new MuscleSuggestionQuota(
            Options.Create(new MuscleSuggestionOptions { DailyRequestsPerUser = daily, MaximumConcurrentRequests = concurrent }),
            TimeProvider.System));
        Assert.ThrowsExactly<InvalidOperationException>(() => new MealEstimationQuota(
            Options.Create(new MealEstimationOptions { DailyRequestsPerUser = daily, MaximumConcurrentRequests = concurrent }),
            TimeProvider.System));
    }

    /// <summary>Runs one check through the real registration, selected by the readiness tag like the endpoint does.</summary>
    private async Task<HealthReportEntry> CheckAsync(string name, params (string Key, string Value)[] settings)
    {
        IConfiguration configuration = new ConfigurationBuilder()
            .AddInMemoryCollection(settings.ToDictionary(setting => setting.Key, setting => (string?)setting.Value))
            .Build();
        await using ServiceProvider services = new ServiceCollection()
            .AddLogging()
            .AddSingleton(configuration)
            .AddGainerDatabaseReadiness(ReadinessTag)
            .BuildServiceProvider();
        HealthReport report = await services.GetRequiredService<HealthCheckService>().CheckHealthAsync(
            registration => registration.Tags.Contains(ReadinessTag) && registration.Name == name,
            TestContext.CancellationToken);
        return report.Entries[name];
    }

    public TestContext TestContext { get; set; } = null!;
}
