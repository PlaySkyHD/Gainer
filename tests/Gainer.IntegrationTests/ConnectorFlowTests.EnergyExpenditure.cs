using System.Text.Json;
using Gainer.Core.BodyTracking;
using Gainer.Core.Nutrition;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using ModelContextProtocol.Client;

namespace Gainer.IntegrationTests;

/// <summary>get_energy_expenditure: own data only and the same window and figures as the app's endpoint.</summary>
public sealed partial class ConnectorFlowTests
{
    private const string EnergyExpenditureTool = "get_energy_expenditure";

    private static readonly string[] SharedExpenditureFields =
    [
        "algorithmVersion", "windowFrom", "windowThrough", "completeDays", "weighIns", "avgIntakeKcal",
        "trendKgPerWeek", "energyDensityKcalPerKg", "observedTdeeKcal", "observedWeight", "blendedTdeeKcal",
    ];

    [TestMethod]
    public async Task AssistantReadsOnlyItsOwnObservedExpenditureLikeTheApp()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        await SeedExpenditureDaysAsync(owner, days: 20, breakfastKcal: 1000m, dinnerKcal: 1600m, weightKg: 80m);
        await SeedExpenditureDaysAsync(other, days: 27, breakfastKcal: 2000m, dinnerKcal: 2000m, weightKg: 99m);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: false);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        using JsonDocument tool = await JsonAsync(mcp, EnergyExpenditureTool, []);
        using HttpResponseMessage response = await appClient.GetAsync(
            "/api/v1/insights/energy-expenditure", TestContext.CancellationToken);
        response.EnsureSuccessStatusCode();
        using JsonDocument api = JsonDocument.Parse(await response.Content.ReadAsStringAsync(TestContext.CancellationToken));

        // Flat weight: the observed value is the average intake of the owner, with full weight without a formula.
        JsonElement own = tool.RootElement;
        Assert.AreEqual(Iso(Today.AddDays(-1)), own.GetProperty("windowThrough").GetString());
        Assert.AreEqual(20, own.GetProperty("completeDays").GetInt32());
        Assert.AreEqual(20, own.GetProperty("weighIns").GetInt32());
        Assert.AreEqual(2600, own.GetProperty("observedTdeeKcal").GetInt32());
        Assert.AreEqual(2600, own.GetProperty("blendedTdeeKcal").GetInt32());
        Assert.AreEqual(1m, own.GetProperty("observedWeight").GetDecimal());
        Assert.IsTrue(IsEmpty(own, "formulaTdeeKcal"));
        JsonElement previous = own.GetProperty("previousWeek");
        Assert.AreEqual(13, previous.GetProperty("completeDays").GetInt32());
        Assert.IsTrue(IsEmpty(previous, "observedTdeeKcal"));
        Assert.AreEqual("notEnoughCompleteDays", previous.GetProperty("reasons").EnumerateArray().Single().GetString());
        foreach (string field in SharedExpenditureFields)
        {
            Assert.AreEqual(api.RootElement.GetProperty(field).GetRawText(), own.GetProperty(field).GetRawText(), field);
            Assert.AreEqual(
                api.RootElement.GetProperty("previousWeek").GetProperty(field).GetRawText(),
                previous.GetProperty(field).GetRawText(),
                $"previousWeek.{field}");
        }

        Assert.Contains("after today", await ToolErrorAsync(
            mcp, EnergyExpenditureTool, new() { ["through"] = Iso(Today.AddDays(1)) }));
        Assert.Contains("within 100 years", await ToolErrorAsync(
            mcp, EnergyExpenditureTool, new() { ["through"] = "1900-01-01" }));
    }

    /// <summary>Complete diary days (breakfast and dinner) and check-in weights on the days before today.</summary>
    private async Task SeedExpenditureDaysAsync(Guid userId, int days, decimal breakfastKcal, decimal dinnerKcal, decimal weightKg)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        DateTime now = DateTime.UtcNow;
        for (int back = 1; back <= days; back++)
        {
            var day = new NutritionDay
            {
                Id = Guid.NewGuid(),
                LocalDate = Today.AddDays(-back),
                CreatedAtUtc = now,
                UpdatedAtUtc = now,
                Version = 1,
            };
            day.Entries.Add(ExpenditureEntry(day.Id, MealType.Breakfast, breakfastKcal));
            day.Entries.Add(ExpenditureEntry(day.Id, MealType.Dinner, dinnerKcal));
            context.NutritionDays.Add(day);
            context.DailyCheckIns.Add(new DailyCheckIn
            {
                Id = Guid.NewGuid(),
                LocalDate = Today.AddDays(-back),
                WeightKg = weightKg,
                CreatedAtUtc = now,
                UpdatedAtUtc = now,
                Version = 1,
            });
        }

        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    private static NutritionEntry ExpenditureEntry(Guid dayId, MealType meal, decimal kilocalories) => new()
    {
        Id = Guid.NewGuid(),
        NutritionDayId = dayId,
        Meal = meal,
        Position = 0,
        ProductName = "Mahlzeit",
        AmountGrams = 100m,
        Kilocalories = kilocalories,
        BasisGrams = 100m,
        KilocaloriesPerBasis = kilocalories,
    };
}
