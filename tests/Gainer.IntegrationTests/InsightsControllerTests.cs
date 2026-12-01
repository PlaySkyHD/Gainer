using System.Text.Json;
using Gainer.Api.Controllers;
using Gainer.Contracts.Insights;
using Gainer.Core.Insights;
using Microsoft.AspNetCore.Mvc;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class InsightsControllerTests
{
    private static readonly JsonSerializerOptions WebJson = new(JsonSerializerDefaults.Web);

    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task DashboardDefaultsToTheLocalDayAroundMidnight()
    {
        var queries = new RecordingInsights();
        // 00:30 on 18 August in Berlin (CEST) is still 17 August in UTC.
        var time = new FixedTimeProvider(new DateTimeOffset(2026, 8, 17, 22, 30, 0, TimeSpan.Zero));
        var controller = new InsightsController(queries, time);

        ActionResult<DashboardInsightsResponse> result = await controller.Dashboard(
            cancellationToken: TestContext.CancellationToken);

        Assert.IsInstanceOfType<OkObjectResult>(result.Result);
        Assert.AreEqual(new DateOnly(2026, 8, 18), queries.Through);
    }

    [TestMethod]
    public async Task DashboardDefaultUsesTheRequestedTimeZone()
    {
        var queries = new RecordingInsights();
        var time = new FixedTimeProvider(new DateTimeOffset(2026, 8, 17, 22, 30, 0, TimeSpan.Zero));
        var controller = new InsightsController(queries, time);

        await controller.Dashboard(timeZone: "UTC", cancellationToken: TestContext.CancellationToken);

        Assert.AreEqual(new DateOnly(2026, 8, 17), queries.Through);
    }

    [TestMethod]
    [DataRow("0001-01-01")]
    [DataRow("9999-12-31")]
    [DataRow("1926-08-16")]
    [DataRow("2126-08-19")]
    public async Task DashboardRejectsAThroughDateFarFromToday(string through)
    {
        var queries = new RecordingInsights();
        var controller = new InsightsController(queries, new FixedTimeProvider(new DateTimeOffset(2026, 8, 17, 12, 0, 0, TimeSpan.Zero)));

        ActionResult<DashboardInsightsResponse> result = await controller.Dashboard(
            DateOnly.Parse(through, System.Globalization.CultureInfo.InvariantCulture),
            timeZone: "UTC",
            cancellationToken: TestContext.CancellationToken);

        var problem = Assert.IsInstanceOfType<ObjectResult>(result.Result);
        var details = Assert.IsInstanceOfType<ValidationProblemDetails>(problem.Value);
        Assert.IsTrue(details.Errors.ContainsKey("through"));
        Assert.IsNull(queries.Through);
    }

    [TestMethod]
    [DataRow("1926-08-17")]
    [DataRow("2126-08-17")]
    [DataRow("2026-08-17")]
    public async Task DashboardAcceptsAThroughDateInsideTheRange(string through)
    {
        var queries = new RecordingInsights();
        var controller = new InsightsController(queries, new FixedTimeProvider(new DateTimeOffset(2026, 8, 17, 12, 0, 0, TimeSpan.Zero)));
        DateOnly requested = DateOnly.Parse(through, System.Globalization.CultureInfo.InvariantCulture);

        ActionResult<DashboardInsightsResponse> result = await controller.Dashboard(
            requested, timeZone: "UTC", cancellationToken: TestContext.CancellationToken);

        Assert.IsInstanceOfType<OkObjectResult>(result.Result);
        Assert.AreEqual(requested, queries.Through);
    }

    [TestMethod]
    public async Task DashboardReturnsBodyCompositionUnderTheNamesTheAppReads()
    {
        var queries = new RecordingInsights
        {
            BodyComposition = new BodyCompositionInsights(
                new BodyCompositionValue(new DateOnly(2026, 8, 17), 23.8m, -0.7m),
                null,
                [new BodyCompositionPoint(new DateOnly(2026, 8, 17), 23.8m, null)]),
        };
        var controller = new InsightsController(queries, new FixedTimeProvider(new DateTimeOffset(2026, 8, 17, 12, 0, 0, TimeSpan.Zero)));

        ActionResult<DashboardInsightsResponse> result = await controller.Dashboard(
            timeZone: "UTC", cancellationToken: TestContext.CancellationToken);

        var ok = Assert.IsInstanceOfType<OkObjectResult>(result.Result);
        using JsonDocument json = JsonDocument.Parse(JsonSerializer.Serialize(ok.Value, WebJson));
        JsonElement composition = json.RootElement.GetProperty("bodyComposition");
        JsonElement bodyFat = composition.GetProperty("bodyFatPercent");
        Assert.AreEqual("2026-08-17", bodyFat.GetProperty("date").GetString());
        Assert.AreEqual(23.8m, bodyFat.GetProperty("latest").GetDecimal());
        Assert.AreEqual(-0.7m, bodyFat.GetProperty("changeInPeriod").GetDecimal());
        Assert.AreEqual(JsonValueKind.Null, composition.GetProperty("leanBodyMassKg").ValueKind);
        JsonElement point = composition.GetProperty("series").EnumerateArray().Single();
        Assert.AreEqual("2026-08-17", point.GetProperty("date").GetString());
        Assert.AreEqual(23.8m, point.GetProperty("bodyFatPercent").GetDecimal());
        Assert.AreEqual(JsonValueKind.Null, point.GetProperty("leanBodyMassKg").ValueKind);

        queries.BodyComposition = null;
        ActionResult<DashboardInsightsResponse> empty = await controller.Dashboard(
            timeZone: "UTC", cancellationToken: TestContext.CancellationToken);
        Assert.IsNull(Assert.IsInstanceOfType<DashboardInsightsResponse>(
            Assert.IsInstanceOfType<OkObjectResult>(empty.Result).Value).BodyComposition);
    }

    [TestMethod]
    public async Task EnergyExpenditureDefaultsToYesterdayInTheLocalDayAroundMidnight()
    {
        var queries = new RecordingInsights();
        // 00:30 on 18 August in Berlin (CEST) is still 17 August in UTC, so yesterday is 17 August in Berlin.
        var time = new FixedTimeProvider(new DateTimeOffset(2026, 8, 17, 22, 30, 0, TimeSpan.Zero));
        var controller = new InsightsController(queries, time);

        ActionResult<EnergyExpenditureResponse> berlin = await controller.EnergyExpenditure(
            cancellationToken: TestContext.CancellationToken);

        var ok = Assert.IsInstanceOfType<OkObjectResult>(berlin.Result);
        var response = Assert.IsInstanceOfType<EnergyExpenditureResponse>(ok.Value);
        Assert.AreEqual(new DateOnly(2026, 8, 17), queries.Through);
        Assert.AreEqual(new DateOnly(2026, 8, 18), queries.Today);
        Assert.AreEqual(new DateOnly(2026, 8, 17), response.WindowThrough);
        Assert.AreEqual(new DateOnly(2026, 7, 21), response.WindowFrom);
        Assert.AreEqual(new DateOnly(2026, 8, 10), response.PreviousWeek.WindowThrough);
        Assert.AreEqual(EnergyExpenditure.AlgorithmVersion, response.AlgorithmVersion);

        await controller.EnergyExpenditure(timeZone: "UTC", cancellationToken: TestContext.CancellationToken);

        Assert.AreEqual(new DateOnly(2026, 8, 16), queries.Through);
    }

    [TestMethod]
    [DataRow("2026-08-18", true)]
    [DataRow("2026-08-17", false)]
    [DataRow("1926-08-16", true)]
    [DataRow("1926-08-17", false)]
    public async Task EnergyExpenditureRejectsAFutureOrFarThroughDate(string through, bool rejected)
    {
        var queries = new RecordingInsights();
        var controller = new InsightsController(queries, new FixedTimeProvider(new DateTimeOffset(2026, 8, 17, 12, 0, 0, TimeSpan.Zero)));
        DateOnly requested = DateOnly.Parse(through, System.Globalization.CultureInfo.InvariantCulture);

        ActionResult<EnergyExpenditureResponse> result = await controller.EnergyExpenditure(
            requested, timeZone: "UTC", cancellationToken: TestContext.CancellationToken);

        if (rejected)
        {
            var problem = Assert.IsInstanceOfType<ObjectResult>(result.Result);
            var details = Assert.IsInstanceOfType<ValidationProblemDetails>(problem.Value);
            Assert.IsTrue(details.Errors.ContainsKey("through"));
            Assert.IsNull(queries.Through);
        }
        else
        {
            Assert.IsInstanceOfType<OkObjectResult>(result.Result);
            Assert.AreEqual(requested, queries.Through);
        }
    }

    [TestMethod]
    public async Task EnergyExpenditureRejectsAnUnknownTimeZone()
    {
        var queries = new RecordingInsights();
        var controller = new InsightsController(queries, new FixedTimeProvider(new DateTimeOffset(2026, 8, 17, 12, 0, 0, TimeSpan.Zero)));

        ActionResult<EnergyExpenditureResponse> result = await controller.EnergyExpenditure(
            timeZone: "Mars/Olympus", cancellationToken: TestContext.CancellationToken);

        Assert.IsInstanceOfType<ObjectResult>(result.Result);
        Assert.IsNull(queries.Through);
    }

    private sealed class FixedTimeProvider(DateTimeOffset now) : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => now;
    }

    private sealed class RecordingInsights : IInsightQueries
    {
        public DateOnly? Through { get; private set; }

        public BodyCompositionInsights? BodyComposition { get; set; }

        public Task<DashboardInsightSnapshot> DashboardAsync(
            DateOnly through, int days, TimeZoneInfo timeZone, CancellationToken cancellationToken = default)
        {
            Through = through;
            DateOnly from = through.AddDays(1 - days);
            return Task.FromResult(new DashboardInsightSnapshot(
                1, from, through, null, null, [],
                InsightAlgorithms.Weight([], through.AddDays(-6), through),
                InsightAlgorithms.Weight([], from, through),
                InsightAlgorithms.Nutrition([], from, through),
                InsightAlgorithms.Training([], 0), 0, BodyComposition));
        }

        public DateOnly? Today { get; private set; }

        public Task<EnergyExpenditureResult> EnergyExpenditureAsync(
            DateOnly through, DateOnly today, TimeZoneInfo timeZone, CancellationToken cancellationToken = default)
        {
            Through = through;
            Today = today;
            DateOnly previous = through.AddDays(-EnergyExpenditure.PreviousWeekOffsetDays);
            return Task.FromResult(EnergyExpenditure.Calculate(
                new EnergyExpenditureInput(through, [], [], null),
                new EnergyExpenditureInput(previous, [], [], null)));
        }

        public Task<ExerciseProgressSnapshot> ExerciseProgressAsync(
            Guid exerciseId, int? windowDays, DateTime throughUtc, TimeZoneInfo timeZone,
            CancellationToken cancellationToken = default) => throw new NotSupportedException();
    }
}
