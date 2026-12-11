using System.Text.Json;
using Gainer.Core.Nutrition;
using Gainer.Core.Sharing;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>Share links through MCP: confirmation before publishing, own links only, hidden without write permission.</summary>
public sealed partial class ConnectorFlowTests
{
    private const string CreateShareLinkTool = "create_share_link";
    private const string ListShareLinksTool = "list_share_links";
    private const string RevokeShareLinkTool = "revoke_share_link";

    [TestMethod]
    public async Task ShareLinksNeedConfirmationAndStayWithTheirAccount()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        await CreateUserAsync(app, "other@example.test");
        (Guid exerciseId, string exerciseName) = await BaseStrengthExerciseAsync(owner);
        Guid workout = await SeedStrengthWorkoutAsync(owner, "Push A", Started, null,
            (exerciseId, exerciseName, [("normal", 80m, 8), ("normal", 80m, 8)]));
        await using McpClient mcp = await ConnectedAsync(app, "owner@example.test", allowWrite: true);

        // A day without anything has its own code and needs no confirmation: nothing would be published.
        CallToolResult emptyDay = await CallAsync(mcp, CreateShareLinkTool, new()
        {
            ["kind"] = "day",
            ["date"] = DateOnly.FromDateTime(Started).AddDays(-30).ToString("O"),
        });
        Assert.IsTrue(emptyDay.IsError);
        Assert.Contains(ShareLinkException.EmptyDay, Text(emptyDay));
        Assert.Contains("nothing to share", Text(emptyDay));

        Dictionary<string, object?> arguments = new()
        {
            ["kind"] = "workout",
            ["workoutId"] = workout,
            ["expiresInDays"] = 7,
        };
        string question = await ConfirmationQuestionAsync(mcp, CreateShareLinkTool, arguments);
        Assert.Contains("Art: Krafttraining", question);
        Assert.Contains("Titel: Push A", question);
        Assert.Contains("Ausgeblendet: Notizen, Körpergewicht", question);
        Assert.Contains("Gültig bis ", question);
        Assert.Contains("Öffentlich für alle mit dem Link", question);
        Assert.AreEqual(0, await CountAsync<ShareLink>(owner));

        string token = await ConfirmationTokenAsync(mcp, CreateShareLinkTool, arguments);
        string url;
        Guid linkId;
        using (JsonDocument created = await WriteAsync(mcp, CreateShareLinkTool, new(arguments) { ["confirmationToken"] = token }))
        {
            JsonElement result = created.RootElement.GetProperty("result");
            url = result.GetProperty("url").GetString()!;
            linkId = result.GetProperty("id").GetGuid();
            Assert.MatchesRegex("^https://gainer\\.markfort\\.xyz/s/[A-Za-z0-9_-]{22}$", url);
            Assert.Contains(url, created.RootElement.GetProperty("summary").GetString()!);
        }

        using (JsonDocument listed = await JsonAsync(mcp, ListShareLinksTool, []))
        {
            JsonElement link = listed.RootElement.GetProperty("links").EnumerateArray().Single();
            Assert.AreEqual(linkId, link.GetProperty("id").GetGuid());
            Assert.AreEqual("workout", link.GetProperty("kind").GetString());
            Assert.DoesNotContain(url[^22..], listed.RootElement.GetRawText());
        }

        await using (McpClient other = await ConnectedAsync(app, "other@example.test", allowWrite: true))
        {
            using (JsonDocument foreignList = await JsonAsync(other, ListShareLinksTool, []))
            {
                Assert.AreEqual(0, foreignList.RootElement.GetProperty("links").GetArrayLength());
            }

            CallToolResult foreignRevoke = await CallAsync(other, RevokeShareLinkTool, new() { ["linkId"] = linkId });
            Assert.IsTrue(foreignRevoke.IsError);
            Assert.Contains("Not found", Text(foreignRevoke));
            CallToolResult foreignCreate = await CallAsync(other, CreateShareLinkTool, arguments);
            Assert.IsTrue(foreignCreate.IsError);
            Assert.Contains(ShareLinkException.NotFound, Text(foreignCreate));
        }

        Assert.AreEqual(1, await CountAsync<ShareLink>(owner));
        Dictionary<string, object?> revoke = new() { ["linkId"] = linkId };
        Assert.Contains("Push A", await ConfirmationQuestionAsync(mcp, RevokeShareLinkTool, revoke));
        Assert.AreEqual(1, await CountAsync<ShareLink>(owner));
        await ConfirmAndWriteAsync(mcp, RevokeShareLinkTool, revoke);
        Assert.AreEqual(0, await CountAsync<ShareLink>(owner));
    }

    [TestMethod]
    public async Task ShareLinkOfADayNamesMacroTargetsHiddenWithoutBodyWeight()
    {
        // A calculated target's macro targets follow the body weight and stay out without it; a manual one keeps them (#931).
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        DateOnly day = DateOnly.FromDateTime(Started);
        await SeedTargetDayAsync(owner, day, NutritionTargetOrigin.Calculated);
        await SeedTargetDayAsync(other, day, NutritionTargetOrigin.Manual);
        await using McpClient mcp = await ConnectedAsync(app, "owner@example.test", allowWrite: true);

        Dictionary<string, object?> arguments = new() { ["kind"] = "day", ["date"] = day.ToString("O") };
        string question = await ConfirmationQuestionAsync(mcp, CreateShareLinkTool, arguments);
        Assert.Contains("Ausgeblendet: Notizen, Körpergewicht, Makroziele.", question);
        string withBodyWeight = await ConfirmationQuestionAsync(mcp, CreateShareLinkTool, new(arguments) { ["includeBodyWeight"] = true });
        Assert.DoesNotContain("Makroziele", withBodyWeight);
        string description = (await mcp.ListToolsAsync(cancellationToken: TestContext.CancellationToken))
            .Single(tool => tool.Name == CreateShareLinkTool).Description;
        Assert.Contains("the macro targets of a calculated target only with includeBodyWeight", description);

        await ConfirmAndWriteAsync(mcp, CreateShareLinkTool, arguments);
        string snapshot;
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            snapshot = await context.ShareLinks.Select(link => link.Snapshot).SingleAsync(TestContext.CancellationToken);
        }

        using (JsonDocument shared = JsonDocument.Parse(snapshot))
        {
            JsonElement target = shared.RootElement.GetProperty("day").GetProperty("target");
            Assert.AreEqual(2000m, target.GetProperty("kcal").GetDecimal());
            Assert.IsFalse(target.TryGetProperty("proteinGrams", out _));
            Assert.IsFalse(target.TryGetProperty("fatGrams", out _));
        }

        await using McpClient otherMcp = await ConnectedAsync(app, "other@example.test", allowWrite: true);
        string otherQuestion = await ConfirmationQuestionAsync(otherMcp, CreateShareLinkTool, arguments);
        Assert.Contains("Ausgeblendet: Notizen, Körpergewicht.", otherQuestion);
        using (JsonDocument foreignList = await JsonAsync(otherMcp, ListShareLinksTool, []))
        {
            Assert.AreEqual(0, foreignList.RootElement.GetProperty("links").GetArrayLength());
        }
    }

    /// <summary>A target of 2,000 kcal with 180 g protein, 158 g carbohydrates and 72 g fat, and one entry on the day.</summary>
    private async Task SeedTargetDayAsync(Guid userId, DateOnly day, NutritionTargetOrigin origin)
    {
        DateTime now = DateTime.UtcNow;
        bool calculated = origin == NutritionTargetOrigin.Calculated;
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var schedule = new NutritionTargetSchedule { Id = Guid.NewGuid(), CreatedAtUtc = now, UpdatedAtUtc = now, Version = 1 };
        schedule.Versions.Add(new NutritionTargetVersion
        {
            Id = Guid.NewGuid(),
            NutritionTargetScheduleId = schedule.Id,
            EffectiveFrom = day.AddDays(-7),
            Name = "Ziel",
            Category = NutritionGoalCategory.Custom,
            InputMode = NutritionTargetInputMode.Grams,
            Kilocalories = 2000m,
            ProteinGrams = 180m,
            CarbohydrateGrams = 158m,
            FatGrams = 72m,
            Origin = origin,
            AlgorithmVersion = calculated ? EnergyCalculator.AlgorithmVersion : null,
            Reason = calculated ? "Mifflin-St Jeor" : null,
            Derivation = calculated ? """{"results":{"bmrKcal":1850,"tdeeKcal":2500}}""" : null,
        });
        context.NutritionTargetSchedules.Add(schedule);
        context.NutritionDays.Add(NutritionDayWith(day, 1800m, null, now));
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    [TestMethod]
    public async Task ShareLinkNamesHeartRateAndSharesTheFiguresOfTheWorkoutSummary()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        (Guid exerciseId, string exerciseName) = await BaseStrengthExerciseAsync(owner);
        Guid workout = await SeedStrengthWorkoutAsync(owner, "Push A", Started, null,
            (exerciseId, exerciseName, [("warmup", 40m, 10), ("normal", 80m, 8), ("normal", 80m, 8), ("normal", 80m, 7)]));
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            await ShareLinkTestHost.AddHeartRateAsync(context, workout, [(300, 110), (600, 150), (730, 171), (760, 160)]);
        }

        (Guid otherExercise, string otherName) = await BaseStrengthExerciseAsync(other);
        Guid foreign = await SeedStrengthWorkoutAsync(other, "Fremdtraining", Started, null,
            (otherExercise, otherName, [("normal", 100m, 5)]));
        await using McpClient mcp = await ConnectedAsync(app, "owner@example.test", allowWrite: true);

        Dictionary<string, object?> withHeartRate = new() { ["kind"] = "workout", ["workoutId"] = workout };
        string question = await ConfirmationQuestionAsync(mcp, CreateShareLinkTool, withHeartRate);
        Assert.Contains("Enthalten: Sätze, Gewichte, Muskelübersicht, Vergleich, Energie, Puls.", question);
        // The workout's 295 kcal are estimated (met) and would reveal the hidden body weight (#930).
        Assert.Contains("Ausgeblendet: Notizen, Körpergewicht, geschätzte Energie.", question);

        Dictionary<string, object?> withoutHeartRate = new(withHeartRate) { ["includeHeartRate"] = false };
        string hiddenQuestion = await ConfirmationQuestionAsync(mcp, CreateShareLinkTool, withoutHeartRate);
        Assert.Contains("Ausgeblendet: Notizen, Körpergewicht, geschätzte Energie, Puls.", hiddenQuestion);
        Assert.DoesNotContain("Vergleich, Energie, Puls", hiddenQuestion);

        string withBodyWeight = await ConfirmationQuestionAsync(mcp, CreateShareLinkTool, new(withHeartRate) { ["includeBodyWeight"] = true });
        Assert.Contains("Ausgeblendet: Notizen.", withBodyWeight);
        Assert.DoesNotContain("geschätzte Energie", withBodyWeight);
        string description = (await mcp.ListToolsAsync(cancellationToken: TestContext.CancellationToken))
            .Single(tool => tool.Name == CreateShareLinkTool).Description;
        Assert.Contains("an estimate only with includeBodyWeight because it reveals the body weight", description);
        Assert.Contains("measured or entered energy (never an estimate)", description);

        // A token confirmed for the summary with heart rate does not publish the one without.
        string mismatchToken = await ConfirmationTokenAsync(mcp, CreateShareLinkTool, withHeartRate);
        using (JsonDocument mismatch = await JsonAsync(mcp, CreateShareLinkTool, new(withoutHeartRate) { ["confirmationToken"] = mismatchToken }))
        {
            Assert.AreEqual("ConfirmationRequired", mismatch.RootElement.GetProperty("status").GetString());
        }

        Assert.AreEqual(0, await CountAsync<ShareLink>(owner));
        string token = await ConfirmationTokenAsync(mcp, CreateShareLinkTool, withHeartRate);

        Guid linkId;
        using (JsonDocument created = await WriteAsync(mcp, CreateShareLinkTool, new(withHeartRate) { ["confirmationToken"] = token }))
        {
            linkId = created.RootElement.GetProperty("result").GetProperty("id").GetGuid();
        }

        using (JsonDocument listed = await JsonAsync(mcp, ListShareLinksTool, []))
        {
            JsonElement link = listed.RootElement.GetProperty("links").EnumerateArray().Single();
            Assert.IsTrue(link.GetProperty("include").GetProperty("heartRate").GetBoolean());
        }

        string snapshot;
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            snapshot = await context.ShareLinks.Where(link => link.Id == linkId).Select(link => link.Snapshot).SingleAsync(TestContext.CancellationToken);
        }

        using JsonDocument shared = JsonDocument.Parse(snapshot);
        JsonElement sharedWorkout = shared.RootElement.GetProperty("workouts")[0];
        JsonElement heartRate = sharedWorkout.GetProperty("heartRate");
        JsonElement sharedExercise = sharedWorkout.GetProperty("exercises")[0].GetProperty("heartRate");
        using (JsonDocument summary = await JsonAsync(mcp, "get_workout_summary", new() { ["workoutId"] = workout }))
        {
            JsonElement root = summary.RootElement;
            Assert.AreEqual(root.GetProperty("averageHeartRateBpm").GetInt32(), heartRate.GetProperty("averageBpm").GetInt32());
            Assert.AreEqual(root.GetProperty("maxHeartRateBpm").GetInt32(), heartRate.GetProperty("maximumBpm").GetInt32());
            JsonElement exercise = root.GetProperty("exerciseHeartRates").EnumerateArray().Single();
            Assert.AreEqual(exercise.GetProperty("averagePeakHeartRateBpm").GetInt32(), sharedExercise.GetProperty("averagePeakBpm").GetInt32());
            Assert.AreEqual(exercise.GetProperty("averageHeartRateRecovery60Bpm").GetInt32(), sharedExercise.GetProperty("averageRecovery60Bpm").GetInt32());
            Assert.AreEqual("met", root.GetProperty("energyMethod").GetString());
            Assert.IsFalse(sharedWorkout.TryGetProperty("energy", out _), "an estimate without body weight is not shared");
            Assert.IsTrue(sharedWorkout.GetProperty("energyHidden").GetBoolean());
            Assert.DoesNotContain("\"kcal\":", snapshot);
        }

        Assert.IsTrue(sharedWorkout.GetProperty("exercises")[0].GetProperty("sets")[2].GetProperty("heartRate").GetProperty("shortRest").GetBoolean(),
            "the second working set was followed by the third after 30 s");

        // Confirmed with the switch off, the link stores heart rate as off and its page shows none.
        await ConfirmAndWriteAsync(mcp, CreateShareLinkTool, withoutHeartRate);
        using (JsonDocument listed = await JsonAsync(mcp, ListShareLinksTool, []))
        {
            JsonElement[] links = listed.RootElement.GetProperty("links").EnumerateArray().ToArray();
            Assert.HasCount(2, links);
            Assert.IsFalse(links.Single(link => link.GetProperty("id").GetGuid() != linkId)
                .GetProperty("include").GetProperty("heartRate").GetBoolean());
        }

        await using McpClient otherMcp = await ConnectedAsync(app, "other@example.test", allowWrite: true);
        using (JsonDocument foreignList = await JsonAsync(otherMcp, ListShareLinksTool, []))
        {
            Assert.AreEqual(0, foreignList.RootElement.GetProperty("links").GetArrayLength());
        }

        CallToolResult foreignShare = await CallAsync(otherMcp, CreateShareLinkTool, withHeartRate);
        Assert.IsTrue(foreignShare.IsError);
        Assert.Contains(ShareLinkException.NotFound, Text(foreignShare));
        Dictionary<string, object?> ownForeign = new() { ["kind"] = "workout", ["workoutId"] = foreign };
        Assert.Contains("Ausgeblendet: Notizen, Körpergewicht.", await ConfirmationQuestionAsync(otherMcp, CreateShareLinkTool, ownForeign),
            "the other account's workout has no heart rate series, so the switch is not named");
    }

    [TestMethod]
    public async Task WeekAndMonthShareLinksNeedConfirmationAndCountOnlyOwnData()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        DateOnly monday = Gainer.Core.Sharing.SharePeriods.Monday(Today).AddDays(-7);
        DateOnly lastMonth = new DateOnly(Today.Year, Today.Month, 1).AddMonths(-1);
        DateOnly foreignMonth = lastMonth.AddMonths(-1);
        (Guid exerciseId, string exerciseName) = await BaseStrengthExerciseAsync(owner);
        await SeedStrengthWorkoutAsync(owner, "Push A", monday.AddDays(1).ToDateTime(new TimeOnly(17, 0), DateTimeKind.Utc), null,
            (exerciseId, exerciseName, [("normal", 80m, 8)]));
        await SeedStrengthWorkoutAsync(owner, "Push A", lastMonth.AddDays(3).ToDateTime(new TimeOnly(17, 0), DateTimeKind.Utc), null,
            (exerciseId, exerciseName, [("normal", 80m, 8)]));
        (Guid otherExercise, string otherName) = await BaseStrengthExerciseAsync(other);
        await SeedStrengthWorkoutAsync(other, "Fremdtraining", foreignMonth.AddDays(3).ToDateTime(new TimeOnly(17, 0), DateTimeKind.Utc), null,
            (otherExercise, otherName, [("normal", 100m, 5)]));
        await using McpClient mcp = await ConnectedAsync(app, "owner@example.test", allowWrite: true);

        // The other account's month is empty for the owner: nothing would be published, so no confirmation.
        CallToolResult foreign = await CallAsync(mcp, CreateShareLinkTool, new()
        {
            ["kind"] = "month",
            ["date"] = foreignMonth.ToString("O"),
        });
        Assert.IsTrue(foreign.IsError);
        Assert.Contains(ShareLinkException.EmptyPeriod, Text(foreign));

        CallToolResult running = await CallAsync(mcp, CreateShareLinkTool, new()
        {
            ["kind"] = "week",
            ["date"] = monday.AddDays(7).ToString("O"),
        });
        Assert.IsTrue(running.IsError);
        Assert.Contains(ShareLinkException.Invalid, Text(running));

        Dictionary<string, object?> week = new()
        {
            ["kind"] = "week",
            ["date"] = monday.ToString("O"),
            ["includeNotes"] = true,
            ["includeMeals"] = false,
        };
        string question = await ConfirmationQuestionAsync(mcp, CreateShareLinkTool, week);
        Assert.Contains("Art: Woche", question);
        Assert.Contains("Titel: KW ", question);
        Assert.Contains("Ausgeblendet: Eiweißquellen, Körpergewicht", question);
        Assert.DoesNotContain("Notizen", question);
        Assert.AreEqual(0, await CountAsync<ShareLink>(owner));

        string token = await ConfirmationTokenAsync(mcp, CreateShareLinkTool, week);
        using (JsonDocument created = await WriteAsync(mcp, CreateShareLinkTool, new(week) { ["confirmationToken"] = token }))
        {
            Assert.StartsWith("KW ", created.RootElement.GetProperty("result").GetProperty("title").GetString()!);
        }

        using (JsonDocument listed = await JsonAsync(mcp, ListShareLinksTool, []))
        {
            JsonElement link = listed.RootElement.GetProperty("links").EnumerateArray().Single();
            Assert.AreEqual("week", link.GetProperty("kind").GetString());
            Assert.AreEqual(monday.ToString("O"), link.GetProperty("date").GetString());
            Assert.IsFalse(link.GetProperty("include").GetProperty("notes").GetBoolean());
            Assert.IsFalse(link.GetProperty("include").GetProperty("meals").GetBoolean());
        }

        Dictionary<string, object?> month = new() { ["kind"] = "month", ["date"] = lastMonth.ToString("O") };
        string monthQuestion = await ConfirmationQuestionAsync(mcp, CreateShareLinkTool, month);
        Assert.Contains("Art: Monat", monthQuestion);
        Assert.Contains("Eiweißquellen", monthQuestion);
        await ConfirmAndWriteAsync(mcp, CreateShareLinkTool, month);
        Assert.AreEqual(2, await CountAsync<ShareLink>(owner));
        Assert.AreEqual(0, await CountAsync<ShareLink>(other));
    }

    [TestMethod]
    public async Task ReadOnlyConnectionListsShareLinksButCannotCreateOrEndThem()
    {
        await using WebApplication app = await CreateApplicationAsync();
        await CreateUserAsync(app, "owner@example.test");
        await using McpClient mcp = await ConnectedAsync(app, "owner@example.test", allowWrite: false);

        string[] tools = (await mcp.ListToolsAsync(cancellationToken: TestContext.CancellationToken))
            .Select(tool => tool.Name)
            .ToArray();

        Assert.Contains(ListShareLinksTool, tools);
        Assert.DoesNotContain(CreateShareLinkTool, tools);
        Assert.DoesNotContain(RevokeShareLinkTool, tools);
        McpClientTool list = (await mcp.ListToolsAsync(cancellationToken: TestContext.CancellationToken))
            .Single(tool => tool.Name == ListShareLinksTool);
        Assert.IsTrue(list.ProtocolTool.Annotations?.ReadOnlyHint ?? false);
    }

    private async Task<McpClient> ConnectedAsync(WebApplication app, string email, bool allowWrite)
    {
        var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync(email, Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite);
        authenticator.Dispose();
        return await ConnectMcpAsync(app, tokens.AccessToken);
    }
}
