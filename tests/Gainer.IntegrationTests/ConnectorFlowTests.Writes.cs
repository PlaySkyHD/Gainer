using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;
using Gainer.Api.Mcp;
using Gainer.Api.Security;
using Gainer.Contracts.Security;
using Gainer.Contracts.Sync;
using Gainer.Core.Mutations;
using Gainer.Core.Nutrition;
using Gainer.Core.Sync;
using Gainer.Core.Usage;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.TestHost;
using Microsoft.AspNetCore.WebUtilities;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using ModelContextProtocol;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;
using static Gainer.IntegrationTests.ConnectorOAuthEndpointTests;

namespace Gainer.IntegrationTests;

/// <summary>Write tools of the connector: permission, isolation, confirmation, de-duplication and the sync guard.</summary>
public sealed partial class ConnectorFlowTests
{
    private static readonly string[] ExpectedWriteTools =
    [
        "create_share_link", "revoke_share_link",
        "log_food", "update_nutrition_entry", "delete_nutrition_entry", "set_day_kind", "apply_day_template",
        "save_day_template", "delete_day_template", "save_saved_meal", "archive_saved_meal", "set_nutrition_targets",
        "log_water", "save_check_in", "save_body_measurements", "set_body_goal", "set_profile", "update_strava_settings",
        "send_cardio_session_to_strava", "save_training_plan", "archive_training_plan", "reorder_training_plans",
        "save_training_schedule", "reschedule_workout", "shift_training_schedule", "delete_training_schedule", "save_training_break",
        "delete_training_break", "log_workout", "update_workout",
        "delete_workout", "save_exercise", "archive_exercise", "merge_exercises", "apply_calculated_nutrition_targets",
        "save_user_memory", "delete_user_memory", "set_training_rest_settings", "save_saved_food",
        "archive_saved_food", "update_cardio_session", "delete_cardio_session", "log_cardio_session",
        "save_cardio_template", "delete_cardio_template",
    ];

    private static readonly string[] AppendingTools =
    [
        "log_food", "apply_day_template", "log_workout", "reorder_training_plans", "reschedule_workout",
        "shift_training_schedule", "log_cardio_session", "create_share_link",
    ];

    private static readonly decimal[] ScaledMealGrams = [75m, 300m];
    private static readonly string[] PhoneAndAssistantEntries = ["Banane", "Skyr"];
    private static readonly string[] MergedEntries = ["Apfel", "Banane", "Skyr"];
    private static readonly string[] RecentFoodNames = ["skyr", "Ei"];

    private static readonly JsonSerializerOptions SyncJson = new(JsonSerializerDefaults.Web);

    [TestMethod]
    public async Task ReadOnlyConnectionNeitherSeesNorCallsWriteTools()
    {
        await using WebApplication app = await CreateApplicationAsync();
        await CreateUserAsync(app, "owner@example.test");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);

        // Writing asked for, but the owner did not tick it.
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: false);
        Assert.AreEqual(ConnectorAuthorization.ReadScope, tokens.Scope);

        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);
        IList<McpClientTool> tools = await mcp.ListToolsAsync(cancellationToken: TestContext.CancellationToken);
        Assert.IsTrue(tools.All(tool => tool.ProtocolTool.Annotations?.ReadOnlyHint == true || tool.Name == FeedbackTool));
        CallToolResult call = await CallAsync(mcp, "log_water", new() { ["addMl"] = 250 });
        Assert.IsTrue(call.IsError);
        Assert.Contains("only read", Text(call));
        await CallAsync(mcp, "get_water", []);
        await Assert.ThrowsExactlyAsync<McpProtocolException>(() => CallAsync(mcp, "not a tool", []));
        Assert.AreSequenceEqual(
            ExpectedReadOnlyUsage,
            app.Services.GetRequiredService<UsageCounters>().Take()
                .Select(item => $"{item.Area} {item.Name} {item.Outcome} {item.Count}").ToArray());
        Assert.AreEqual(0, await CountAsync<WaterIntakeDay>(await UserIdAsync(app, "owner@example.test")));

        List<ConnectorSessionResponse>? listed = await appClient.GetFromJsonAsync<List<ConnectorSessionResponse>>(
            "/api/v1/auth/connectors", TestContext.CancellationToken);
        Assert.IsFalse(listed!.Single().CanWrite);
    }

    [TestMethod]
    public async Task AssistantWithWritePermissionLogsNutritionOnlyForItsOwner()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        Guid ownMeal = await SeedMealAsync(owner, "Overnight Oats");
        Guid foreignMeal = await SeedMealAsync(other, "Fremdgericht", "Fremde Zubereitung");
        await SeedOwnDataAsync(owner, "Skyr", Gainer.Core.BodyTracking.BodyGoalKind.Cut);
        await SeedOwnDataAsync(other, "Fremdes Müsli", Gainer.Core.BodyTracking.BodyGoalKind.Bulk);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        Assert.AreEqual(ConnectorAuthorization.SupportedScopes, tokens.Scope);

        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);
        IList<McpClientTool> tools = await mcp.ListToolsAsync(cancellationToken: TestContext.CancellationToken);
        Assert.AreSequenceEqual(
            ExpectedTools.Concat(ExpectedWriteTools).Order(StringComparer.Ordinal).ToArray(),
            tools.Select(tool => tool.Name).Order(StringComparer.Ordinal).ToArray());
        foreach (McpClientTool tool in tools.Where(tool => ExpectedWriteTools.Contains(tool.Name)))
        {
            Assert.IsFalse(tool.ProtocolTool.Annotations?.ReadOnlyHint ?? true, tool.Name);
            Assert.AreEqual(!AppendingTools.Contains(tool.Name), tool.ProtocolTool.Annotations?.DestructiveHint, tool.Name);
        }

        // A saved meal: every component scaled by the portion, behind the entries of the meal.
        using (JsonDocument logged = await WriteAsync(mcp, "log_food", new()
        {
            ["meal"] = "Breakfast",
            ["savedMealId"] = ownMeal,
            ["portions"] = 1.5m,
        }))
        {
            JsonElement entries = logged.RootElement.GetProperty("result").GetProperty("entries");
            decimal[] grams = entries.EnumerateArray()
                .Where(entry => entry.GetProperty("product").GetString()!.StartsWith("Hafer", StringComparison.Ordinal)
                    || entry.GetProperty("product").GetString() == "Milch")
                .Select(entry => entry.GetProperty("grams").GetDecimal())
                .ToArray();
            Assert.AreSequenceEqual(ScaledMealGrams, grams);
        }

        CallToolResult foreign = await CallAsync(mcp, "log_food", new()
        {
            ["meal"] = "Breakfast",
            ["savedMealId"] = foreignMeal,
        });
        Assert.IsTrue(foreign.IsError);
        Assert.DoesNotContain("Fremd", Text(foreign));

        // A recent food from yesterday, logged again today with its last amount.
        Guid recent;
        using (JsonDocument recentFoods = await JsonAsync(mcp, "list_recent_foods", new() { ["limit"] = 10 }))
        {
            JsonElement skyr = recentFoods.RootElement.GetProperty("foods").EnumerateArray()
                .Single(food => food.GetProperty("name").GetString() == "Skyr");
            recent = skyr.GetProperty("entryId").GetGuid();
            Assert.DoesNotContain("Fremdes Müsli", recentFoods.RootElement.GetRawText());
        }

        using (JsonDocument logged = await WriteAsync(mcp, "log_food", new() { ["meal"] = "Snacks", ["recentEntryId"] = recent }))
        {
            Assert.Contains("Skyr (80 g)", logged.RootElement.GetProperty("summary").GetString()!);
        }

        // A catalog product by barcode, with its serving size; an unknown barcode logs nothing.
        using (JsonDocument found = await JsonAsync(mcp, "search_foods", new() { ["query"] = "skyr" }))
        {
            Assert.AreEqual(FakeFoodCatalog.Barcode, found.RootElement.GetProperty("products")[0].GetProperty("barcode").GetString());
        }

        using (JsonDocument logged = await WriteAsync(mcp, "log_food", new() { ["meal"] = "Snacks", ["barcode"] = FakeFoodCatalog.Barcode }))
        {
            Assert.Contains("Skyr Natur (150 g)", logged.RootElement.GetProperty("summary").GetString()!);
        }

        CallToolResult unknown = await CallAsync(mcp, "log_food", new() { ["meal"] = "Snacks", ["barcode"] = "4000000000024", ["grams"] = 100m });
        Assert.IsTrue(unknown.IsError);
        Assert.Contains("No product", Text(unknown));

        // Stated values with grams, repeated after a timeout: logged once.
        Dictionary<string, object?> stated = new()
        {
            ["meal"] = "Lunch",
            ["name"] = "Linsensuppe",
            ["kcalPer100g"] = 90m,
            ["proteinPer100g"] = 6m,
            ["grams"] = 400m,
        };
        (await WriteAsync(mcp, "log_food", stated)).Dispose();
        using (JsonDocument repeated = await JsonAsync(mcp, "log_food", stated))
        {
            Assert.AreEqual("AlreadyDone", repeated.RootElement.GetProperty("status").GetString());
        }

        NutritionDaySnapshot today = await DayAsync(owner, Today);
        _ = Assert.ContainsSingle(entry => entry.ProductName == "Linsensuppe", today.Entries);
        Assert.AreEqual(FoodSources.AssistantProvider, today.Entries.Single(entry => entry.ProductName == "Linsensuppe").Source?.Provider);

        // Every write reached the change feed as a server-side batch; the other user has none.
        Assert.IsGreaterThanOrEqualTo(3, await ServerBatchesAsync(owner));
        Assert.AreEqual(0, await ServerBatchesAsync(other));
        Assert.IsNull(await DayOrNullAsync(other, Today));

        // Deleting needs a confirmation bound to the entry and to the day as shown.
        Guid soup = today.Entries.Single(entry => entry.ProductName == "Linsensuppe").EntryId;
        Guid skyrToday = today.Entries.Single(entry => entry.ProductName == "Skyr").EntryId;
        string token = await ConfirmationTokenAsync(mcp, "delete_nutrition_entry", new() { ["date"] = Iso(Today), ["entryId"] = soup });
        Assert.IsNotNull((await DayAsync(owner, Today)).Entries.SingleOrDefault(entry => entry.EntryId == soup));
        using (JsonDocument mismatch = await JsonAsync(mcp, "delete_nutrition_entry", new()
        {
            ["date"] = Iso(Today),
            ["entryId"] = skyrToday,
            ["confirmationToken"] = token,
        }))
        {
            Assert.AreEqual("ConfirmationRequired", mismatch.RootElement.GetProperty("status").GetString());
        }

        using (JsonDocument deleted = await WriteAsync(mcp, "delete_nutrition_entry", new()
        {
            ["date"] = Iso(Today),
            ["entryId"] = soup,
            ["confirmationToken"] = token,
        }))
        {
            Assert.IsFalse(deleted.RootElement.GetRawText().Contains(soup.ToString(), StringComparison.OrdinalIgnoreCase));
        }

        // Changing an amount follows the same two steps.
        await ConfirmAndWriteAsync(mcp, "update_nutrition_entry", new() { ["date"] = Iso(Today), ["entryId"] = skyrToday, ["grams"] = 150m });
        Assert.AreEqual(150m, (await DayAsync(owner, Today)).Entries.Single(entry => entry.EntryId == skyrToday).AmountGrams);

        // The day type: setting it on an open day needs no confirmation, replacing it does.
        (await WriteAsync(mcp, "set_day_kind", new() { ["dayKind"] = "Rest" })).Dispose();
        await ConfirmAndWriteAsync(mcp, "set_day_kind", new() { ["dayKind"] = "Training" });
        Assert.AreEqual(NutritionDayKind.Training, (await DayAsync(owner, Today)).DayKind);

        // A template from today, applied to tomorrow, then removed.
        Guid templateId;
        using (JsonDocument template = await WriteAsync(mcp, "save_day_template", new() { ["name"] = "Mein Tag", ["fromDate"] = Iso(Today) }))
        {
            templateId = template.RootElement.GetProperty("result").GetProperty("id").GetGuid();
        }

        (await WriteAsync(mcp, "apply_day_template", new() { ["templateId"] = templateId, ["date"] = Iso(Today.AddDays(1)) })).Dispose();
        Assert.HasCount(today.Entries.Count - 1, (await DayAsync(owner, Today.AddDays(1))).Entries);
        await ConfirmAndWriteAsync(mcp, "save_day_template", new() { ["templateId"] = templateId, ["name"] = "Mein Ruhetag", ["dayKind"] = "Rest" });
        await ConfirmAndWriteAsync(mcp, "delete_day_template", new() { ["templateId"] = templateId });
        Assert.AreEqual(0, await CountAsync<NutritionDayTemplate>(owner));

        // A saved meal from today's breakfast, changed and archived.
        Guid savedMeal;
        using (JsonDocument meal = await WriteAsync(mcp, "save_saved_meal", new()
        {
            ["name"] = "Frühstück vom Assistenten",
            ["fromDate"] = Iso(Today),
            ["fromMeal"] = "Breakfast",
        }))
        {
            savedMeal = meal.RootElement.GetProperty("result").GetProperty("id").GetGuid();
            Assert.AreEqual(2, meal.RootElement.GetProperty("result").GetProperty("components").GetArrayLength());
        }

        // Preparation notes: set with confirmation, kept without the parameter, never shown across users.
        string notes = "190 °C Heißluft\n26 Min., nach der Hälfte wenden";
        await ConfirmAndWriteAsync(mcp, "save_saved_meal", new() { ["savedMealId"] = savedMeal, ["preparationNotes"] = notes });
        await ConfirmAndWriteAsync(mcp, "save_saved_meal", new() { ["savedMealId"] = savedMeal, ["standardPortion"] = 2m });
        using (JsonDocument listed = await JsonAsync(mcp, "list_saved_meals", new() { ["includeArchived"] = true }))
        {
            JsonElement[] meals = listed.RootElement.GetProperty("meals").EnumerateArray().ToArray();
            JsonElement changed = meals.Single(item => item.GetProperty("id").GetGuid() == savedMeal);
            Assert.AreEqual(notes, changed.GetProperty("preparationNotes").GetString());
            Assert.AreEqual(2m, changed.GetProperty("standardPortion").GetDecimal());
            Assert.IsNull(meals.Single(item => item.GetProperty("id").GetGuid() == ownMeal).GetProperty("preparationNotes").GetString());
            Assert.DoesNotContain("Fremde Zubereitung", listed.RootElement.GetRawText());
        }

        await ConfirmAndWriteAsync(mcp, "save_saved_meal", new() { ["savedMealId"] = savedMeal, ["preparationNotes"] = " " });
        using (JsonDocument cleared = await JsonAsync(mcp, "list_saved_meals", new() { ["includeArchived"] = true }))
        {
            Assert.IsNull(cleared.RootElement.GetProperty("meals").EnumerateArray()
                .Single(item => item.GetProperty("id").GetGuid() == savedMeal).GetProperty("preparationNotes").GetString());
        }

        Dictionary<string, object?> tooLong = new() { ["savedMealId"] = savedMeal, ["preparationNotes"] = new string('x', 4001) };
        tooLong["confirmationToken"] = await ConfirmationTokenAsync(mcp, "save_saved_meal", tooLong);
        Assert.IsTrue((await CallAsync(mcp, "save_saved_meal", tooLong)).IsError ?? false);
        await ConfirmAndWriteAsync(mcp, "archive_saved_meal", new() { ["savedMealId"] = savedMeal });
        CallToolResult archivedMeal = await CallAsync(mcp, "log_food", new() { ["meal"] = "Dinner", ["savedMealId"] = savedMeal });
        Assert.IsTrue(archivedMeal.IsError);

        // A target planned for the day after tomorrow.
        await ConfirmAndWriteAsync(mcp, "set_nutrition_targets", new()
        {
            ["kcal"] = 2300m,
            ["protein"] = 160m,
            ["carbs"] = 250m,
            ["fat"] = 72m,
            ["effectiveFrom"] = Iso(Today.AddDays(2)),
        });
        // A target from today names the planned target that it replaces; one from tomorrow could no longer be removed.
        using (JsonDocument replacing = await JsonAsync(mcp, "set_nutrition_targets", new()
        {
            ["kcal"] = 2100m,
            ["protein"] = 150m,
            ["carbs"] = 230m,
            ["fat"] = 70m,
        }))
        {
            Assert.AreEqual("ConfirmationRequired", replacing.RootElement.GetProperty("status").GetString());
            Assert.Contains($"entfallen die geplanten Ziele „Ziel“ ab {Today.AddDays(2):dd.MM.yyyy}",
                replacing.RootElement.GetProperty("summary").GetString()!);
        }

        using (JsonDocument targets = await JsonAsync(mcp, "get_nutrition_targets", []))
        {
            JsonElement latest = targets.RootElement.GetProperty("versions").EnumerateArray().Last();
            Assert.AreEqual(2300m, latest.GetProperty("kilocalories").GetDecimal());
            Assert.AreEqual(Iso(Today.AddDays(2)), latest.GetProperty("effectiveFrom").GetString());
        }

        // The other user's data stays untouched.
        Assert.AreEqual(0, await CountAsync<NutritionTargetSchedule>(other));
        Assert.AreEqual(1, await CountAsync<ReusableMeal>(other));
    }

    [TestMethod]
    public async Task AssistantLogsRecentFoodsWithTheHabitualPortionOfTheMeal()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        await SeedRecentDayAsync(owner, Today.AddDays(-2),
            RecentEntry(MealType.Breakfast, 0, "Skyr", 150m),
            RecentEntry(MealType.Breakfast, 1, "Ei", 120m, pieceGrams: 60m, pieces: 2m));
        await SeedRecentDayAsync(owner, Today.AddDays(-1), RecentEntry(MealType.Snacks, 0, "skyr", 250m));
        await SeedRecentDayAsync(other, Today.AddDays(-1), RecentEntry(MealType.Snacks, 0, "Fremdskyr", 300m));
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        // Skyr and skyr are one food with the newest name; the habitual portion per meal comes from older days.
        Guid skyr;
        Guid egg;
        using (JsonDocument recent = await JsonAsync(mcp, "list_recent_foods", new() { ["limit"] = 10 }))
        {
            JsonElement[] foods = recent.RootElement.GetProperty("foods").EnumerateArray().ToArray();
            Assert.AreSequenceEqual(RecentFoodNames, foods.Select(food => food.GetProperty("name").GetString()!).ToArray());
            Assert.AreEqual(250m, foods[0].GetProperty("lastGrams").GetDecimal());
            Assert.AreEqual(
                "Breakfast:150|Snacks:250",
                string.Join('|', foods[0].GetProperty("byMeal").EnumerateArray()
                    .Select(item => $"{item.GetProperty("meal").GetString()}:{decimal.ToInt32(item.GetProperty("grams").GetDecimal())}")));
            Assert.AreEqual(2m, foods[1].GetProperty("lastPieces").GetDecimal());
            Assert.AreEqual(60m, foods[1].GetProperty("pieceGrams").GetDecimal());
            skyr = foods[0].GetProperty("entryId").GetGuid();
            egg = foods[1].GetProperty("entryId").GetGuid();
            Assert.DoesNotContain("Fremdskyr", recent.RootElement.GetRawText());
        }

        // Without an amount: a portion in pieces stays pieces; a meal without a habitual portion takes the last one.
        (await WriteAsync(mcp, "log_food", new() { ["meal"] = "Lunch", ["recentEntryId"] = egg })).Dispose();
        using (JsonDocument logged = await WriteAsync(mcp, "log_food", new() { ["meal"] = "Lunch", ["recentEntryId"] = skyr }))
        {
            Assert.Contains("skyr (250 g)", logged.RootElement.GetProperty("summary").GetString()!);
        }

        NutritionEntrySnapshot loggedEgg = (await DayAsync(owner, Today)).Entries.Single(entry => entry.ProductName == "Ei");
        Assert.AreEqual(120m, loggedEgg.AmountGrams);
        Assert.AreEqual(new NutritionPortion(60m, 2m), loggedEgg.Portion);

        // The breakfast portion is the habitual one of that meal, from two days ago.
        using (JsonDocument recent = await JsonAsync(mcp, "list_recent_foods", new() { ["limit"] = 1 }))
        {
            skyr = recent.RootElement.GetProperty("foods")[0].GetProperty("entryId").GetGuid();
        }

        using (JsonDocument logged = await WriteAsync(mcp, "log_food", new() { ["meal"] = "Breakfast", ["recentEntryId"] = skyr }))
        {
            Assert.Contains("skyr (150 g)", logged.RootElement.GetProperty("summary").GetString()!);
        }

        // A saved meal has no meal: its component takes the last portion, here the egg logged in pieces.
        using (JsonDocument recent = await JsonAsync(mcp, "list_recent_foods", new() { ["limit"] = 10 }))
        {
            egg = recent.RootElement.GetProperty("foods").EnumerateArray()
                .Single(food => food.GetProperty("name").GetString() == "Ei").GetProperty("entryId").GetGuid();
        }

        (await WriteAsync(mcp, "save_saved_meal", new()
        {
            ["name"] = "Eier",
            ["components"] = new[] { new Dictionary<string, object?> { ["recentEntryId"] = egg } },
        })).Dispose();
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            ReusableMealComponent component = await context.ReusableMealComponents.SingleAsync(TestContext.CancellationToken);
            Assert.AreEqual(120m, component.AmountGrams);
            Assert.AreEqual(2m, component.PieceCount);
            Assert.AreEqual(60m, component.PieceGrams);
        }

        // The other user's entry is no recent food of the owner, and the other user's data stays untouched.
        Guid foreign;
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, other))
        {
            foreign = (await context.NutritionEntries.SingleAsync(TestContext.CancellationToken)).Id;
        }

        CallToolResult foreignResult = await CallAsync(mcp, "log_food", new() { ["meal"] = "Snacks", ["recentEntryId"] = foreign });
        Assert.IsTrue(foreignResult.IsError);
        Assert.DoesNotContain("Fremdskyr", Text(foreignResult));
        Assert.IsNull(await DayOrNullAsync(other, Today));
    }

    [TestMethod]
    public async Task AssistantLogsWaterCheckInsAndGoalsOnlyForItsOwner()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        await SeedCheckInAsync(other, Today, 99m);
        await SeedCheckInAsync(owner, Today.AddDays(-100), 90m);
        await SeedOwnDataAsync(owner, "Skyr", Gainer.Core.BodyTracking.BodyGoalKind.Cut);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        // A repeat within 2 minutes is not saved again; again=true is a deliberate second glass.
        (await WriteAsync(mcp, "log_water", new() { ["addMl"] = 250 })).Dispose();
        using (JsonDocument repeated = await JsonAsync(mcp, "log_water", new() { ["addMl"] = 250 }))
        {
            Assert.AreEqual("AlreadyDone", repeated.RootElement.GetProperty("status").GetString());
        }

        (await WriteAsync(mcp, "log_water", new() { ["addMl"] = 250, ["again"] = true })).Dispose();
        (await WriteAsync(mcp, "log_water", new() { ["addMl"] = 500 })).Dispose();
        using (JsonDocument water = await JsonAsync(mcp, "get_water", []))
        {
            Assert.AreEqual(1000, water.RootElement.GetProperty("days")[0].GetProperty("milliliters").GetInt32());
        }

        await ConfirmAndWriteAsync(mcp, "log_water", new() { ["totalMl"] = 2000 });
        using (JsonDocument water = await JsonAsync(mcp, "get_water", []))
        {
            Assert.AreEqual(2000, water.RootElement.GetProperty("days")[0].GetProperty("milliliters").GetInt32());
        }

        // A new check-in needs no confirmation; correcting it does, and the other user's check-in stays.
        (await WriteAsync(mcp, "save_check_in", new()
        {
            ["weightKg"] = 81.4m,
            ["sleepMinutes"] = 420,
            ["bodyFatPercent"] = 15m,
            ["leanBodyMassKg"] = 69.2m,
        })).Dispose();
        await ConfirmAndWriteAsync(mcp, "save_check_in", new() { ["weightKg"] = 81.1m });
        using (JsonDocument checkIns = await JsonAsync(mcp, "list_check_ins", []))
        {
            JsonElement todays = checkIns.RootElement.GetProperty("checkIns").EnumerateArray()
                .Single(item => item.GetProperty("date").GetString() == Iso(Today));
            Assert.AreEqual(81.1m, todays.GetProperty("weightKg").GetDecimal());
            Assert.AreEqual(420, todays.GetProperty("sleepMinutes").GetInt32());
            // Leaving the parameters out keeps the stored body composition.
            Assert.AreEqual(15m, todays.GetProperty("bodyFatPercent").GetDecimal());
            Assert.AreEqual(69.2m, todays.GetProperty("leanBodyMassKg").GetDecimal());
        }

        // Invalid body composition is rejected at the field, after the confirmation of the correction.
        foreach (Dictionary<string, object?> invalid in new Dictionary<string, object?>[]
        {
            new() { ["bodyFatPercent"] = 1.9m },
            new() { ["leanBodyMassKg"] = 81.1m },
        })
        {
            string token = await ConfirmationTokenAsync(mcp, "save_check_in", invalid);
            CallToolResult rejected = await CallAsync(mcp, "save_check_in", new Dictionary<string, object?>(invalid) { ["confirmationToken"] = token });
            Assert.IsTrue(rejected.IsError);
        }

        await ConfirmAndWriteAsync(mcp, "set_body_goal", new() { ["kind"] = "Maintain", ["targetWeightKg"] = 81m });
        using (JsonDocument goals = await JsonAsync(mcp, "get_body_goals", []))
        {
            JsonElement active = goals.RootElement.GetProperty("active");
            Assert.AreEqual("Maintain", active.GetProperty("kind").GetString());
            // The start weight is the newest check-in, not the oldest.
            Assert.AreEqual(81.1m, active.GetProperty("startWeightKg").GetDecimal());
        }

        CallToolResult strava = await CallAsync(mcp, "update_strava_settings", new() { ["exportCardio"] = true });
        Assert.IsTrue(strava.IsError);
        Assert.Contains("not connected", Text(strava));

        await using AppDbContext otherContext = PostgreSqlTestFixture.CreateContext(connectionString, other);
        Assert.AreEqual(99m, (await otherContext.DailyCheckIns.SingleAsync(TestContext.CancellationToken)).WeightKg);
        Assert.AreEqual(0, await otherContext.WaterIntakeDays.CountAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task WritesWaitForTheUpdatedAppAndRefuseDuringAHandover()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        CallToolResult noDevice = await CallAsync(mcp, "log_water", new() { ["addMl"] = 300 });
        Assert.IsTrue(noDevice.IsError);
        Assert.Contains("open the app once", Text(noDevice));

        Guid writer = await RegisterWriterAsync(appClient, SyncProtocol.ForeignMergeVersion - 1);
        CallToolResult oldApp = await CallAsync(mcp, "log_water", new() { ["addMl"] = 300 });
        Assert.IsTrue(oldApp.IsError);
        Assert.Contains("update the app", Text(oldApp));
        Assert.AreEqual(0, await ServerBatchesAsync(owner));

        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion, writer);
        (await WriteAsync(mcp, "log_water", new() { ["addMl"] = 300 })).Dispose();

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            context.SyncHandovers.Add(new SyncHandover
            {
                Id = Guid.NewGuid(),
                RequestId = Guid.NewGuid(),
                SourceClientId = writer,
                FrozenRevision = 1,
                CodeHash = new byte[32],
                ExpiresAtUtc = DateTime.UtcNow.AddMinutes(10),
                Status = SyncHandoverStatuses.Pending,
                CreatedAtUtc = DateTime.UtcNow,
            });
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        CallToolResult duringHandover = await CallAsync(mcp, "log_water", new() { ["addMl"] = 200 });
        Assert.IsTrue(duringHandover.IsError);
        Assert.Contains("moving Gainer to another phone", Text(duringHandover));
    }

    [TestMethod]
    public async Task PhoneDoesNotOverwriteAnAssistantChangeWhenItSendsAStaleDay()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        Guid phone = await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        Guid dayId = Guid.NewGuid();
        (Guid, string, decimal) banana = (Guid.NewGuid(), "Banane", 120m);
        (Guid, string, decimal) apple = (Guid.NewGuid(), "Apfel", 150m);

        // The phone creates the day (version 1); a lost response makes it send the create again: its own version is named.
        await ProcessAsync(owner, DayCommand(dayId, 0, phone, 1, banana));
        SyncMutationConflictException ownVersion = await Assert.ThrowsAsync<SyncMutationConflictException>(() =>
            ProcessAsync(owner, DayCommand(dayId, 0, phone, 2, banana)));
        Assert.AreEqual(1L, ownVersion.ServerVersion);

        // The assistant adds an entry (version 2); the phone's change on version 1 is rejected without a version.
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);
        (await WriteAsync(mcp, "log_food", new()
        {
            ["meal"] = "Breakfast",
            ["name"] = "Skyr",
            ["kcalPer100g"] = 65m,
            ["grams"] = 200m,
        })).Dispose();
        SyncMutationConflictException foreign = await Assert.ThrowsAsync<SyncMutationConflictException>(() =>
            ProcessAsync(owner, DayCommand(dayId, 1, phone, 3, banana, apple)));
        Assert.AreEqual("stale_base_version", foreign.Code);
        Assert.IsNull(foreign.ServerVersion);
        NutritionDaySnapshot stored = await DayAsync(owner, Today);
        Assert.AreSequenceEqual(
            PhoneAndAssistantEntries,
            stored.Entries.Select(entry => entry.ProductName).Order(StringComparer.Ordinal).ToArray());

        // After pulling and merging, the phone sends its entries and the assistant's on version 2.
        NutritionEntrySnapshot skyr = stored.Entries.Single(entry => entry.ProductName == "Skyr");
        await ProcessAsync(owner, DayCommand(dayId, 2, phone, 4, banana, apple, (skyr.EntryId, "Skyr", 200m)));
        Assert.AreSequenceEqual(
            MergedEntries,
            (await DayAsync(owner, Today)).Entries.Select(entry => entry.ProductName).Order(StringComparer.Ordinal).ToArray());
    }

    [TestMethod]
    public async Task ClientWithElicitationConfirmsThroughTheUser()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        string reply = "decline";
        string? asked = null;
        var options = new McpClientOptions
        {
            Handlers = new McpClientHandlers
            {
                ElicitationHandler = (request, _) =>
                {
                    asked = request?.Message;
                    return ValueTask.FromResult(reply.StartsWith("accept", StringComparison.Ordinal)
                        ? new ElicitResult
                        {
                            Action = "accept",
                            Content = new Dictionary<string, JsonElement> { ["confirm"] = JsonSerializer.SerializeToElement(reply == "accept") },
                        }
                        : new ElicitResult { Action = reply });
                },
            },
        };
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken, options);
        (await WriteAsync(mcp, "log_water", new() { ["addMl"] = 500 })).Dispose();

        using (JsonDocument declined = await JsonAsync(mcp, "log_water", new() { ["totalMl"] = 1000 }))
        {
            Assert.AreEqual("Declined", declined.RootElement.GetProperty("status").GetString());
            Assert.AreEqual(JsonValueKind.Null, declined.RootElement.GetProperty("confirmationToken").ValueKind);
        }

        Assert.Contains("1.000 ml", asked!);
        reply = "accept without confirm";
        using (JsonDocument withoutConfirm = await JsonAsync(mcp, "log_water", new() { ["totalMl"] = 1000 }))
        {
            Assert.AreEqual("Declined", withoutConfirm.RootElement.GetProperty("status").GetString());
        }

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        Assert.AreEqual(500, (await context.WaterIntakeDays.AsNoTracking().SingleAsync(TestContext.CancellationToken)).AmountMl);

        // A client that cannot show the question cancels it: the assistant gets the preview and token instead.
        reply = "cancel";
        string token;
        using (JsonDocument pending = await JsonAsync(mcp, "log_water", new() { ["totalMl"] = 1000 }))
        {
            Assert.AreEqual("ConfirmationRequired", pending.RootElement.GetProperty("status").GetString());
            Assert.Contains("1.000 ml", pending.RootElement.GetProperty("summary").GetString()!);
            token = pending.RootElement.GetProperty("confirmationToken").GetString()!;
        }

        Assert.AreEqual(500, (await context.WaterIntakeDays.AsNoTracking().SingleAsync(TestContext.CancellationToken)).AmountMl);
        (await WriteAsync(mcp, "log_water", new() { ["totalMl"] = 1000, ["confirmationToken"] = token })).Dispose();
        Assert.AreEqual(1000, (await context.WaterIntakeDays.AsNoTracking().SingleAsync(TestContext.CancellationToken)).AmountMl);

        reply = "accept";
        (await WriteAsync(mcp, "log_water", new() { ["totalMl"] = 1500 })).Dispose();
        Assert.AreEqual(1500, (await context.WaterIntakeDays.AsNoTracking().SingleAsync(TestContext.CancellationToken)).AmountMl);
    }

    [TestMethod]
    public async Task ConfirmationRoundTripWithoutAnswerFallsBackToToken()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        var wire = new ConfirmationWire { InnerHandler = app.GetTestServer().CreateHandler() };
        using var http = new HttpClient(wire) { BaseAddress = new Uri(BaseAddress) };
        http.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", tokens.AccessToken);
        bool agree = false;
        var options = new McpClientOptions
        {
            Handlers = new McpClientHandlers
            {
                ElicitationHandler = (_, _) => ValueTask.FromResult(agree
                    ? new ElicitResult
                    {
                        Action = "accept",
                        Content = new Dictionary<string, JsonElement> { ["confirm"] = JsonSerializer.SerializeToElement(true) },
                    }
                    : new ElicitResult { Action = "decline" }),
            },
        };
        await using McpClient mcp = await McpClient.CreateAsync(
            new HttpClientTransport(new HttpClientTransportOptions { Endpoint = new Uri(BaseAddress + "/api/v1/mcp") }, http, null, false),
            options,
            null,
            TestContext.CancellationToken);
        (await WriteAsync(mcp, "log_water", new() { ["addMl"] = 500 })).Dispose();
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner);

        // The client declines, but its retry carries no answer: preview and token, nothing saved.
        wire.DropAnswers = true;
        string token;
        using (JsonDocument unanswered = await JsonAsync(mcp, "log_water", new() { ["totalMl"] = 1000 }))
        {
            Assert.AreEqual("ConfirmationRequired", unanswered.RootElement.GetProperty("status").GetString());
            token = unanswered.RootElement.GetProperty("confirmationToken").GetString()!;
        }

        Assert.AreEqual(500, (await context.WaterIntakeDays.AsNoTracking().SingleAsync(TestContext.CancellationToken)).AmountMl);

        // The state of the question is no confirmation token: the server asks again, the client declines.
        wire.DropAnswers = false;
        Assert.IsNotNull(wire.LastState);
        using (JsonDocument stateAsToken = await JsonAsync(mcp, "log_water", new() { ["totalMl"] = 1000, ["confirmationToken"] = wire.LastState }))
        {
            Assert.AreEqual("Declined", stateAsToken.RootElement.GetProperty("status").GetString());
        }

        Assert.AreEqual(500, (await context.WaterIntakeDays.AsNoTracking().SingleAsync(TestContext.CancellationToken)).AmountMl);

        // An agreement that comes back with a state the server did not issue for this question saves nothing.
        agree = true;
        wire.ReplaceState = token;
        using (JsonDocument foreignState = await JsonAsync(mcp, "log_water", new() { ["totalMl"] = 1000 }))
        {
            Assert.AreEqual("ConfirmationRequired", foreignState.RootElement.GetProperty("status").GetString());
            Assert.Contains("abgelaufen oder passt nicht mehr", foreignState.RootElement.GetProperty("summary").GetString()!);
        }

        Assert.AreEqual(500, (await context.WaterIntakeDays.AsNoTracking().SingleAsync(TestContext.CancellationToken)).AmountMl);
        wire.ReplaceState = null;
        (await WriteAsync(mcp, "log_water", new() { ["totalMl"] = 1000, ["confirmationToken"] = token })).Dispose();
        Assert.AreEqual(1000, (await context.WaterIntakeDays.AsNoTracking().SingleAsync(TestContext.CancellationToken)).AmountMl);
    }

    /// <summary>
    /// Reads the request state of each MCP response and changes retried requests: while <see cref="DropAnswers"/> is
    /// set it removes the answers, as a client does that retries without answering; <see cref="ReplaceState"/> replaces
    /// the state the client sends back.
    /// </summary>
    private sealed partial class ConfirmationWire : DelegatingHandler
    {
        public bool DropAnswers { get; set; }

        public string? ReplaceState { get; set; }

        public string? LastState { get; private set; }

        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            if ((DropAnswers || ReplaceState is not null) && request.Method == HttpMethod.Post && request.Content is { } content &&
                JsonNode.Parse(await content.ReadAsStringAsync(cancellationToken)) is JsonObject message &&
                message["params"] is JsonObject parameters && parameters.ContainsKey("requestState"))
            {
                if (DropAnswers)
                {
                    parameters.Remove("inputResponses");
                }

                if (ReplaceState is not null)
                {
                    parameters["requestState"] = ReplaceState;
                }

                var changed = new StringContent(message.ToJsonString(), Encoding.UTF8);
                changed.Headers.ContentType = content.Headers.ContentType;
                request.Content = changed;
            }

            HttpResponseMessage response = await base.SendAsync(request, cancellationToken);
            if (request.Method != HttpMethod.Post)
            {
                return response;
            }

            string body = await response.Content.ReadAsStringAsync(cancellationToken);
            if (RequestState().Match(body) is { Success: true } match)
            {
                LastState = match.Groups[1].Value;
            }

            var copy = new StringContent(body, Encoding.UTF8);
            copy.Headers.ContentType = response.Content.Headers.ContentType;
            response.Content = copy;
            return response;
        }

        [GeneratedRegex("\"requestState\":\"([^\"]+)\"", RegexOptions.None, 1000)]
        private static partial Regex RequestState();
    }

    private async Task<OAuthTokens> ConnectWithScopeAsync(WebApplication app, SoftwarePasskeyAuthenticator authenticator, bool allowWrite)
    {
        using HttpClient anonymous = CreateClient(app);
        string clientId = await RegisterAsync(anonymous, TestContext.CancellationToken);
        string verifier = NewVerifier();
        string url = QueryHelpers.AddQueryString(
            AuthorizeUrl(clientId, RedirectUri, Challenge(verifier)), "scope", ConnectorAuthorization.SupportedScopes);
        using HttpResponseMessage page = await anonymous.GetAsync(url, TestContext.CancellationToken);
        string html = await page.Content.ReadAsStringAsync(TestContext.CancellationToken);
        Assert.Contains("id=\"allow-write\"", html);
        string request = ProtectedRequest(html);
        using HttpResponseMessage optionsResponse = await anonymous.PostAsync("/api/v1/auth/passkeys/request-options", content: null, TestContext.CancellationToken);
        PasskeyOptionsResponse passkeyOptions = (await optionsResponse.Content.ReadFromJsonAsync<PasskeyOptionsResponse>(TestContext.CancellationToken))!;
        using HttpResponseMessage approved = await anonymous.PostAsJsonAsync(
            "/api/v1/oauth/authorize/approve",
            new { request, state = passkeyOptions.State, credentialJson = authenticator.SignIn(passkeyOptions.OptionsJson), allowWrite },
            TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.OK, approved.StatusCode, await approved.Content.ReadAsStringAsync(TestContext.CancellationToken));
        using JsonDocument body = JsonDocument.Parse(await approved.Content.ReadAsStringAsync(TestContext.CancellationToken));
        string code = Query(new Uri(body.RootElement.GetProperty("redirectUri").GetString()!))["code"]!;
        using HttpResponseMessage response = await anonymous.PostAsync("/api/v1/oauth/token", CodeForm(clientId, code, verifier), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.OK, response.StatusCode);
        OAuthTokens tokens = (await response.Content.ReadFromJsonAsync<OAuthTokens>(TestContext.CancellationToken))!;

        // A refresh keeps the permission.
        using HttpResponseMessage refreshed = await anonymous.PostAsync("/api/v1/oauth/token", Form(
            ("grant_type", "refresh_token"), ("client_id", clientId), ("refresh_token", tokens.RefreshToken)), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.OK, refreshed.StatusCode);
        OAuthTokens renewed = (await refreshed.Content.ReadFromJsonAsync<OAuthTokens>(TestContext.CancellationToken))!;
        Assert.AreEqual(tokens.Scope, renewed.Scope);
        return renewed;
    }

    /// <summary>Registers the app installation as active writer with the given sync protocol.</summary>
    private async Task<Guid> RegisterWriterAsync(HttpClient appClient, int protocol, Guid? clientId = null)
    {
        Guid id = clientId ?? Guid.NewGuid();
        using HttpResponseMessage response = await appClient.PutAsJsonAsync(
            $"/api/v1/sync/clients/{id}",
            new RegisterSyncClientRequest(id, "iPhone", protocol, true),
            TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.OK, response.StatusCode, await response.Content.ReadAsStringAsync(TestContext.CancellationToken));
        return id;
    }

    /// <summary>Calls a write tool and expects it to have saved.</summary>
    private async Task<JsonDocument> WriteAsync(McpClient mcp, string tool, Dictionary<string, object?> arguments)
    {
        JsonDocument result = await JsonAsync(mcp, tool, arguments);
        Assert.AreEqual("Done", result.RootElement.GetProperty("status").GetString(), $"{tool}: {result.RootElement.GetRawText()}");
        return result;
    }

    private async Task<string> ConfirmationQuestionAsync(McpClient mcp, string tool, Dictionary<string, object?> arguments)
    {
        using JsonDocument pending = await JsonAsync(mcp, tool, arguments);
        Assert.AreEqual("ConfirmationRequired", pending.RootElement.GetProperty("status").GetString());
        return pending.RootElement.GetProperty("summary").GetString()!;
    }

    private async Task<string> ConfirmationTokenAsync(McpClient mcp, string tool, Dictionary<string, object?> arguments)
    {
        using JsonDocument pending = await JsonAsync(mcp, tool, arguments);
        Assert.AreEqual("ConfirmationRequired", pending.RootElement.GetProperty("status").GetString(), $"{tool}: {pending.RootElement.GetRawText()}");
        Assert.IsFalse(string.IsNullOrWhiteSpace(pending.RootElement.GetProperty("summary").GetString()));
        return pending.RootElement.GetProperty("confirmationToken").GetString()!;
    }

    /// <summary>First call returns a preview and changes nothing; the call with its token saves.</summary>
    private async Task ConfirmAndWriteAsync(McpClient mcp, string tool, Dictionary<string, object?> arguments)
    {
        string token = await ConfirmationTokenAsync(mcp, tool, arguments);
        (await WriteAsync(mcp, tool, new Dictionary<string, object?>(arguments) { ["confirmationToken"] = token })).Dispose();
    }

    private async Task<Guid> SeedMealAsync(Guid userId, string name, string? preparationNotes = null)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        Guid mealId = Guid.NewGuid();
        await new ReusableMealMutationHandler(context, new CurrentUser(userId), TimeProvider.System).SaveAsync(
            SaveReusableMealMutation.Create(
                MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
                mealId,
                0,
                ReusableMealDraft.Create(name, null, 1m,
                [
                    ReusableMealComponentDraft.Create(Guid.NewGuid(), 0, "Haferflocken", 50m, new NutritionPer100Grams(370m, 13m, 59m, 7m)),
                    ReusableMealComponentDraft.Create(Guid.NewGuid(), 1, "Milch", 200m, new NutritionPer100Grams(64m, 3.4m, 4.8m, 3.5m)),
                ], preparationNotes)),
            TestContext.CancellationToken);
        return mealId;
    }

    private async Task SeedRecentDayAsync(Guid userId, DateOnly date, params NutritionEntry[] entries)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        DateTime now = DateTime.UtcNow;
        var day = new NutritionDay { Id = Guid.NewGuid(), LocalDate = date, CreatedAtUtc = now, UpdatedAtUtc = now, Version = 1 };
        foreach (NutritionEntry entry in entries)
        {
            day.Entries.Add(entry);
        }

        context.NutritionDays.Add(day);
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    private static NutritionEntry RecentEntry(
        MealType meal, int position, string name, decimal grams, decimal? pieceGrams = null, decimal? pieces = null) => new()
        {
            Id = Guid.NewGuid(),
            Meal = meal,
            Position = position,
            ProductName = name,
            AmountGrams = grams,
            PieceGrams = pieceGrams,
            PieceCount = pieces,
            Kilocalories = grams,
            BasisGrams = 100m,
            KilocaloriesPerBasis = 100m,
        };

    private async Task<NutritionDaySnapshot> DayAsync(Guid userId, DateOnly date) =>
        await DayOrNullAsync(userId, date) ?? throw new AssertFailedException($"No nutrition day on {date}.");

    private async Task<NutritionDaySnapshot?> DayOrNullAsync(Guid userId, DateOnly date)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return await new NutritionQueries(context).GetDayAsync(date, TestContext.CancellationToken);
    }

    private async Task<int> ServerBatchesAsync(Guid userId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return await context.ChangeBatches.CountAsync(batch => batch.MutationId == null, TestContext.CancellationToken);
    }

    private async Task<int> CountAsync<TEntity>(Guid userId)
        where TEntity : class
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return await context.Set<TEntity>().CountAsync(TestContext.CancellationToken);
    }

    private static async Task<Guid> UserIdAsync(WebApplication app, string email)
    {
        await using Microsoft.Extensions.DependencyInjection.AsyncServiceScope scope =
            Microsoft.Extensions.DependencyInjection.ServiceProviderServiceExtensions.CreateAsyncScope(app.Services);
        var users = Microsoft.Extensions.DependencyInjection.ServiceProviderServiceExtensions
            .GetRequiredService<Microsoft.AspNetCore.Identity.UserManager<AppUser>>(scope.ServiceProvider);
        return (await users.FindByEmailAsync(email))!.Id;
    }

    private async Task ProcessAsync(Guid userId, ProcessSyncMutationCommand command)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var user = new CurrentUser(userId);
        _ = await new SyncMutationProcessor(context, user, new SyncMutationExecutor(context, user, TimeProvider.System), TimeProvider.System)
            .ProcessAsync(command, TestContext.CancellationToken);
    }

    private static ProcessSyncMutationCommand DayCommand(
        Guid dayId, long baseVersion, Guid client, long sequence, params (Guid Id, string Name, decimal Grams)[] entries) => new(
            Guid.NewGuid(),
            new CanonicalMutationContent(
                SyncProtocol.CurrentVersion,
                client,
                sequence,
                "saveNutritionDay",
                [new CanonicalResourceVersion("NutritionDay", dayId, baseVersion)],
                null,
                JsonSerializer.SerializeToElement(new
                {
                    nutritionDayId = dayId,
                    localDate = Today,
                    baseVersion,
                    entries = entries.Select((entry, position) => new
                    {
                        entryId = entry.Id,
                        meal = "Breakfast",
                        position,
                        productName = entry.Name,
                        amountGrams = entry.Grams,
                        kilocaloriesPer100Grams = 100m,
                    }).ToArray(),
                }, SyncJson)));

    /// <summary>A food catalog with one product, so tools that use the catalog run without network.</summary>
    private sealed class FakeFoodCatalog : IExternalFoodCatalog
    {
        public const string Barcode = "4000000000017";

        private static readonly FoodCatalogProduct Skyr = new(
            Barcode, "Skyr Natur", "Testmolkerei", 100m, new NutritionPer100Grams(63m, 11m, 4m, 0.2m),
            [], DateTime.UtcNow, false, ServingGrams: 150m);

        public Task<FoodCatalogProduct> GetByBarcodeAsync(string barcode, CancellationToken cancellationToken = default) =>
            barcode == Barcode
                ? Task.FromResult(Skyr)
                : throw new FoodCatalogException("product_not_found", "Not found.", isTemporary: false);

        public Task<FoodCatalogSearchResult> SearchAsync(
            string query, int page, int pageSize, CancellationToken cancellationToken = default) =>
            Task.FromResult(new FoodCatalogSearchResult(
                query.Contains("skyr", StringComparison.OrdinalIgnoreCase) ? [Skyr] : [], page, false));
    }
}
