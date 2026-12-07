using System.Text.Json;
using Gainer.Core.Insights;
using Gainer.Core.Nutrition;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>The week review of the last completed week, computed for the signed-in user only.</summary>
public sealed partial class ConnectorFlowTests
{
    private static readonly int[] WorkoutsOnMondayAndWednesday = [1, 0, 1, 0, 0, 0, 0];

    [TestMethod]
    public async Task AssistantReadsTheLastCompletedWeekOfItsOwnerOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        DateOnly weekStart = Today.AddDays(-(((int)Today.DayOfWeek + 6) % 7) - 7);
        DateTime monday = LocalDays.StartOfDayUtc(weekStart, LocalDays.Default);
        Guid ownExercise = await SeedCustomExerciseAsync(owner, "Wochenpresse Eigen");
        Guid foreignExercise = await SeedCustomExerciseAsync(other, "Wochenpresse Fremd");
        await SeedStrengthWorkoutAsync(owner, "Montag", monday.AddHours(8), null,
            (ownExercise, "Wochenpresse Eigen", [("normal", 60m, 10), ("normal", 60m, 10)]));
        await SeedStrengthWorkoutAsync(owner, "Mittwoch", monday.AddDays(2).AddHours(8), null,
            (ownExercise, "Wochenpresse Eigen", [("normal", 70m, 10), ("normal", 70m, 10)]));
        await SeedCheckInAsync(owner, weekStart, 80m);
        await SeedCheckInAsync(owner, weekStart.AddDays(3), 81m);
        await SeedWaterAsync(owner, weekStart.AddDays(1), 2000);
        for (int day = 0; day < 3; day++)
        {
            await SeedStrengthWorkoutAsync(other, "Fremd", monday.AddDays(day).AddHours(9), null,
                (foreignExercise, "Wochenpresse Fremd", [("normal", 100m + (day * 10), 5)]));
        }
        await SeedCheckInAsync(other, weekStart.AddDays(1), 99m);
        await SeedWaterAsync(other, weekStart.AddDays(1), 5000);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        using (JsonDocument review = await JsonAsync(mcp, "get_week_review", []))
        {
            JsonElement root = review.RootElement;
            Assert.AreEqual("week-review-v2", root.GetProperty("algorithmVersion").GetString());
            Assert.AreEqual(Iso(weekStart), root.GetProperty("weekStart").GetString());
            Assert.AreEqual(Iso(weekStart.AddDays(6)), root.GetProperty("weekEnd").GetString());
            Assert.IsTrue(root.GetProperty("hasData").GetBoolean());

            JsonElement training = root.GetProperty("training");
            Assert.AreEqual(2, training.GetProperty("workouts").GetInt32(), root.GetRawText());
            Assert.AreEqual(2, training.GetProperty("trainingDays").GetInt32());
            Assert.AreEqual(4, training.GetProperty("sets").GetInt32());
            Assert.AreEqual(2600m, training.GetProperty("volumeKgRepetitions").GetDecimal());
            Assert.AreEqual(0m, training.GetProperty("previousVolumeKgRepetitions").GetDecimal());
            Assert.IsTrue(IsEmpty(training, "volumeChangePercent"));
            JsonElement[] records = training.GetProperty("newRecords").EnumerateArray().ToArray();
            Assert.IsTrue(records.All(item => item.GetProperty("exerciseId").GetGuid() == ownExercise), root.GetRawText());
            JsonElement maxWeight = records.Single(item => item.GetProperty("kind").GetString() == "MaxWeight");
            Assert.AreEqual("Wochenpresse Eigen", maxWeight.GetProperty("exerciseName").GetString());
            Assert.AreEqual(70m, maxWeight.GetProperty("value").GetDecimal());

            JsonElement weight = root.GetProperty("weight");
            Assert.AreEqual(80.5m, weight.GetProperty("averageWeightKg").GetDecimal());
            Assert.AreEqual(2, weight.GetProperty("weighInDays").GetInt32());
            Assert.IsTrue(IsEmpty(weight, "changeKg"));
            Assert.AreEqual(9000, root.GetProperty("steps").GetProperty("averageSteps").GetInt32());
            Assert.AreEqual(2000, root.GetProperty("water").GetProperty("averageMilliliters").GetInt32());
            Assert.AreEqual(1, root.GetProperty("water").GetProperty("days").GetInt32());
            Assert.IsTrue(IsEmpty(root, "nutrition"));
            Assert.IsTrue(IsEmpty(root, "cardio"));
            string[] summary = root.GetProperty("summary").EnumerateArray().Select(item => item.GetString()!).ToArray();
            Assert.StartsWith("2 Trainingstage", summary[0]);
            Assert.DoesNotContain("Fremd", root.GetRawText());

            JsonElement[] days = root.GetProperty("days").EnumerateArray().ToArray();
            Assert.AreSequenceEqual(
                Enumerable.Range(0, 7).Select(offset => Iso(weekStart.AddDays(offset))).ToArray(),
                days.Select(day => day.GetProperty("date").GetString()!).ToArray());
            Assert.AreSequenceEqual(
                WorkoutsOnMondayAndWednesday,
                days.Select(day => day.GetProperty("workouts").GetInt32()).ToArray(),
                root.GetRawText());
            Assert.IsTrue(days.All(day => day.GetProperty("kilocalories").ValueKind == JsonValueKind.Null && day.GetProperty("calories").ValueKind == JsonValueKind.Null), root.GetRawText());
        }

        using (JsonDocument earlier = await JsonAsync(mcp, "get_week_review", new() { ["weekStart"] = Iso(weekStart.AddDays(-7)) }))
        {
            Assert.IsFalse(earlier.RootElement.GetProperty("hasData").GetBoolean());
            Assert.IsTrue(IsEmpty(earlier.RootElement, "training"));
        }

        CallToolResult wednesday = await CallAsync(mcp, "get_week_review", new() { ["weekStart"] = Iso(weekStart.AddDays(2)) });
        Assert.IsTrue(wednesday.IsError);
        Assert.Contains("Monday", Text(wednesday));
        CallToolResult running = await CallAsync(mcp, "get_week_review", new() { ["weekStart"] = Iso(weekStart.AddDays(7)) });
        Assert.IsTrue(running.IsError);
        Assert.Contains("not completed", Text(running));
    }

    [TestMethod]
    public async Task AssistantReadsTheDailyTargetStatusOfTheWeek()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "days@example.test");
        DateOnly weekStart = Today.AddDays(-(((int)Today.DayOfWeek + 6) % 7) - 7);
        await SeedTargetAsync(owner, weekStart.AddDays(2));
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            DateTime now = DateTime.UtcNow;
            context.NutritionDays.Add(NutritionDayWith(weekStart, 2000m, NutritionDayKind.Training, now));
            context.NutritionDays.Add(NutritionDayWith(weekStart.AddDays(2), 2400m, NutritionDayKind.Training, now));
            context.NutritionDays.Add(NutritionDayWith(weekStart.AddDays(3), 3000m, NutritionDayKind.Training, now));
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("days@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        using JsonDocument review = await JsonAsync(mcp, "get_week_review", []);
        JsonElement[] days = review.RootElement.GetProperty("days").EnumerateArray().ToArray();
        string raw = review.RootElement.GetRawText();
        Assert.AreEqual("noTarget", days[0].GetProperty("calories").GetString(), raw);
        Assert.AreEqual("noTarget", days[0].GetProperty("protein").GetString(), raw);
        Assert.AreEqual(2000, days[0].GetProperty("kilocalories").GetInt32(), raw);
        Assert.AreEqual(100, days[0].GetProperty("proteinGrams").GetInt32(), raw);
        Assert.AreEqual("hit", days[2].GetProperty("calories").GetString(), raw);
        Assert.AreEqual("missed", days[2].GetProperty("protein").GetString(), raw);
        Assert.AreEqual("missed", days[3].GetProperty("calories").GetString(), raw);
        Assert.AreEqual(JsonValueKind.Null, days[1].GetProperty("kilocalories").ValueKind, raw);
    }

    private async Task SeedWaterAsync(Guid userId, DateOnly date, int amountMl)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.WaterIntakeDays.Add(Water(date, amountMl, DateTime.UtcNow));
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }
}
