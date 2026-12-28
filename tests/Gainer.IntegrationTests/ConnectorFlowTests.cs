using System.Globalization;
using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.RegularExpressions;
using Gainer.Api.Composition;
using Gainer.Api.Mcp;
using Gainer.Api.Security;
using Gainer.Contracts.Security;
using Gainer.Core.BodyTracking;
using Gainer.Core.Nutrition;
using Gainer.Core.Mutations;
using Gainer.Core.Security;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.TestHost;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using ModelContextProtocol.Client;
using ModelContextProtocol.Extensions.Skills;
using ModelContextProtocol.Protocol;
using static Gainer.IntegrationTests.ConnectorOAuthEndpointTests;

namespace Gainer.IntegrationTests;

/// <summary>Connecting an assistant end to end: consent with a passkey, tokens, MCP tools and revocation.</summary>
[TestClass]
public sealed partial class ConnectorFlowTests
{
    private const string BaseAddress = "https://gainer.markfort.xyz";
    private const string Password = "Correct-horse-42!";
    // Relative to today, so period-based tools (overview, 7-day figures) keep finding the seeded data.
    private static readonly DateTime Started = DateTime.UtcNow.Date.AddDays(-1).AddHours(7);
    private static readonly DateOnly Today = DateOnly.FromDateTime(
        TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, Gainer.Core.Insights.LocalDays.Default));
    private static readonly string[] ExpectedPlanNames = ["Plan Eigen", "Altplan Eigen"];
    private static readonly string[] AllRegionKeys = ["chest", "back", "shoulders", "arms", "legs", "core"];
    private static readonly string[] PressRegionKeys = ["chest", "shoulders", "arms"];
    private static readonly int[] ExpectedHeartRate = [0, 120, 130, 140];
    private static readonly int[] ExpectedRrIntervals = [500, 510];
    private static readonly int[] ExpectedWater = [2000, 1500];
    private static readonly string[] ExpectedTools =
    [
        "get_overview", "list_workouts", "get_workout", "search_exercises", "get_exercise_progress",
        "get_body_goals", "list_check_ins", "get_recovery", "list_body_measurements", "get_nutrition_days", "get_nutrition_targets", "list_saved_meals",
        "get_strava_status", "list_training_plans", "get_training_plan", "get_workout_summary",
        "list_cardio_sessions", "get_cardio_session", "get_water", "list_day_templates", "get_training_trends",
        "get_training_heatmap", "get_muscle_volume", "get_nutrition_averages", "get_training_schedule",
        "get_training_today", "get_training_analysis", "get_exercise_context", "get_exercise_alternatives",
        "search_mobility_exercises",
        "search_foods", "get_food_by_barcode", "list_recent_foods", "get_profile", "preview_nutrition_targets",
        "get_user_memory", "get_energy_expenditure", "get_training_rest_settings", "get_caffeine", "get_week_review",
        "get_caffeine_timeline", "list_saved_foods", FeedbackTool, "list_share_links", "list_cardio_templates",
    ];
    private static readonly string[] ExpectedSkills =
    [
        GainerMcpGuidance.PrinciplesSkill, "training-program-design", "training-progression-recovery",
        "nutrition-energy-macros", "supplement-evidence", "protein-quality-and-diets", "salt-and-hydration",
        "training-plan-builder", "personal-goal",
    ];
    private static readonly string[] ExpectedReadOnlyUsage = ["mcp get_water ok 1", "mcp log_water error 1", "mcp unknown error 1"];
    private static readonly decimal[] ExpectedQuartiles = [67.5m, 75m, 82.5m];
    private static readonly decimal[] OwnKilocalories = [2100m, 1700m, 2500m];
    private static readonly decimal[] ForeignKilocalories = [9999m];
    private readonly List<string> keyRingPaths = [];
    private string connectionString = string.Empty;

    [TestCleanup]
    public void DeleteKeyRings()
    {
        foreach (string path in keyRingPaths.Where(Directory.Exists))
        {
            Directory.Delete(path, recursive: true);
        }
    }

    [TestMethod]
    public async Task ApprovedAssistantReadsOnlyItsOwnersDataThroughMcp()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        Guid ownWorkout = await SeedWorkoutAsync(owner, "Push");
        Guid foreignWorkout = await SeedWorkoutAsync(other, "Fremd");
        await SeedCheckInAsync(owner, Today.AddDays(-2), 81.5m);
        await SeedCheckInAsync(other, Today.AddDays(-1), 99m);
        await SeedOwnDataAsync(owner, "Haferflocken", BodyGoalKind.Cut);
        await SeedOwnDataAsync(other, "Fremdes Müsli", BodyGoalKind.Bulk);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);

        (string clientId, OAuthTokens tokens) = await ConnectAsync(app, authenticator);

        await using (McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken))
        {
            IList<McpClientTool> tools = await mcp.ListToolsAsync(cancellationToken: TestContext.CancellationToken);
            Assert.AreSequenceEqual(
                ExpectedTools.Order(StringComparer.Ordinal).ToArray(),
                tools.Select(tool => tool.Name).Order(StringComparer.Ordinal).ToArray());
            Assert.IsTrue(tools.All(tool => tool.ProtocolTool.Annotations?.ReadOnlyHint == true || tool.Name == FeedbackTool));

            CallToolResult listed = await CallAsync(mcp, "list_workouts", new() { ["limit"] = 10 });
            string listedText = Text(listed);
            Assert.Contains(ownWorkout.ToString(), listedText);
            Assert.DoesNotContain(foreignWorkout.ToString(), listedText);

            CallToolResult own = await CallAsync(mcp, "get_workout", new() { ["workoutId"] = ownWorkout });
            Assert.IsFalse(own.IsError ?? false);
            CallToolResult foreign = await CallAsync(mcp, "get_workout", new() { ["workoutId"] = foreignWorkout });
            Assert.IsTrue(foreign.IsError);
            Assert.DoesNotContain("Fremd", Text(foreign));

            CallToolResult overview = await CallAsync(mcp, "get_overview", new() { ["days"] = 30 });
            Assert.IsFalse(overview.IsError ?? false);
            CallToolResult previous = await CallAsync(mcp, "get_overview", new() { ["days"] = 7, ["endDaysAgo"] = 7 });
            Assert.IsFalse(previous.IsError ?? false);

            CallToolResult found = await CallAsync(mcp, "search_exercises", new() { ["limit"] = 5 });
            Assert.IsFalse(found.IsError ?? false);
            using JsonDocument exercises = JsonDocument.Parse(Text(found));
            Guid exerciseId = exercises.RootElement.GetProperty("exercises")[0].GetProperty("exerciseId").GetGuid();
            CallToolResult progress = await CallAsync(mcp, "get_exercise_progress", new() { ["exerciseId"] = exerciseId, ["days"] = 90 });
            Assert.IsFalse(progress.IsError ?? false);
            CallToolResult unknownExercise = await CallAsync(mcp, "get_exercise_progress", new() { ["exerciseId"] = Guid.NewGuid() });
            Assert.IsTrue(unknownExercise.IsError);

            // Body, nutrition and account data of the owner only.
            using (JsonDocument checkIns = await JsonAsync(mcp, "list_check_ins", []))
            {
                JsonElement single = checkIns.RootElement.GetProperty("checkIns").EnumerateArray().Single();
                Assert.AreEqual(Today.AddDays(-2).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture), single.GetProperty("date").GetString());
                Assert.AreEqual(81.5m, single.GetProperty("weightKg").GetDecimal());
                Assert.AreEqual(52, single.GetProperty("restingHrvMs").GetInt32());
                Assert.AreEqual(15.2m, single.GetProperty("bodyFatPercent").GetDecimal());
                Assert.AreEqual(69.1m, single.GetProperty("leanBodyMassKg").GetDecimal());
            }

            using (JsonDocument summary = await JsonAsync(mcp, "get_overview", new() { ["days"] = 30 }))
            {
                JsonElement weight = summary.RootElement.GetProperty("weight");
                Assert.AreEqual(81.5m, weight.GetProperty("series").EnumerateArray().Single().GetProperty("weightKg").GetDecimal());
                Assert.AreEqual(81.5m, weight.GetProperty("sevenDayAverageKg").GetDecimal());
                Assert.AreEqual(1, summary.RootElement.GetProperty("training").GetProperty("workoutsLast7Days").GetInt32());
            }

            using (JsonDocument goals = await JsonAsync(mcp, "get_body_goals", []))
            {
                Assert.AreEqual("Cut", goals.RootElement.GetProperty("active").GetProperty("kind").GetString());
                Assert.AreEqual(0, goals.RootElement.GetProperty("history").GetArrayLength());
            }

            using (JsonDocument days = await JsonAsync(mcp, "get_nutrition_days", new()
            {
                ["from"] = Today.AddDays(-1).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
                ["through"] = Today.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
            }))
            {
                JsonElement[] list = days.RootElement.GetProperty("days").EnumerateArray().ToArray();
                Assert.HasCount(2, list);
                Assert.AreEqual("Haferflocken", list[0].GetProperty("entries")[0].GetProperty("product").GetString());
                Assert.AreEqual("Breakfast", list[0].GetProperty("entries")[0].GetProperty("meal").GetString());
                Assert.AreEqual(0, list[1].GetProperty("entries").GetArrayLength());
                Assert.AreEqual(0m, list[1].GetProperty("totals").GetProperty("kilocalories").GetDecimal());
            }

            foreach (string tool in new[] { "get_nutrition_targets", "list_saved_meals", "get_strava_status" })
            {
                CallToolResult result = await CallAsync(mcp, tool, []);
                Assert.IsFalse(result.IsError ?? false, tool);
            }

            CallToolResult reversed = await CallAsync(mcp, "list_check_ins", new()
            {
                ["from"] = Today.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
                ["through"] = Today.AddDays(-1).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
            });
            Assert.IsTrue(reversed.IsError);

            CallToolResult tooLong = await CallAsync(mcp, "get_nutrition_days", new()
            {
                ["from"] = "2026-01-01",
                ["through"] = "2026-03-01",
            });
            Assert.IsTrue(tooLong.IsError);

            // Out-of-range arguments are reported as tool errors.
            foreach ((string tool, Dictionary<string, object?> arguments) in new (string, Dictionary<string, object?>)[]
            {
                ("get_overview", new() { ["days"] = 5 }),
                ("get_overview", new() { ["endDaysAgo"] = -1 }),
                ("list_workouts", new() { ["limit"] = 0 }),
                ("search_exercises", new() { ["limit"] = 51 }),
                ("get_exercise_progress", new() { ["exerciseId"] = exerciseId, ["days"] = 5 }),
            })
            {
                CallToolResult invalid = await CallAsync(mcp, tool, arguments);
                Assert.IsTrue(invalid.IsError, tool);
            }
        }

        // The connector token counts as missing outside MCP; the app token does not open MCP.
        using (HttpClient connector = CreateClient(app))
        {
            connector.UseAccessToken(tokens.AccessToken);
            using HttpResponseMessage session = await connector.GetAsync("/api/v1/auth/session", TestContext.CancellationToken);
            using HttpResponseMessage connectors = await connector.GetAsync("/api/v1/auth/connectors", TestContext.CancellationToken);
            using HttpResponseMessage logoutAll = await connector.PostAsync("/api/v1/auth/logout-all", content: null, TestContext.CancellationToken);
            Assert.AreEqual(HttpStatusCode.Unauthorized, session.StatusCode);
            Assert.AreEqual(HttpStatusCode.Unauthorized, connectors.StatusCode);
            Assert.AreEqual(HttpStatusCode.Unauthorized, logoutAll.StatusCode);
        }

        using (HttpResponseMessage appOnMcp = await appClient.PostAsJsonAsync("/api/v1/mcp", new { }, TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.Forbidden, appOnMcp.StatusCode);
            Assert.Contains("insufficient_scope", appOnMcp.Headers.WwwAuthenticate.ToString());
        }

        // Refresh rotates through the OAuth endpoint.
        using HttpClient anonymous = CreateClient(app);
        using HttpResponseMessage refreshed = await anonymous.PostAsync("/api/v1/oauth/token", Form(
            ("grant_type", "refresh_token"), ("client_id", clientId), ("refresh_token", tokens.RefreshToken)), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.OK, refreshed.StatusCode, await refreshed.Content.ReadAsStringAsync(TestContext.CancellationToken));
        OAuthTokens renewed = (await refreshed.Content.ReadFromJsonAsync<OAuthTokens>(TestContext.CancellationToken))!;

        // The owner sees and revokes the connection in the app.
        List<ConnectorSessionResponse>? listedConnectors = await appClient.GetFromJsonAsync<List<ConnectorSessionResponse>>(
            "/api/v1/auth/connectors", TestContext.CancellationToken);
        Assert.HasCount(1, listedConnectors!);
        Assert.AreEqual("ChatGPT", listedConnectors![0].Name);
        using (HttpClient otherClient = CreateClient(app))
        {
            await otherClient.AuthenticateAsync("other@example.test", Password);
            using HttpResponseMessage foreignRevoke = await otherClient.DeleteAsync(
                $"/api/v1/auth/connectors/{listedConnectors[0].Id}", TestContext.CancellationToken);
            Assert.AreEqual(HttpStatusCode.NotFound, foreignRevoke.StatusCode);
        }

        using HttpResponseMessage revoked = await appClient.DeleteAsync(
            $"/api/v1/auth/connectors/{listedConnectors[0].Id}", TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.NoContent, revoked.StatusCode);

        using HttpClient afterRevoke = CreateClient(app);
        afterRevoke.UseAccessToken(renewed.AccessToken);
        using HttpResponseMessage rejected = await afterRevoke.PostAsJsonAsync("/api/v1/mcp", new { }, TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.Unauthorized, rejected.StatusCode);
    }

#pragma warning disable MCPEXP005 // The client side of the Skills extension is still experimental in the SDK.
    [TestMethod]
    public async Task AssistantGetsThePrinciplesAsInstructionsAndAsSkill()
    {
        await using WebApplication app = await CreateApplicationAsync();
        await CreateUserAsync(app, "owner@example.test");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);

        await using (McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken))
        {
            Assert.AreEqual(GainerMcpGuidance.Instructions, mcp.ServerInstructions);
            Assert.IsTrue(mcp.ServerCapabilities.SupportsSkills());
            IList<Skill> skills = await mcp.ListSkillsAsync(cancellationToken: TestContext.CancellationToken);
            Assert.AreSequenceEqual(
                ExpectedSkills.Order(StringComparer.Ordinal).ToArray(),
                skills.Select(skill => skill.Name).Order(StringComparer.Ordinal).ToArray());
            var named = new HashSet<string>(StringComparer.Ordinal);
            foreach (Skill skill in skills)
            {
                Assert.AreEqual($"skill://{skill.Name}/SKILL.md", skill.Uri);
                Assert.IsFalse(string.IsNullOrWhiteSpace(skill.Description), skill.Name);
                Assert.IsLessThanOrEqualTo(1024, skill.Description!.Length, skill.Name);
                Assert.IsNull(skill.AllowedTools);
                IReadOnlyList<SkillResource> files = skill.Resources.Entries!;
                Assert.Contains(skill.Uri, files.Select(file => file.Uri).ToArray());
                foreach (SkillResource file in files)
                {
                    // Every file of every skill, references included, is served and matches the digest of the listing.
                    ReadResourceResult read = await mcp.ReadSkillResourceAsync(
                        skill, file.Uri, cancellationToken: TestContext.CancellationToken);
                    string body = read.Contents.OfType<TextResourceContents>().Single().Text;
                    if (file.Uri == skill.Uri)
                    {
                        Assert.StartsWith("---", body);
                    }
                    else
                    {
                        // A reference the skill points to by its relative path, so the assistant can find it.
                        string relative = file.Uri[$"skill://{skill.Name}/".Length..];
                        string main = (await mcp.ReadSkillResourceAsync(
                                skill, skill.Uri, cancellationToken: TestContext.CancellationToken))
                            .Contents.OfType<TextResourceContents>().Single().Text;
                        Assert.Contains(relative, main, $"{skill.Name} does not point to {relative}");
                    }

                    // Every tool a skill names exists, so a renamed tool cannot leave a skill pointing nowhere.
                    named.UnionWith(ToolNamePattern().Matches(body).Select(match => match.Groups[1].Value));
                    Assert.DoesNotContain("list_coach_notes", body, file.Uri);
                }
            }

            Assert.Contains("get_exercise_context", named);
            Assert.Contains("log_food", named);
            Assert.Contains("get_user_memory", named);
            Assert.Contains("save_training_plan", named);
            CollectionAssert.IsSubsetOf(named.ToArray(), ExpectedTools.Concat(ExpectedWriteTools).ToArray());
        }

        // A client without skills still gets the rules and every tool over the initialize handshake.
        await using (McpClient legacy = await ConnectMcpAsync(
            app, tokens.AccessToken, new McpClientOptions { ProtocolVersion = "2025-11-25" }))
        {
            Assert.AreEqual(GainerMcpGuidance.Instructions, legacy.ServerInstructions);
            IList<McpClientTool> tools = await legacy.ListToolsAsync(cancellationToken: TestContext.CancellationToken);
            Assert.AreSequenceEqual(
                ExpectedTools.Order(StringComparer.Ordinal).ToArray(),
                tools.Select(tool => tool.Name).Order(StringComparer.Ordinal).ToArray());
            Assert.IsTrue(tools.All(tool => tool.ProtocolTool.Annotations?.ReadOnlyHint == true || tool.Name == FeedbackTool));
        }
    }
#pragma warning restore MCPEXP005

    [TestMethod]
    public async Task AssistantReadsPlansCardioWaterTemplatesAndWorkoutSummariesOfItsOwnerOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        (Guid baseExercise, string baseName) = await BaseStrengthExerciseAsync(owner);
        StageTwoSeed own = await SeedStageTwoAsync(owner, "Eigen", baseExercise, 1500);
        StageTwoSeed foreign = await SeedStageTwoAsync(other, "Fremd", baseExercise, 999);
        DateTime yesterday = Gainer.Core.Insights.LocalDays.StartOfDayUtc(Today.AddDays(-1), Gainer.Core.Insights.LocalDays.Default);
        Guid morning = await SeedStrengthWorkoutAsync(owner, "Früh", yesterday.AddHours(8), null,
            (baseExercise, baseName, [("warmup", 60m, 5), ("normal", 100m, 5)]));
        Guid evening = await SeedStrengthWorkoutAsync(owner, "Abend", yesterday.AddHours(18), own.PlanId,
            (baseExercise, baseName, [("normal", 105m, 5), ("normal", 100m, 3)]),
            (own.CustomExerciseId, "Eigene Übung Eigen", [("normal", 20m, 10)]));
        Guid foreignWorkout = await SeedStrengthWorkoutAsync(other, "Fremd", yesterday.AddHours(9), foreign.PlanId,
            (baseExercise, baseName, [("normal", 200m, 5)]));
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);

        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);
        await AssertPlansAsync(mcp, own, foreign, baseExercise, baseName);
        await AssertWorkoutsAsync(mcp, morning, evening, foreignWorkout, own.PlanId, baseExercise, own.CustomExerciseId);
        await AssertCardioAsync(mcp, own, foreign);
        await AssertWaterAndTemplatesAsync(mcp);
        await AssertExerciseFiltersAsync(mcp, own, foreign);
    }

    private async Task AssertPlansAsync(McpClient mcp, StageTwoSeed own, StageTwoSeed foreign, Guid baseExercise, string baseName)
    {
        using (JsonDocument active = await JsonAsync(mcp, "list_training_plans", []))
        {
            JsonElement plan = active.RootElement.GetProperty("plans").EnumerateArray().Single();
            Assert.AreEqual(own.PlanId, plan.GetProperty("planId").GetGuid());
            Assert.AreEqual("Plan Eigen", plan.GetProperty("name").GetString());
            Assert.AreEqual("Notiz Eigen", plan.GetProperty("notes").GetString());
            Assert.IsFalse(plan.GetProperty("archived").GetBoolean());
            JsonElement[] entries = plan.GetProperty("entries").EnumerateArray().ToArray();
            Assert.HasCount(2, entries);
            Assert.AreEqual(own.CustomExerciseId, entries[0].GetProperty("exerciseId").GetGuid());
            Assert.AreEqual("Eigene Übung Eigen", entries[0].GetProperty("exerciseName").GetString());
            Assert.AreEqual(1, entries[0].GetProperty("warmupSets").GetInt32());
            Assert.AreEqual(3, entries[0].GetProperty("workingSets").GetInt32());
            Assert.AreEqual(baseName, entries[1].GetProperty("exerciseName").GetString());
            Assert.AreEqual(baseExercise, entries[1].GetProperty("exerciseId").GetGuid());
            Assert.AreEqual("Langsam", entries[1].GetProperty("notes").GetString());
            Assert.AreEqual(
                entries[0].GetProperty("supersetId").GetGuid(),
                entries[1].GetProperty("supersetId").GetGuid());
        }

        using (JsonDocument all = await JsonAsync(mcp, "list_training_plans", new() { ["includeArchived"] = true }))
        {
            string[] names = all.RootElement.GetProperty("plans").EnumerateArray()
                .Select(plan => plan.GetProperty("name").GetString()!).ToArray();
            Assert.AreSequenceEqual(ExpectedPlanNames, names);
        }

        using (JsonDocument archived = await JsonAsync(mcp, "get_training_plan", new() { ["planId"] = own.ArchivedPlanId }))
        {
            Assert.IsTrue(archived.RootElement.GetProperty("archived").GetBoolean());
        }

        CallToolResult foreignPlan = await CallAsync(mcp, "get_training_plan", new() { ["planId"] = foreign.PlanId });
        Assert.IsTrue(foreignPlan.IsError);
        Assert.DoesNotContain("Fremd", Text(foreignPlan));
        CallToolResult unknownPlan = await CallAsync(mcp, "get_training_plan", new() { ["planId"] = Guid.NewGuid() });
        Assert.IsTrue(unknownPlan.IsError);
    }

    private async Task AssertWorkoutsAsync(
        McpClient mcp, Guid morning, Guid evening, Guid foreignWorkout, Guid planId, Guid baseExercise, Guid customExercise)
    {
        using (JsonDocument listed = await JsonAsync(mcp, "list_workouts", new()
        {
            ["from"] = Today.AddDays(-1).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
            ["through"] = Today.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
        }))
        {
            JsonElement[] workouts = listed.RootElement.GetProperty("workouts").EnumerateArray().ToArray();
            Assert.AreSequenceEqual(new[] { evening, morning }, workouts.Select(item => item.GetProperty("workoutId").GetGuid()).ToArray());
            Assert.AreEqual(planId, workouts[0].GetProperty("sourcePlanId").GetGuid());
            // Absent values are left out of tool results, not written as null.
            Assert.AreEqual(JsonValueKind.Null, workouts[1].GetProperty("sourcePlanId").ValueKind);
            Assert.AreEqual(3, workouts[0].GetProperty("completedSets").GetInt32());
        }

        using (JsonDocument earlier = await JsonAsync(mcp, "list_workouts", new()
        {
            ["from"] = Today.AddDays(-10).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
            ["through"] = Today.AddDays(-5).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
        }))
        {
            Assert.AreEqual(0, earlier.RootElement.GetProperty("workouts").GetArrayLength());
        }

        using (JsonDocument summary = await JsonAsync(mcp, "get_workout_summary", new() { ["workoutId"] = evening }))
        {
            JsonElement root = summary.RootElement;
            Assert.AreEqual(60, root.GetProperty("durationMinutes").GetInt32());
            Assert.AreEqual(3, root.GetProperty("countedSets").GetInt32());
            Assert.AreEqual(18, root.GetProperty("totalRepetitions").GetInt32());
            Assert.AreEqual(1025m, root.GetProperty("volumeKgRepetitions").GetDecimal());
            Assert.AreEqual(2, root.GetProperty("workoutNumberOverall").GetInt32());
            Assert.AreEqual(2, root.GetProperty("workoutNumberThisWeek").GetInt32());
            JsonElement best = root.GetProperty("bestSets").EnumerateArray()
                .Single(item => item.GetProperty("exerciseId").GetGuid() == baseExercise);
            Assert.AreEqual(105m, best.GetProperty("weightKg").GetDecimal());
            Assert.AreEqual(5, best.GetProperty("repetitions").GetInt32());
            Assert.AreEqual(122.5m, best.GetProperty("estimatedOneRepMaxKg").GetDecimal());
            JsonElement previous = best.GetProperty("previousBest");
            Assert.AreEqual(morning, previous.GetProperty("workoutId").GetGuid());
            Assert.AreEqual(100m, previous.GetProperty("weightKg").GetDecimal());
            Assert.AreEqual(5, previous.GetProperty("repetitions").GetInt32());
            Assert.AreEqual(5m, best.GetProperty("weightChangeKg").GetDecimal());
            Assert.AreEqual(0, best.GetProperty("repetitionsChange").GetInt32());
            Assert.AreEqual("Up", best.GetProperty("trend").GetString());
            (Guid ExerciseId, string Kind, decimal Value)[] records = root.GetProperty("newRecords").EnumerateArray()
                .Select(item => (item.GetProperty("exerciseId").GetGuid(), item.GetProperty("kind").GetString()!,
                    item.GetProperty("value").GetDecimal()))
                .ToArray();
            Assert.Contains((baseExercise, "MaxWeight", 105m), records);
            Assert.Contains((baseExercise, "Volume", 825m), records);
            Assert.DoesNotContain((baseExercise, "MaxRepetitions", 5m), records);
            Assert.HasCount(4, records.Where(item => item.ExerciseId == customExercise).ToArray());
        }

        using (JsonDocument first = await JsonAsync(mcp, "get_workout_summary", new() { ["workoutId"] = morning }))
        {
            // Like the app's summary screen: all completed workouts count, also the later one.
            Assert.AreEqual(2, first.RootElement.GetProperty("workoutNumberOverall").GetInt32());
            Assert.AreEqual(2, first.RootElement.GetProperty("workoutNumberThisWeek").GetInt32());
            Assert.AreEqual(1, first.RootElement.GetProperty("countedSets").GetInt32());
            // The first time for this user.
            JsonElement firstBest = first.RootElement.GetProperty("bestSets").EnumerateArray().Single();
            Assert.IsFalse(firstBest.TryGetProperty("previousBest", out JsonElement none) && none.ValueKind != JsonValueKind.Null);
            Assert.IsFalse(firstBest.TryGetProperty("trend", out none) && none.ValueKind != JsonValueKind.Null);
        }

        CallToolResult foreignSummary = await CallAsync(mcp, "get_workout_summary", new() { ["workoutId"] = foreignWorkout });
        Assert.IsTrue(foreignSummary.IsError);
        CallToolResult tooLong = await CallAsync(mcp, "list_workouts", new()
        {
            ["from"] = Today.AddDays(-400).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
            ["through"] = Today.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
        });
        Assert.IsTrue(tooLong.IsError);
    }

    private async Task AssertCardioAsync(McpClient mcp, StageTwoSeed own, StageTwoSeed foreign)
    {
        using (JsonDocument recent = await JsonAsync(mcp, "list_cardio_sessions", []))
        {
            JsonElement session = recent.RootElement.GetProperty("sessions").EnumerateArray().Single();
            Assert.AreEqual(own.CardioSessionId, session.GetProperty("sessionId").GetGuid());
            Assert.AreEqual("IndoorCycling", session.GetProperty("activityType").GetString());
            Assert.AreEqual("Intervalle Eigen", session.GetProperty("templateName").GetString());
            Assert.AreEqual(30, session.GetProperty("durationMinutes").GetInt32());
            Assert.AreEqual(0, session.GetProperty("pausedMinutes").GetInt32());
            Assert.AreEqual(130, session.GetProperty("averageHeartRateBpm").GetInt32());
            Assert.AreEqual(140, session.GetProperty("maxHeartRateBpm").GetInt32());
            Assert.AreEqual(12.5m, session.GetProperty("distanceKm").GetDecimal());
            Assert.AreEqual(180m, session.GetProperty("averagePowerWatts").GetDecimal());
            Assert.AreEqual(300m, session.GetProperty("energyKcal").GetDecimal());
            Assert.AreEqual("Locker", session.GetProperty("notes").GetString());
        }

        using (JsonDocument longer = await JsonAsync(mcp, "list_cardio_sessions", new()
        {
            ["from"] = Today.AddDays(-45).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
        }))
        {
            JsonElement[] sessions = longer.RootElement.GetProperty("sessions").EnumerateArray().ToArray();
            Guid[] ids = sessions.Select(item => item.GetProperty("sessionId").GetGuid()).ToArray();
            Assert.AreSequenceEqual(new[] { own.CardioSessionId, own.OldCardioSessionId }, ids);
            Assert.AreEqual("Rad-Ergometer", sessions[0].GetProperty("activityLabel").GetString());
            Assert.AreEqual("Rowing", sessions[1].GetProperty("activityType").GetString());
            Assert.AreEqual("Rudergerät", sessions[1].GetProperty("activityLabel").GetString());
            Assert.AreEqual(23, sessions[1].GetProperty("durationMinutes").GetInt32());
            Assert.AreEqual(2, sessions[1].GetProperty("pausedMinutes").GetInt32());
            Assert.AreEqual(130, sessions[1].GetProperty("maxHeartRateBpm").GetInt32());
        }

        using (JsonDocument paused = await JsonAsync(mcp, "get_cardio_session", new() { ["sessionId"] = own.OldCardioSessionId }))
        {
            JsonElement root = paused.RootElement;
            Assert.AreEqual(1360, root.GetProperty("metrics").GetProperty("activeDurationSeconds").GetInt32());
            Assert.AreEqual(140, root.GetProperty("pausedSeconds").GetInt32());
            JsonElement pause = root.GetProperty("pauses").EnumerateArray().Single();
            Assert.AreEqual(600, pause.GetProperty("startOffsetSeconds").GetInt32());
            Assert.AreEqual(740, pause.GetProperty("endOffsetSeconds").GetInt32());
            Assert.AreEqual(130, root.GetProperty("maxHeartRateBpm").GetInt32());
        }

        using (JsonDocument detail = await JsonAsync(mcp, "get_cardio_session", new() { ["sessionId"] = own.CardioSessionId }))
        {
            JsonElement root = detail.RootElement;
            Assert.AreSequenceEqual(ExpectedHeartRate, root.GetProperty("heartRateBpm").EnumerateArray().Select(item => item.GetInt32()).ToArray());
            Assert.AreSequenceEqual(ExpectedRrIntervals, root.GetProperty("rrIntervalsMs").EnumerateArray().Select(item => item.GetInt32()).ToArray());
            Assert.AreEqual(5, root.GetProperty("sampleIntervalSeconds").GetInt32());
            Assert.AreEqual("Rad-Ergometer", root.GetProperty("activityLabel").GetString());
            Assert.AreEqual(110, root.GetProperty("targetZone").GetProperty("lowBpm").GetInt32());
            Assert.AreEqual("Warm-up", root.GetProperty("phases")[0].GetProperty("name").GetString());
            Assert.AreEqual(150, root.GetProperty("recoveryStartBpm").GetInt32());
            Assert.AreEqual(120, root.GetProperty("recoveryEndBpm").GetInt32());
        }

        CallToolResult foreignSession = await CallAsync(mcp, "get_cardio_session", new() { ["sessionId"] = foreign.CardioSessionId });
        Assert.IsTrue(foreignSession.IsError);
        Assert.DoesNotContain("Fremd", Text(foreignSession));
        CallToolResult tooLong = await CallAsync(mcp, "list_cardio_sessions", new()
        {
            ["from"] = Today.AddDays(-366).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
        });
        Assert.IsTrue(tooLong.IsError);
    }

    private async Task AssertWaterAndTemplatesAsync(McpClient mcp)
    {
        using (JsonDocument water = await JsonAsync(mcp, "get_water", new()
        {
            ["from"] = Today.AddDays(-3).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
            ["through"] = Today.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
        }))
        {
            JsonElement[] days = water.RootElement.GetProperty("days").EnumerateArray().ToArray();
            Assert.AreSequenceEqual(
                new[] { Today.AddDays(-3).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture), Today.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture) },
                days.Select(item => item.GetProperty("date").GetString()!).ToArray());
            Assert.AreSequenceEqual(ExpectedWater, days.Select(item => item.GetProperty("milliliters").GetInt32()).ToArray());
        }

        using (JsonDocument today = await JsonAsync(mcp, "get_water", []))
        {
            Assert.AreEqual(1500, today.RootElement.GetProperty("days").EnumerateArray().Single().GetProperty("milliliters").GetInt32());
        }

        CallToolResult tooLong = await CallAsync(mcp, "get_water", new() { ["from"] = Today.AddDays(-366).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture) });
        Assert.IsTrue(tooLong.IsError);

        using JsonDocument templates = await JsonAsync(mcp, "list_day_templates", []);
        JsonElement template = templates.RootElement.GetProperty("templates").EnumerateArray().Single();
        Assert.AreEqual("Trainingstag Eigen", template.GetProperty("name").GetString());
        Assert.AreEqual("Training", template.GetProperty("dayKind").GetString());
        JsonElement entry = template.GetProperty("entries").EnumerateArray().Single();
        Assert.AreEqual("Reis Eigen", entry.GetProperty("product").GetString());
        Assert.AreEqual("Lunch", entry.GetProperty("meal").GetString());
        Assert.AreEqual(150m, entry.GetProperty("grams").GetDecimal());
        Assert.AreEqual(195m, entry.GetProperty("nutrition").GetProperty("kilocalories").GetDecimal());
        Assert.AreEqual(195m, template.GetProperty("totals").GetProperty("kilocalories").GetDecimal());
    }

    private async Task AssertExerciseFiltersAsync(McpClient mcp, StageTwoSeed own, StageTwoSeed foreign)
    {
        foreach (Dictionary<string, object?> filter in new Dictionary<string, object?>[]
        {
            new() { ["onlyWithoutMuscles"] = true },
            new() { ["region"] = "none" },
            new() { ["region"] = "None" },
        })
        {
            using JsonDocument incomplete = await JsonAsync(mcp, "search_exercises", filter);
            JsonElement exercise = incomplete.RootElement.GetProperty("exercises").EnumerateArray().Single();
            Assert.AreEqual(own.CustomExerciseId, exercise.GetProperty("exerciseId").GetGuid());
            Assert.AreEqual(0, exercise.GetProperty("regions").GetArrayLength());
            JsonElement[] regions = [.. incomplete.RootElement.GetProperty("regions").EnumerateArray()];
            Assert.AreSequenceEqual(
                AllRegionKeys,
                regions.Select(item => item.GetProperty("region").GetString()).ToArray());
            Assert.AreEqual("Arme", regions[3].GetProperty("label").GetString());
            Assert.Contains("triceps", regions[3].GetProperty("muscles").EnumerateArray().Select(item => item.GetString()));
        }

        // The base catalog has many "drücken" exercises; own exercises come first, so a common word still finds them.
        foreach (Dictionary<string, object?> filter in new Dictionary<string, object?>[]
        {
            new() { ["region"] = "arms", ["query"] = "Drücken" },
            new() { ["muscle"] = "triceps", ["query"] = "Drücken" },
            // Groß-/Kleinschreibung zählt nicht, es gelten die kanonischen Schlüssel.
            new() { ["region"] = "Arms", ["query"] = "Drücken" },
            new() { ["muscle"] = "Triceps", ["query"] = "Drücken" },
        })
        {
            using JsonDocument found = await JsonAsync(mcp, "search_exercises", filter);
            JsonElement[] exercises = [.. found.RootElement.GetProperty("exercises").EnumerateArray()];
            JsonElement press = exercises.Single(item => item.GetProperty("exerciseId").GetGuid() == own.PressExerciseId);
            Assert.AreSequenceEqual(
                PressRegionKeys,
                press.GetProperty("regions").EnumerateArray().Select(item => item.GetString()).ToArray());
            Assert.DoesNotContain(foreign.PressExerciseId, exercises.Select(item => item.GetProperty("exerciseId").GetGuid()));
        }

        // English words find catalog exercises, and the result carries the English name.
        using (JsonDocument squats = await JsonAsync(mcp, "search_exercises", new() { ["query"] = "barbell back squats" }))
        {
            JsonElement squat = squats.RootElement.GetProperty("exercises").EnumerateArray()
                .Single(item => item.GetProperty("name").GetString() == "Kniebeugen (Langhantel)");
            Assert.AreEqual("Barbell Back Squat", squat.GetProperty("englishName").GetString());
        }

        using (JsonDocument legs = await JsonAsync(mcp, "search_exercises", new() { ["region"] = "legs", ["query"] = "Drücken" }))
        {
            Assert.DoesNotContain(own.PressExerciseId, legs.RootElement.GetProperty("exercises").EnumerateArray()
                .Select(item => item.GetProperty("exerciseId").GetGuid()));
        }

        using (JsonDocument archived = await JsonAsync(mcp, "search_exercises", new() { ["query"] = "Alte Übung" }))
        {
            Assert.AreEqual(0, archived.RootElement.GetProperty("exercises").GetArrayLength());
        }

        using (JsonDocument archived = await JsonAsync(mcp, "search_exercises", new()
        {
            ["query"] = "Alte Übung",
            ["includeArchived"] = true,
        }))
        {
            Assert.AreEqual(own.ArchivedExerciseId,
                archived.RootElement.GetProperty("exercises").EnumerateArray().Single().GetProperty("exerciseId").GetGuid());
        }

        Assert.IsTrue((await CallAsync(mcp, "search_exercises", new() { ["region"] = "neck" })).IsError);
        Assert.IsTrue((await CallAsync(mcp, "search_exercises", new() { ["muscle"] = "neck" })).IsError);

        await AssertMobilitySearchAsync(mcp);
    }

    // The mobility catalog is global and static: both users see the same entries, and it stays out of search_exercises.
    private async Task AssertMobilitySearchAsync(McpClient mcp)
    {
        using (JsonDocument english = await JsonAsync(mcp, "search_mobility_exercises", new() { ["query"] = "hamstrings stretch" }))
        {
            JsonElement stretch = english.RootElement.GetProperty("exercises").EnumerateArray()
                .Single(item => item.GetProperty("name").GetString() == "Beinbeuger-Dehnung");
            Assert.AreEqual("Hamstring Stretch", stretch.GetProperty("englishName").GetString());
            Assert.AreEqual("Stretch", stretch.GetProperty("kind").GetString());
            Assert.IsTrue(stretch.GetProperty("perSide").GetBoolean());
            Assert.AreEqual(30, stretch.GetProperty("defaultDurationSeconds").GetInt32());
            Assert.AreEqual(AllRegionKeys.Length, english.RootElement.GetProperty("regions").GetArrayLength());
        }

        using (JsonDocument rollers = await JsonAsync(mcp, "search_mobility_exercises", new()
        {
            ["kind"] = "foamroll",
            ["region"] = "Back",
        }))
        {
            JsonElement[] items = [.. rollers.RootElement.GetProperty("exercises").EnumerateArray()];
            Assert.IsNotEmpty(items);
            Assert.IsTrue(items.All(item => item.GetProperty("kind").GetString() == "FoamRoll"));
        }

        using (JsonDocument none = await JsonAsync(mcp, "search_exercises", new() { ["query"] = "Beinbeuger-Dehnung" }))
        {
            Assert.AreEqual(0, none.RootElement.GetProperty("exercises").GetArrayLength());
        }

        Assert.IsTrue((await CallAsync(mcp, "search_mobility_exercises", new() { ["kind"] = "cardio" })).IsError);
        Assert.IsTrue((await CallAsync(mcp, "search_mobility_exercises", new() { ["region"] = "neck" })).IsError);
    }

    private async Task<(Guid Id, string Name)> BaseStrengthExerciseAsync(Guid userId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var exercise = await context.Exercises.AsNoTracking()
            .Where(item => item.OwnerUserId == null && item.ExerciseType == ExerciseType.Strength
                && item.BodyweightFactor == null && item.WeightFactor == null)
            .OrderBy(item => item.Name)
            .Select(item => new { item.Id, item.Name })
            .FirstAsync(TestContext.CancellationToken);
        return (exercise.Id, exercise.Name);
    }

    /// <summary>Exercises, two plans, two cardio sessions, water and a day template of one user.</summary>
    private async Task<StageTwoSeed> SeedStageTwoAsync(Guid userId, string label, Guid baseExercise, int waterTodayMl)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        DateTime now = DateTime.UtcNow;
        var seed = new StageTwoSeed(Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(),
            Guid.NewGuid(), Guid.NewGuid());
        context.Exercises.AddRange(
            new Exercise
            {
                Id = seed.CustomExerciseId,
                OwnerUserId = userId,
                Name = $"Eigene Übung {label}",
                CreatedAtUtc = now,
                UpdatedAtUtc = now,
                Version = 1,
            },
            new Exercise
            {
                Id = seed.PressExerciseId,
                OwnerUserId = userId,
                Name = $"Drücken {label}",
                PrimaryMuscles = ["triceps", "chest", "frontDelts"],
                CreatedAtUtc = now,
                UpdatedAtUtc = now,
                Version = 1,
            },
            new Exercise
            {
                Id = seed.ArchivedExerciseId,
                OwnerUserId = userId,
                Name = $"Alte Übung {label}",
                PrimaryMuscles = ["chest"],
                IsArchived = true,
                CreatedAtUtc = now,
                UpdatedAtUtc = now,
                Version = 1,
            });
        Guid superset = Guid.NewGuid();
        context.TrainingPlans.AddRange(
            Plan(seed.PlanId, $"Plan {label}", $"Notiz {label}", 0, archived: false, now),
            Plan(seed.ArchivedPlanId, $"Altplan {label}", null, 1, archived: true, now));
        context.TrainingPlanEntries.AddRange(
            PlanEntry(seed.PlanId, 0, seed.CustomExerciseId, 1, 3, null, superset),
            PlanEntry(seed.PlanId, 1, baseExercise, 0, 4, "Langsam", superset),
            PlanEntry(seed.ArchivedPlanId, 0, baseExercise, 0, 2, null, null));
        DateTime cardioStart = Gainer.Core.Insights.LocalDays.StartOfDayUtc(Today.AddDays(-1), Gainer.Core.Insights.LocalDays.Default).AddHours(17);
        context.CardioSessions.AddRange(
            Cardio(seed.CardioSessionId, cardioStart, $"Intervalle {label}", now),
            Paused(Cardio(seed.OldCardioSessionId, cardioStart.AddDays(-40), null, now, CardioActivityTypes.Rowing)));
        context.WaterIntakeDays.AddRange(
            Water(Today, waterTodayMl, now),
            Water(Today.AddDays(-3), 2000, now));
        var template = new NutritionDayTemplate
        {
            Id = Guid.NewGuid(),
            Name = $"Trainingstag {label}",
            DayKind = NutritionDayKind.Training,
            CreatedAtUtc = now,
            UpdatedAtUtc = now,
            Version = 1,
        };
        template.Entries.Add(new NutritionDayTemplateEntry
        {
            Id = Guid.NewGuid(),
            NutritionDayTemplateId = template.Id,
            Meal = MealType.Lunch,
            Position = 0,
            ProductName = $"Reis {label}",
            AmountGrams = 150m,
            Kilocalories = 195m,
            ProteinGrams = 4m,
            BasisGrams = 100m,
            KilocaloriesPerBasis = 130m,
            ProteinGramsPerBasis = 2.7m,
        });
        context.NutritionDayTemplates.Add(template);
        await context.SaveChangesAsync(TestContext.CancellationToken);
        return seed;
    }

    private static TrainingPlan Plan(Guid id, string name, string? notes, int sortOrder, bool archived, DateTime now) => new()
    {
        Id = id,
        Name = name,
        Notes = notes,
        SortOrder = sortOrder,
        IsArchived = archived,
        CreatedAtUtc = now,
        UpdatedAtUtc = now,
        Version = 1,
    };

    private static TrainingPlanEntry PlanEntry(
        Guid planId, int position, Guid exerciseId, int warmupSets, int workingSets, string? notes, Guid? supersetId) => new()
        {
            Id = Guid.NewGuid(),
            PlanId = planId,
            Position = position,
            ExerciseId = exerciseId,
            WarmupSets = warmupSets,
            WorkingSets = workingSets,
            Notes = notes,
            SupersetId = supersetId,
        };

    /// <summary>25:00 clock time with a pause of 2:20 from 10:00 on; the pulse keeps recording in the pause.</summary>
    private static CardioSession Paused(CardioSession session)
    {
        session.EndedAtUtc = session.StartedAtUtc.AddMinutes(25);
        session.HeartRateBpm = [.. Enumerable.Repeat(120, 120), .. Enumerable.Repeat(170, 28), .. Enumerable.Repeat(130, 152)];
        session.Pauses = [new CardioPauseValues(600, 740)];
        return session;
    }

    private static CardioSession Cardio(
        Guid id, DateTime startedAtUtc, string? templateName, DateTime now,
        string activityType = CardioActivityTypes.IndoorCycling) => new()
        {
            Id = id,
            ActivityType = activityType,
            StartedAtUtc = startedAtUtc,
            EndedAtUtc = startedAtUtc.AddMinutes(30),
            TargetZoneLowBpm = 110,
            TargetZoneHighBpm = 140,
            SampleIntervalSeconds = 5,
            HeartRateBpm = [0, 120, 130, 140],
            RrIntervalsMs = [500, 510],
            SensorName = "Gurt",
            DistanceKm = 12.5m,
            AveragePowerWatts = 180m,
            EnergyKcal = 300m,
            EnergyMethod = UnitEnergyMethods.Manual,
            Notes = "Locker",
            RecoveryStartBpm = 150,
            RecoveryEndBpm = 120,
            TemplateName = templateName,
            Phases = templateName is null ? null : [new CardioPhaseValues(0, 600, "Warm-up", 100, 120)],
            CreatedAtUtc = now,
            UpdatedAtUtc = now,
            Version = 1,
        };

    private static WaterIntakeDay Water(DateOnly date, int amountMl, DateTime now) => new()
    {
        Id = Guid.NewGuid(),
        LocalDate = date,
        AmountMl = amountMl,
        CreatedAtUtc = now,
        UpdatedAtUtc = now,
        Version = 1,
    };

    private async Task<Guid> SeedStrengthWorkoutAsync(
        Guid userId,
        string title,
        DateTime startedAtUtc,
        Guid? planId,
        params (Guid ExerciseId, string Name, (string Type, decimal Weight, int Repetitions)[] Sets)[] exercises)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var handler = new WorkoutMutationHandler(context, new CurrentUser(userId), TimeProvider.System, null);
        Guid workoutId = Guid.NewGuid();
        WorkoutExerciseValues[] blocks = exercises
            .Select(exercise => new WorkoutExerciseValues(
                Guid.NewGuid(),
                exercise.ExerciseId,
                exercise.Name,
                "strength",
                null,
                null,
                exercise.Sets
                    .Select(set => new WorkoutSetValues(Guid.NewGuid(), set.Type, set.Weight, set.Repetitions, null, null))
                    .ToList()))
            .ToArray();
        await handler.CreateAsync(
            CreateWorkoutMutation.Create(
                MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
                new WorkoutValues(workoutId, title, null, startedAtUtc, startedAtUtc.AddHours(1), "exercise", planId, null, blocks)),
            TestContext.CancellationToken);
        return workoutId;
    }

    private sealed record StageTwoSeed(
        Guid PressExerciseId,
        Guid CustomExerciseId,
        Guid ArchivedExerciseId,
        Guid PlanId,
        Guid ArchivedPlanId,
        Guid CardioSessionId,
        Guid OldCardioSessionId);

    [TestMethod]
    public async Task AssistantReadsTrendsHeatmapMuscleVolumeCardioMetricsAndNutritionAveragesOfItsOwnerOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        StageThreeSeed own = await SeedStageThreeAsync(owner, "Eigen", OwnKilocalories);
        StageThreeSeed foreign = await SeedStageThreeAsync(other, "Fremd", ForeignKilocalories);
        DateTime yesterday = Gainer.Core.Insights.LocalDays.StartOfDayUtc(Today.AddDays(-1), Gainer.Core.Insights.LocalDays.Default);
        DateTime tenDaysAgo = Gainer.Core.Insights.LocalDays.StartOfDayUtc(Today.AddDays(-10), Gainer.Core.Insights.LocalDays.Default);
        await SeedStrengthWorkoutAsync(owner, "Brust", yesterday.AddHours(8), own.PlanId,
            (own.ExerciseId, "Brustpresse Eigen", [("warmup", 40m, 10), ("normal", 60m, 10), ("normal", 60m, 8)]));
        await SeedStrengthWorkoutAsync(owner, "Brust alt", tenDaysAgo.AddHours(10), null,
            (own.ExerciseId, "Brustpresse Eigen", [("normal", 50m, 10)]));
        await SeedStrengthWorkoutAsync(other, "Fremd", yesterday.AddHours(9), foreign.PlanId,
            (foreign.ExerciseId, "Brustpresse Fremd", [("normal", 200m, 5), ("normal", 200m, 5), ("normal", 200m, 5)]));
        await SeedCheckInAsync(owner, Today.AddDays(-1), 80m);
        await SeedCheckInAsync(other, Today.AddDays(-1), 120m);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);

        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);
        await AssertTrendsAndHeatmapAsync(mcp);
        await AssertMuscleVolumeAsync(mcp, own, foreign);
        await AssertCardioMetricsAsync(mcp, own);
        await AssertNutritionAveragesAsync(mcp);
    }

    private async Task AssertTrendsAndHeatmapAsync(McpClient mcp)
    {
        using (JsonDocument trends = await JsonAsync(mcp, "get_training_trends", new() { ["period"] = "fourWeeks" }))
        {
            JsonElement root = trends.RootElement;
            Assert.AreEqual("FourWeeks", root.GetProperty("period").GetString());
            Assert.AreEqual("week", root.GetProperty("bucketSize").GetString());
            Assert.AreEqual(Today.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture), root.GetProperty("through").GetString());
            Assert.AreEqual(2, root.GetProperty("workouts").GetInt32());
            Assert.AreEqual(3, root.GetProperty("sets").GetInt32());
            Assert.AreEqual(28, root.GetProperty("repetitions").GetInt32());
            Assert.AreEqual(1580m, root.GetProperty("volumeKgRepetitions").GetDecimal());
            Assert.AreEqual(120m, root.GetProperty("totalDurationMinutes").GetDecimal());
            Assert.AreEqual(60m, root.GetProperty("averageDurationMinutes").GetDecimal());
            Assert.AreEqual(80m, root.GetProperty("latestBodyweightKg").GetDecimal());
            JsonElement[] buckets = root.GetProperty("buckets").EnumerateArray().ToArray();
            Assert.HasCount(4, buckets);
            Assert.AreEqual(2, buckets.Sum(bucket => bucket.GetProperty("workouts").GetInt32()));
            JsonElement empty = buckets.First(bucket => bucket.GetProperty("workouts").GetInt32() == 0);
            Assert.AreEqual(JsonValueKind.Null, empty.GetProperty("averageDurationMinutes").ValueKind);
            Assert.AreEqual(JsonValueKind.Null, empty.GetProperty("repetitionsPerSet").ValueKind);
        }

        using (JsonDocument warmups = await JsonAsync(mcp, "get_training_trends", new()
        {
            ["period"] = "all",
            ["includeWarmups"] = true,
        }))
        {
            Assert.AreEqual(4, warmups.RootElement.GetProperty("sets").GetInt32());
            Assert.AreEqual(1980m, warmups.RootElement.GetProperty("volumeKgRepetitions").GetDecimal());
            Assert.AreEqual("month", warmups.RootElement.GetProperty("bucketSize").GetString());
        }

        CallToolResult badPeriod = await CallAsync(mcp, "get_training_trends", new() { ["period"] = "decade" });
        Assert.IsTrue(badPeriod.IsError);

        using JsonDocument heatmap = await JsonAsync(mcp, "get_training_heatmap", []);
        JsonElement heat = heatmap.RootElement;
        Assert.AreEqual(Today.AddYears(-1).AddDays(1).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture), heat.GetProperty("from").GetString());
        Assert.IsInRange(53, 54, heat.GetProperty("weeks").GetInt32());
        Assert.AreEqual(2, heat.GetProperty("trainingDays").GetInt32());
        Assert.AreEqual(150, heat.GetProperty("totalMinutes").GetInt32());
        Assert.AreSequenceEqual(
            ExpectedQuartiles,
            heat.GetProperty("quartileBoundsMinutes").EnumerateArray().Select(item => item.GetDecimal()).ToArray());
        Assert.AreSequenceEqual(
            new[]
            {
                $"{Today.AddDays(-10):yyyy-MM-dd}/60/1",
                $"{Today.AddDays(-1):yyyy-MM-dd}/90/4",
            },
            heat.GetProperty("days").EnumerateArray()
                .Select(day => $"{day.GetProperty("date").GetString()}/{day.GetProperty("minutes").GetInt32()}/{day.GetProperty("level").GetInt32()}")
                .ToArray());
    }

    private async Task AssertMuscleVolumeAsync(McpClient mcp, StageThreeSeed own, StageThreeSeed foreign)
    {
        using (JsonDocument planned = await JsonAsync(mcp, "get_muscle_volume", []))
        {
            JsonElement[] muscles = planned.RootElement.GetProperty("muscles").EnumerateArray().ToArray();
            Assert.HasCount(18, muscles);
            Assert.Contains("rotatorCuff", muscles.Select(item => item.GetProperty("muscle").GetString()).ToList());
            Assert.AreEqual("chest", muscles[0].GetProperty("muscle").GetString());
            Assert.AreEqual(4m, muscles[0].GetProperty("sets").GetDecimal());
            Assert.AreEqual("Medium", muscles[0].GetProperty("level").GetString());
            JsonElement contribution = muscles[0].GetProperty("exercises").EnumerateArray().Single();
            Assert.AreEqual(own.ExerciseId, contribution.GetProperty("exerciseId").GetGuid());
            Assert.AreEqual("Brustpresse Eigen", contribution.GetProperty("name").GetString());
            Assert.AreEqual("triceps", muscles[1].GetProperty("muscle").GetString());
            Assert.AreEqual(2m, muscles[1].GetProperty("sets").GetDecimal());
            Assert.AreEqual("Secondary", muscles[1].GetProperty("exercises")[0].GetProperty("role").GetString());
            Assert.AreEqual("None", muscles[2].GetProperty("level").GetString());
            JsonElement without = planned.RootElement.GetProperty("exercisesWithoutMuscles").EnumerateArray().Single();
            Assert.AreEqual(own.WithoutMusclesExerciseId, without.GetProperty("exerciseId").GetGuid());
            Assert.DoesNotContain("Fremd", planned.RootElement.GetRawText());
        }

        using (JsonDocument archived = await JsonAsync(mcp, "get_muscle_volume", new() { ["planId"] = own.ArchivedPlanId }))
        {
            Assert.AreEqual(0m, archived.RootElement.GetProperty("muscles")[0].GetProperty("sets").GetDecimal());
        }

        using (JsonDocument week = await JsonAsync(mcp, "get_muscle_volume", new() { ["source"] = "trained" }))
        {
            JsonElement[] muscles = week.RootElement.GetProperty("muscles").EnumerateArray().ToArray();
            Assert.AreEqual(2m, muscles[0].GetProperty("sets").GetDecimal());
            Assert.AreEqual("Low", muscles[0].GetProperty("level").GetString());
            Assert.AreEqual(1m, muscles[1].GetProperty("sets").GetDecimal());
            Assert.IsEmpty(week.RootElement.GetProperty("exercisesWithoutMuscles").EnumerateArray().ToArray());
        }

        using (JsonDocument month = await JsonAsync(mcp, "get_muscle_volume", new()
        {
            ["source"] = "trained",
            ["period"] = "fourWeeks",
        }))
        {
            JsonElement[] muscles = month.RootElement.GetProperty("muscles").EnumerateArray().ToArray();
            Assert.AreEqual(0.75m, muscles[0].GetProperty("sets").GetDecimal());
            Assert.AreEqual(0.38m, muscles[1].GetProperty("sets").GetDecimal());
        }

        CallToolResult foreignPlan = await CallAsync(mcp, "get_muscle_volume", new() { ["planId"] = foreign.PlanId });
        Assert.IsTrue(foreignPlan.IsError);
        Assert.DoesNotContain("Fremd", Text(foreignPlan));
        CallToolResult badSource = await CallAsync(mcp, "get_muscle_volume", new() { ["source"] = "dreamed" });
        Assert.IsTrue(badSource.IsError);
        CallToolResult badPeriod = await CallAsync(mcp, "get_muscle_volume", new()
        {
            ["source"] = "trained",
            ["period"] = "year",
        });
        Assert.IsTrue(badPeriod.IsError);
        CallToolResult planForTrained = await CallAsync(mcp, "get_muscle_volume", new()
        {
            ["source"] = "trained",
            ["planId"] = own.PlanId,
        });
        Assert.IsTrue(planForTrained.IsError);
        CallToolResult periodForPlanned = await CallAsync(mcp, "get_muscle_volume", new() { ["period"] = "week" });
        Assert.IsTrue(periodForPlanned.IsError);
    }

    private async Task AssertCardioMetricsAsync(McpClient mcp, StageThreeSeed own)
    {
        using JsonDocument detail = await JsonAsync(mcp, "get_cardio_session", new() { ["sessionId"] = own.CardioSessionId });
        JsonElement metrics = detail.RootElement.GetProperty("metrics");
        Assert.AreEqual(1800, metrics.GetProperty("activeDurationSeconds").GetInt32());
        Assert.AreEqual(130m, metrics.GetProperty("averageHeartRateBpm").GetDecimal());
        Assert.AreEqual(15, metrics.GetProperty("timeInTargetZoneSeconds").GetInt32());
        Assert.AreEqual(100m, metrics.GetProperty("targetZoneSharePercent").GetDecimal());
        Assert.AreEqual(-30, metrics.GetProperty("recoveryChangeBpm").GetInt32());
        // Two RR intervals are far below the 30 differences RMSSD needs.
        Assert.AreEqual(JsonValueKind.Null, metrics.GetProperty("hrvRmssdMs").ValueKind);
    }

    private async Task AssertNutritionAveragesAsync(McpClient mcp)
    {
        using (JsonDocument week = await JsonAsync(mcp, "get_nutrition_averages", []))
        {
            JsonElement root = week.RootElement;
            Assert.AreEqual(7, root.GetProperty("days").GetInt32());
            Assert.IsFalse(root.GetProperty("includesToday").GetBoolean());
            Assert.AreEqual(Today.AddDays(-1).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture), root.GetProperty("through").GetString());
            Assert.AreEqual(3, root.GetProperty("loggedDays").GetInt32());
            Assert.AreEqual(2100m, root.GetProperty("averageKilocalories").GetDecimal());
            // Yesterday has a finished workout (training day), three days ago none (rest day by the schedule projection).
            Assert.AreEqual(1866.67m, root.GetProperty("averageTargetKilocalories").GetDecimal());
            Assert.AreEqual(2, root.GetProperty("daysWithinTarget").GetInt32());
            Assert.AreEqual(3, root.GetProperty("daysWithTarget").GetInt32());
            JsonElement[] days = root.GetProperty("dailyKilocalories").EnumerateArray().ToArray();
            Assert.HasCount(7, days);
            JsonElement rest = days.Single(day => day.GetProperty("date").GetString() == Today.AddDays(-2).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture));
            Assert.AreEqual(1800m, rest.GetProperty("targetKilocalories").GetDecimal());
            Assert.IsTrue(rest.GetProperty("withinTarget").GetBoolean());
            Assert.AreEqual(JsonValueKind.Null, days[0].GetProperty("kilocalories").ValueKind);
            Assert.DoesNotContain("9999", root.GetRawText());
        }

        using (JsonDocument month = await JsonAsync(mcp, "get_nutrition_averages", new() { ["days"] = 30 }))
        {
            Assert.HasCount(30, month.RootElement.GetProperty("dailyKilocalories").EnumerateArray().ToArray());
        }

        CallToolResult badDays = await CallAsync(mcp, "get_nutrition_averages", new() { ["days"] = 14 });
        Assert.IsTrue(badDays.IsError);
    }

    /// <summary>
    /// A muscle exercise with an active and an archived plan, an exercise without muscles, a cardio session yesterday,
    /// a nutrition target with rest-day kcal and nutrition days from yesterday backwards with the given kcal.
    /// </summary>
    private async Task<StageThreeSeed> SeedStageThreeAsync(Guid userId, string label, decimal[] kilocaloriesFromYesterday)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        DateTime now = DateTime.UtcNow;
        var seed = new StageThreeSeed(Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid());
        context.Exercises.AddRange(
            new Exercise
            {
                Id = seed.ExerciseId,
                OwnerUserId = userId,
                Name = $"Brustpresse {label}",
                PrimaryMuscles = ["chest"],
                SecondaryMuscles = ["triceps"],
                CreatedAtUtc = now,
                UpdatedAtUtc = now,
                Version = 1,
            },
            new Exercise
            {
                Id = seed.WithoutMusclesExerciseId,
                OwnerUserId = userId,
                Name = $"Ohne Muskeln {label}",
                CreatedAtUtc = now,
                UpdatedAtUtc = now,
                Version = 1,
            });
        context.TrainingPlans.AddRange(
            Plan(seed.PlanId, $"Brustplan {label}", null, 0, archived: false, now),
            Plan(seed.ArchivedPlanId, $"Altplan {label}", null, 1, archived: true, now));
        context.TrainingPlanEntries.AddRange(
            PlanEntry(seed.PlanId, 0, seed.ExerciseId, 1, 4, null, null),
            PlanEntry(seed.PlanId, 1, seed.WithoutMusclesExerciseId, 0, 2, null, null),
            PlanEntry(seed.ArchivedPlanId, 0, seed.ExerciseId, 0, 10, null, null));
        DateTime cardioStart = Gainer.Core.Insights.LocalDays.StartOfDayUtc(Today.AddDays(-1), Gainer.Core.Insights.LocalDays.Default).AddHours(17);
        context.CardioSessions.Add(Cardio(seed.CardioSessionId, cardioStart, null, now));
        var schedule = new NutritionTargetSchedule { Id = Guid.NewGuid(), CreatedAtUtc = now, UpdatedAtUtc = now, Version = 1 };
        schedule.Versions.Add(new NutritionTargetVersion
        {
            Id = Guid.NewGuid(),
            NutritionTargetScheduleId = schedule.Id,
            EffectiveFrom = Today.AddDays(-60),
            Name = $"Ziel {label}",
            Category = NutritionGoalCategory.Custom,
            InputMode = NutritionTargetInputMode.Grams,
            Kilocalories = 2000m,
            ProteinGrams = 150m,
            CarbohydrateGrams = 200m,
            FatGrams = 70m,
            RestInputMode = NutritionTargetInputMode.Grams,
            RestKilocalories = 1800m,
            RestProteinGrams = 150m,
            RestCarbohydrateGrams = 150m,
            RestFatGrams = 70m,
            Origin = NutritionTargetOrigin.Manual,
        });
        context.NutritionTargetSchedules.Add(schedule);
        for (int i = 0; i < kilocaloriesFromYesterday.Length; i++)
        {
            context.NutritionDays.Add(NutritionDayWith(
                Today.AddDays(-1 - i), kilocaloriesFromYesterday[i], i == 1 ? NutritionDayKind.Rest : null, now));
        }
        await context.SaveChangesAsync(TestContext.CancellationToken);
        return seed;
    }

    private static NutritionDay NutritionDayWith(DateOnly date, decimal kilocalories, NutritionDayKind? kind, DateTime now)
    {
        var day = new NutritionDay
        {
            Id = Guid.NewGuid(),
            LocalDate = date,
            DayKind = kind,
            CreatedAtUtc = now,
            UpdatedAtUtc = now,
            Version = 1,
        };
        day.Entries.Add(new NutritionEntry
        {
            Id = Guid.NewGuid(),
            NutritionDayId = day.Id,
            Meal = MealType.Lunch,
            Position = 0,
            ProductName = "Mahlzeit",
            AmountGrams = 100m,
            Kilocalories = kilocalories,
            ProteinGrams = 100m,
            BasisGrams = 100m,
            KilocaloriesPerBasis = kilocalories,
            ProteinGramsPerBasis = 100m,
        });
        return day;
    }

    private sealed record StageThreeSeed(
        Guid ExerciseId,
        Guid WithoutMusclesExerciseId,
        Guid PlanId,
        Guid ArchivedPlanId,
        Guid CardioSessionId);

    [TestMethod]
    public async Task AssistantReadsTrainingScheduleTodayAndDayTargetsOfItsOwnerOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        StageFourSeed own = await SeedStageFourAsync(owner, "Eigen");
        StageFourSeed foreign = await SeedStageFourAsync(other, "Fremd");
        DateTime threeDaysAgo = Gainer.Core.Insights.LocalDays.StartOfDayUtc(Today.AddDays(-3), Gainer.Core.Insights.LocalDays.Default);
        Guid doneWorkout = await SeedStrengthWorkoutAsync(owner, "Push", threeDaysAgo.AddHours(9), own.PushPlanId);
        Guid foreignWorkout = await SeedStrengthWorkoutAsync(other, "Fremd", threeDaysAgo.AddHours(9), foreign.PushPlanId);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);

        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);
        await AssertComingScheduleAsync(mcp, own);
        await AssertPastScheduleAsync(mcp, own, doneWorkout, foreignWorkout);
        await AssertTrainingTodayAsync(mcp, own);
        await AssertDayTargetsAsync(mcp);
        await AssertCalculatedTargetAsync(mcp, own);
    }

    private async Task AssertCalculatedTargetAsync(McpClient mcp, StageFourSeed own)
    {
        using JsonDocument targets = await JsonAsync(mcp, "get_nutrition_targets", []);
        JsonElement version = targets.RootElement.GetProperty("versions").EnumerateArray().Single();
        Assert.AreEqual("Calculated", version.GetProperty("origin").GetString());
        Assert.AreEqual("kcal-calc-v1", version.GetProperty("algorithmVersion").GetString());
        Assert.AreEqual("Bedarf Eigen", version.GetProperty("reason").GetString());
        Assert.AreEqual(own.BodyGoalId, version.GetProperty("bodyGoalId").GetGuid());
        JsonElement derivation = version.GetProperty("derivation");
        Assert.AreEqual(JsonValueKind.Object, derivation.ValueKind);
        Assert.AreEqual(2587, derivation.GetProperty("results").GetProperty("tdeeKcal").GetInt32());
        Assert.AreEqual("Eigen", derivation.GetProperty("inputs").GetProperty("label").GetString());
        Assert.DoesNotContain("Fremd", targets.RootElement.GetRawText());
    }

    private async Task AssertComingScheduleAsync(McpClient mcp, StageFourSeed own)
    {
        using JsonDocument schedule = await JsonAsync(mcp, "get_training_schedule", []);
        JsonElement root = schedule.RootElement;
        Assert.AreEqual(Iso(Today), root.GetProperty("from").GetString());
        Assert.AreEqual(Iso(Today.AddDays(14)), root.GetProperty("through").GetString());
        JsonElement rhythm = root.GetProperty("rhythm");
        Assert.AreEqual("Cycle", rhythm.GetProperty("mode").GetString());
        Assert.AreEqual(3, rhythm.GetProperty("todayCycleSlot").GetInt32());
        JsonElement[] slots = rhythm.GetProperty("slots").EnumerateArray().ToArray();
        Assert.HasCount(6, slots);
        Assert.AreEqual("Push Eigen", slots[0].GetProperty("planName").GetString());
        Assert.AreEqual(JsonValueKind.Null, slots[1].GetProperty("planId").ValueKind);
        Assert.IsTrue(slots[4].GetProperty("planArchived").GetBoolean());
        Assert.IsFalse(slots[5].GetProperty("planArchived").GetBoolean());

        JsonElement[] days = root.GetProperty("days").EnumerateArray().ToArray();
        Assert.HasCount(15, days);
        JsonElement today = days[0].GetProperty("trainings").EnumerateArray().Single();
        Assert.AreEqual("Training", days[0].GetProperty("baseKind").GetString());
        Assert.AreEqual(own.PushPlanId, today.GetProperty("planId").GetGuid());
        Assert.AreEqual("Planned", today.GetProperty("status").GetString());
        Assert.AreEqual("Rest", days[1].GetProperty("baseKind").GetString());
        Assert.AreEqual(own.ArchivedPlanId, days[1].GetProperty("archivedPlanId").GetGuid());
        Assert.IsTrue(days[1].GetProperty("isFree").GetBoolean());
        Assert.AreEqual("Rest", days[1].GetProperty("automaticDayKind").GetString());
        Assert.AreEqual(Iso(Today.AddDays(4)), days[2].GetProperty("trainings")[0].GetProperty("movedToDate").GetString());
        Assert.AreEqual("Moved", days[2].GetProperty("trainings")[0].GetProperty("status").GetString());
        Assert.IsTrue(days[2].GetProperty("isFree").GetBoolean());
        JsonElement movedIn = days[4].GetProperty("trainings").EnumerateArray().Single();
        Assert.AreEqual(own.PullPlanId, movedIn.GetProperty("planId").GetGuid());
        Assert.AreEqual("Planned", movedIn.GetProperty("status").GetString());
        Assert.AreEqual(Iso(Today.AddDays(2)), movedIn.GetProperty("movedInFrom").GetString());
        Assert.AreEqual("Training", days[4].GetProperty("automaticDayKind").GetString());
        Assert.DoesNotContain("Fremd", root.GetRawText());

        foreach (int count in new[] { 0, 63 })
        {
            CallToolResult outOfRange = await CallAsync(mcp, "get_training_schedule", new() { ["days"] = count });
            Assert.IsTrue(outOfRange.IsError, $"days={count}");
        }

        CallToolResult farFuture = await CallAsync(mcp, "get_training_schedule", new() { ["from"] = "9999-12-31" });
        Assert.IsTrue(farFuture.IsError);
    }

    private async Task AssertPastScheduleAsync(McpClient mcp, StageFourSeed own, Guid doneWorkout, Guid foreignWorkout)
    {
        using JsonDocument past = await JsonAsync(mcp, "get_training_schedule", new()
        {
            ["from"] = Iso(Today.AddDays(-4)),
            ["days"] = 4,
        });
        JsonElement[] days = past.RootElement.GetProperty("days").EnumerateArray().ToArray();
        Assert.HasCount(4, days);
        Assert.AreEqual("None", days[0].GetProperty("baseKind").GetString());
        JsonElement done = days[1].GetProperty("trainings").EnumerateArray().Single();
        Assert.AreEqual(own.PushPlanId, done.GetProperty("planId").GetGuid());
        Assert.AreEqual("Done", done.GetProperty("status").GetString());
        Assert.AreEqual(doneWorkout, done.GetProperty("completedByWorkoutIds").EnumerateArray().Single().GetGuid());
        Assert.AreEqual(doneWorkout, days[1].GetProperty("finishedWorkoutIds").EnumerateArray().Single().GetGuid());
        Assert.AreEqual("Missed", days[3].GetProperty("trainings")[0].GetProperty("status").GetString());
        Assert.DoesNotContain(foreignWorkout.ToString(), past.RootElement.GetRawText());
    }

    private async Task AssertTrainingTodayAsync(McpClient mcp, StageFourSeed own)
    {
        using JsonDocument today = await JsonAsync(mcp, "get_training_today", []);
        JsonElement root = today.RootElement;
        Assert.AreEqual(Iso(Today), root.GetProperty("today").GetString());
        Assert.IsTrue(root.GetProperty("hasSchedule").GetBoolean());
        Assert.AreEqual("Planned", root.GetProperty("day").GetProperty("trainings")[0].GetProperty("status").GetString());
        JsonElement next = root.GetProperty("nextPlanned");
        Assert.AreEqual(own.PushPlanId, next.GetProperty("planId").GetGuid());
        Assert.AreEqual(Iso(Today.AddDays(3)), next.GetProperty("date").GetString());
        Assert.DoesNotContain("Fremd", root.GetRawText());
    }

    private async Task AssertDayTargetsAsync(McpClient mcp)
    {
        using JsonDocument nutrition = await JsonAsync(mcp, "get_nutrition_days", new()
        {
            ["from"] = Iso(Today.AddDays(-3)),
            ["through"] = Iso(Today.AddDays(1)),
        });
        JsonElement[] days = nutrition.RootElement.GetProperty("days").EnumerateArray().ToArray();
        Assert.HasCount(5, days);
        // -3: Push done; -2: rest day chosen as training day; -1: Pull missed; today: Push planned; +1: rest day.
        Assert.AreEqual("Training", days[0].GetProperty("automaticDayKind").GetString());
        Assert.AreEqual(2000m, days[0].GetProperty("appliedTarget").GetProperty("kilocalories").GetDecimal());
        JsonElement chosen = days[1].GetProperty("appliedTarget");
        Assert.AreEqual("Rest", days[1].GetProperty("automaticDayKind").GetString());
        Assert.AreEqual("Training", chosen.GetProperty("dayKind").GetString());
        Assert.IsTrue(chosen.GetProperty("dayKindChosen").GetBoolean());
        Assert.AreEqual(2000m, chosen.GetProperty("kilocalories").GetDecimal());
        Assert.AreEqual("Training", days[2].GetProperty("automaticDayKind").GetString());
        JsonElement rest = days[4].GetProperty("appliedTarget");
        Assert.AreEqual("Rest", rest.GetProperty("dayKind").GetString());
        Assert.IsFalse(rest.GetProperty("dayKindChosen").GetBoolean());
        Assert.AreEqual(1800m, rest.GetProperty("kilocalories").GetDecimal());
        Assert.AreEqual(140m, rest.GetProperty("proteinGrams").GetDecimal());
    }

    /// <summary>
    /// Plans Push, Pull and an archived plan; from three days ago a cycle Push, rest, Pull, Push, archived plan, Pull
    /// (today slot 3) with Pull moved from in two days to in four days; a nutrition target with rest-day values and a
    /// nutrition day two days ago chosen as training day.
    /// </summary>
    private async Task<StageFourSeed> SeedStageFourAsync(Guid userId, string label)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        DateTime now = DateTime.UtcNow;
        var seed = new StageFourSeed(Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid());
        context.TrainingPlans.AddRange(
            Plan(seed.PushPlanId, $"Push {label}", null, 0, archived: false, now),
            Plan(seed.PullPlanId, $"Pull {label}", null, 1, archived: false, now),
            Plan(seed.ArchivedPlanId, $"Alt {label}", null, 2, archived: true, now));
        var schedule = new NutritionTargetSchedule { Id = Guid.NewGuid(), CreatedAtUtc = now, UpdatedAtUtc = now, Version = 1 };
        schedule.Versions.Add(new NutritionTargetVersion
        {
            Id = Guid.NewGuid(),
            NutritionTargetScheduleId = schedule.Id,
            EffectiveFrom = Today.AddDays(-60),
            Name = $"Ziel {label}",
            Category = NutritionGoalCategory.Custom,
            InputMode = NutritionTargetInputMode.Grams,
            Kilocalories = 2000m,
            ProteinGrams = 150m,
            CarbohydrateGrams = 200m,
            FatGrams = 70m,
            RestInputMode = NutritionTargetInputMode.Grams,
            RestKilocalories = 1800m,
            RestProteinGrams = 140m,
            RestCarbohydrateGrams = 150m,
            RestFatGrams = 70m,
            Origin = NutritionTargetOrigin.Calculated,
            AlgorithmVersion = "kcal-calc-v1",
            Reason = $"Bedarf {label}",
            BodyGoalId = seed.BodyGoalId,
            Derivation = $$$"""{"algorithmVersion":"kcal-calc-v1","inputs":{"label":"{{{label}}}"},"results":{"tdeeKcal":2587}}""",
        });
        context.NutritionTargetSchedules.Add(schedule);
        context.NutritionDays.Add(NutritionDayWith(Today.AddDays(-2), 2100m, NutritionDayKind.Training, now));
        await context.SaveChangesAsync(TestContext.CancellationToken);

        var handler = new TrainingScheduleMutationHandler(context, new CurrentUser(userId), TimeProvider.System);
        await handler.SaveAsync(
            SaveTrainingScheduleMutation.Create(
                MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
                0,
                new TrainingScheduleValues(
                    Guid.NewGuid(),
                    TrainingScheduleModes.Cycle,
                    Today.AddDays(-3),
                    Today.AddDays(-3),
                    [
                        new TrainingScheduleSlotValues(seed.PushPlanId),
                        new TrainingScheduleSlotValues(null),
                        new TrainingScheduleSlotValues(seed.PullPlanId),
                        new TrainingScheduleSlotValues(seed.PushPlanId),
                        new TrainingScheduleSlotValues(seed.ArchivedPlanId),
                        new TrainingScheduleSlotValues(seed.PullPlanId),
                    ],
                    [],
                    [new TrainingScheduleExceptionValues(Today.AddDays(2), seed.PullPlanId, Today.AddDays(4))],
                    null,
                    null,
                    null)),
            TestContext.CancellationToken);
        return seed;
    }

    [TestMethod]
    public async Task AssistantReadsTrainingAnalysisOfItsOwnerOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        Guid ownExercise = await SeedCustomExerciseAsync(owner, "Schrägbank Eigen");
        Guid foreignExercise = await SeedCustomExerciseAsync(other, "Schrägbank Fremd");
        TimeZoneInfo zone = Gainer.Core.Insights.LocalDays.Default;
        (int DaysAgo, decimal Weight, int Repetitions)[] ownSessions = [(15, 60m, 10), (8, 62.5m, 10), (1, 65m, 12)];
        foreach ((int daysAgo, decimal weight, int repetitions) in ownSessions)
        {
            DateTime start = Gainer.Core.Insights.LocalDays.StartOfDayUtc(Today.AddDays(-daysAgo), zone).AddHours(9);
            await SeedStrengthWorkoutAsync(owner, "Eigen", start, null,
                (ownExercise, "Schrägbank Eigen",
                    [("warmup", 100m, 10), ("normal", weight, repetitions), ("normal", weight, repetitions), ("normal", weight, repetitions)]));
            await SeedStrengthWorkoutAsync(other, "Fremd", start, null,
                (foreignExercise, "Schrägbank Fremd", [("normal", 200m, 5)]));
        }
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);

        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);
        await AssertOwnTrainingAnalysisAsync(mcp, ownExercise);

        using (JsonDocument filtered = await JsonAsync(mcp, "get_training_analysis", new()
        {
            ["period"] = "fourWeeks",
            ["exerciseId"] = ownExercise,
        }))
        {
            Assert.AreEqual(1, filtered.RootElement.GetProperty("exercises").GetArrayLength());
        }

        CallToolResult foreign = await CallAsync(mcp, "get_training_analysis", new() { ["exerciseId"] = foreignExercise });
        Assert.IsTrue(foreign.IsError);
        CallToolResult unbounded = await CallAsync(mcp, "get_training_analysis", new() { ["period"] = "all" });
        Assert.IsTrue(unbounded.IsError);

        // Sleep brake: only the owner's check-in of today counts; the other account's short night changes nothing.
        await SeedCheckInAsync(other, Today, 90m, sleepMinutes: 300);
        await SeedCheckInAsync(owner, Today.AddDays(-1), 80m, sleepMinutes: 240);
        await AssertOwnTrainingAnalysisAsync(mcp, ownExercise);
        await SeedCheckInAsync(owner, Today, 80m, sleepMinutes: 340);
        using JsonDocument braked = await JsonAsync(mcp, "get_training_analysis", []);
        Assert.AreEqual("training-analysis-v5", braked.RootElement.GetProperty("algorithmVersion").GetString());
        JsonElement keep = braked.RootElement.GetProperty("exercises").EnumerateArray().Single().GetProperty("recommendation");
        Assert.AreEqual("KeepWeight", keep.GetProperty("kind").GetString());
        Assert.AreEqual(65m, keep.GetProperty("suggestedWeightKg").GetDecimal());
        Assert.AreEqual(12, keep.GetProperty("suggestedRepetitions").GetInt32());
        Assert.AreEqual(340, keep.GetProperty("sleepMinutes").GetInt32());
    }

    [TestMethod]
    public async Task AssistantTrainingAnalysisFollowsTheOwnersBodyGoal()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        Guid ownExercise = await SeedCustomExerciseAsync(owner, "Rudern Eigen");
        Guid foreignExercise = await SeedCustomExerciseAsync(other, "Rudern Fremd");
        TimeZoneInfo zone = Gainer.Core.Insights.LocalDays.Default;
        foreach (int daysAgo in new[] { 36, 29, 22, 15, 8, 1 })
        {
            DateTime start = Gainer.Core.Insights.LocalDays.StartOfDayUtc(Today.AddDays(-daysAgo), zone).AddHours(9);
            await SeedStrengthWorkoutAsync(owner, "Eigen", start, null,
                (ownExercise, "Rudern Eigen", [("normal", 60m, 8), ("normal", 60m, 8), ("normal", 60m, 8)]));
            await SeedStrengthWorkoutAsync(other, "Fremd", start, null,
                (foreignExercise, "Rudern Fremd", [("normal", 60m, 8), ("normal", 60m, 8), ("normal", 60m, 8)]));
        }
        await SeedBodyGoalAsync(owner, BodyGoalKind.Cut, Today.AddDays(-40), endedAtUtc: null);
        // The other account has an active bulk; its ended cut counts neither for it nor for the owner.
        await SeedBodyGoalAsync(other, BodyGoalKind.Cut, Today.AddDays(-60), endedAtUtc: DateTime.UtcNow.AddDays(-50));
        await SeedBodyGoalAsync(other, BodyGoalKind.Bulk, Today.AddDays(-45), endedAtUtc: null);

        (JsonDocument cut, JsonDocument cutContext) = await AnalysisOfAsync(app, "owner@example.test", "Rudern Eigen");
        using (cut)
        using (cutContext)
        {
            Assert.AreEqual("Cut", cutContext.RootElement.GetProperty("bodyGoal").GetString());
            Assert.AreEqual("Holding", cutContext.RootElement.GetProperty("analysis").GetProperty("status").GetString());
            JsonElement root = cut.RootElement;
            Assert.AreEqual("training-analysis-v5", root.GetProperty("algorithmVersion").GetString());
            Assert.AreEqual("Cut", root.GetProperty("bodyGoal").GetString());
            JsonElement exercise = root.GetProperty("exercises").EnumerateArray().Single();
            Assert.AreEqual(ownExercise, exercise.GetProperty("exerciseId").GetGuid());
            Assert.AreEqual("Holding", exercise.GetProperty("status").GetString());
            Assert.AreEqual(0, exercise.GetProperty("causes").GetArrayLength());
            JsonElement hold = exercise.GetProperty("recommendation");
            Assert.AreEqual("Hold", hold.GetProperty("kind").GetString());
            Assert.AreEqual(60m, hold.GetProperty("suggestedWeightKg").GetDecimal());
            Assert.AreEqual(8, hold.GetProperty("suggestedRepetitions").GetInt32());
            Assert.AreEqual("Cut", hold.GetProperty("bodyGoal").GetString());
            Assert.AreEqual("InRange", hold.GetProperty("holdReason").GetString());
            Assert.AreEqual("Im Cut: 60 kg mit 8 Wdh. halten. Mehr Wdh. sind ein Plus.", hold.GetProperty("text").GetString());
        }

        (JsonDocument bulk, JsonDocument bulkContext) = await AnalysisOfAsync(app, "other@example.test", "Rudern Fremd");
        using (bulk)
        using (bulkContext)
        {
            Assert.AreEqual("training-analysis-v5", bulk.RootElement.GetProperty("algorithmVersion").GetString());
            Assert.AreEqual("Bulk", bulk.RootElement.GetProperty("bodyGoal").GetString());
            JsonElement foreign = bulk.RootElement.GetProperty("exercises").EnumerateArray().Single();
            Assert.AreEqual(foreignExercise, foreign.GetProperty("exerciseId").GetGuid());
            Assert.AreEqual("Stagnating", foreign.GetProperty("status").GetString());
            Assert.AreEqual("ChangeStimulus", foreign.GetProperty("recommendation").GetProperty("kind").GetString());
            // The context names the considered goal even when the recommendation is not Hold.
            Assert.AreEqual("Bulk", bulkContext.RootElement.GetProperty("bodyGoal").GetString());
            JsonElement recommendation = bulkContext.RootElement.GetProperty("analysis").GetProperty("recommendation");
            Assert.AreEqual("ChangeStimulus", recommendation.GetProperty("kind").GetString());
            Assert.AreEqual(JsonValueKind.Null, recommendation.GetProperty("bodyGoal").ValueKind);
        }
    }

    /// <summary>
    /// Connects the assistant of <paramref name="email"/> and reads its training analysis and the context of
    /// <paramref name="exercise"/>.
    /// </summary>
    private async Task<(JsonDocument Analysis, JsonDocument Context)> AnalysisOfAsync(
        WebApplication app, string email, string exercise)
    {
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync(email, Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);
        IList<McpClientTool> tools = await mcp.ListToolsAsync(cancellationToken: TestContext.CancellationToken);
        string description = tools.Single(tool => tool.Name == "get_training_analysis").Description;
        Assert.Contains("-10 %", description);
        Assert.Contains("training-analysis-v5", description);
        JsonDocument analysis = await JsonAsync(mcp, "get_training_analysis", []);
        JsonDocument context = await JsonAsync(mcp, "get_exercise_context", new Dictionary<string, object?> { ["name"] = exercise });
        return (analysis, context);
    }

    private async Task SeedBodyGoalAsync(Guid userId, BodyGoalKind kind, DateOnly startDate, DateTime? endedAtUtc)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.BodyGoals.Add(new BodyGoal
        {
            Id = Guid.NewGuid(),
            Kind = kind,
            StartWeightKg = 85m,
            TargetWeightKg = 80m,
            StartDate = startDate,
            CreatedAtUtc = DateTime.UtcNow,
            EndedAtUtc = endedAtUtc,
            Version = 1,
        });
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    private async Task AssertOwnTrainingAnalysisAsync(McpClient mcp, Guid ownExercise)
    {
        using JsonDocument analysis = await JsonAsync(mcp, "get_training_analysis", []);
        JsonElement root = analysis.RootElement;
        Assert.AreEqual("training-analysis-v5", root.GetProperty("algorithmVersion").GetString());
        Assert.AreEqual("ThreeMonths", root.GetProperty("period").GetString());
        Assert.AreEqual(Iso(Today), root.GetProperty("through").GetString());
        JsonElement exercise = root.GetProperty("exercises").EnumerateArray().Single();
        Assert.AreEqual(ownExercise, exercise.GetProperty("exerciseId").GetGuid());
        Assert.AreEqual(3, exercise.GetProperty("sessions").GetInt32());
        Assert.AreEqual("Progressing", exercise.GetProperty("status").GetString());
        // 65 kg × (1 + 12/30); the warm-up set at 100 kg does not count.
        Assert.AreEqual(91m, exercise.GetProperty("bestEstimatedOneRepMaxKg").GetDecimal());
        Assert.AreEqual(13.75m, exercise.GetProperty("trend").GetProperty("estimatedOneRepMaxChangePercent").GetDecimal());
        Assert.AreEqual(0, exercise.GetProperty("fatigueSignals").GetArrayLength());
        Assert.AreEqual(0, exercise.GetProperty("causes").GetArrayLength());
        JsonElement recommendation = exercise.GetProperty("recommendation");
        Assert.AreEqual(0, recommendation.GetProperty("alternatives").GetArrayLength());
        Assert.AreEqual("IncreaseWeight", recommendation.GetProperty("kind").GetString());
        Assert.AreEqual(67.5m, recommendation.GetProperty("suggestedWeightKg").GetDecimal());
        Assert.AreEqual(JsonValueKind.Null, recommendation.GetProperty("sleepMinutes").ValueKind);
        JsonElement overall = root.GetProperty("overall");
        Assert.AreEqual(13, overall.GetProperty("weeks").GetArrayLength());
        Assert.IsFalse(overall.GetProperty("fatigued").GetBoolean());
    }

    [TestMethod]
    public async Task AssistantReadsExerciseContextAndAlternativesOfItsOwnerOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        Guid ownExercise = await SeedCustomExerciseAsync(owner, "Schrägbank Kontext");
        // Own exercises rank before the many chest-only base exercises with the same score.
        Guid ownAlternative = await SeedCustomExerciseAsync(owner, "Fliegende Kontext");
        Guid foreignExercise = await SeedCustomExerciseAsync(other, "Fliegende Fremd");
        TimeZoneInfo zone = Gainer.Core.Insights.LocalDays.Default;
        foreach (int daysAgo in new[] { 15, 8, 1 })
        {
            DateTime start = Gainer.Core.Insights.LocalDays.StartOfDayUtc(Today.AddDays(-daysAgo), zone).AddHours(9);
            await SeedStrengthWorkoutAsync(owner, "Eigen", start, null,
                (ownExercise, "Schrägbank Kontext", [("normal", 60m, 10), ("normal", 60m, 10), ("normal", 60m, 10)]));
            await SeedStrengthWorkoutAsync(other, "Fremd", start, null,
                (foreignExercise, "Fliegende Fremd", [("normal", 20m, 12)]));
        }
        await SeedContextPlansAsync(owner, ownExercise);
        // More than ten partial matches and an archived duplicate must not hide the exact active name.
        for (int index = 1; index <= 11; index++) await SeedCustomExerciseAsync(owner, $"Schrägbank Kontext {index}");
        await SeedCustomExerciseAsync(owner, "Schrägbank Kontext", archived: true);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        using (JsonDocument context = await JsonAsync(mcp, "get_exercise_context", new() { ["exerciseId"] = ownExercise }))
        {
            AssertOwnExerciseContext(context.RootElement, ownExercise);
        }

        using (JsonDocument byName = await JsonAsync(mcp, "get_exercise_context", new()
        {
            ["name"] = "schrägbank kontext",
            ["sessions"] = 1,
        }))
        {
            Assert.AreEqual(ownExercise, byName.RootElement.GetProperty("exercise").GetProperty("exerciseId").GetGuid());
            Assert.AreEqual(1, byName.RootElement.GetProperty("recentSessions").GetArrayLength());
        }

        using (JsonDocument alternatives = await JsonAsync(mcp, "get_exercise_alternatives", new()
        {
            ["exerciseId"] = ownExercise,
            ["limit"] = 20,
        }))
        {
            Guid[] ids = alternatives.RootElement.GetProperty("alternatives").EnumerateArray()
                .Select(item => item.GetProperty("exerciseId").GetGuid())
                .ToArray();
            Assert.Contains(ownAlternative, ids);
            Assert.DoesNotContain(ownExercise, ids);
            Assert.DoesNotContain(foreignExercise, ids);
            Assert.IsTrue(alternatives.RootElement.GetProperty("alternatives").EnumerateArray()
                .All(item => item.GetProperty("sharedPrimaryMuscles").EnumerateArray().Any(muscle => muscle.GetString() == "chest")));
        }

        Assert.IsTrue((await CallAsync(mcp, "get_exercise_context", new() { ["exerciseId"] = foreignExercise })).IsError);
        Assert.IsTrue((await CallAsync(mcp, "get_exercise_context", new() { ["name"] = "Fliegende Fremd" })).IsError);
        Assert.IsTrue((await CallAsync(mcp, "get_exercise_context", new() { ["name"] = "Kontext" })).IsError);
        Assert.IsTrue((await CallAsync(mcp, "get_exercise_context", [])).IsError);
        Assert.IsTrue((await CallAsync(mcp, "get_exercise_context", new() { ["name"] = new string('x', 161) })).IsError);
        Assert.IsTrue((await CallAsync(mcp, "get_exercise_context", new()
        {
            ["exerciseId"] = ownExercise,
            ["period"] = "all",
        })).IsError);
        Assert.IsTrue((await CallAsync(mcp, "get_exercise_context", new()
        {
            ["exerciseId"] = ownExercise,
            ["sessions"] = 0,
        })).IsError);
        Assert.IsTrue((await CallAsync(mcp, "get_exercise_alternatives", new() { ["exerciseId"] = foreignExercise })).IsError);
        Assert.IsTrue((await CallAsync(mcp, "get_exercise_alternatives", new()
        {
            ["exerciseId"] = ownExercise,
            ["limit"] = 0,
        })).IsError);
    }

    private static void AssertOwnExerciseContext(JsonElement root, Guid ownExercise)
    {
        Assert.AreEqual("ThreeMonths", root.GetProperty("period").GetString());
        JsonElement exercise = root.GetProperty("exercise");
        Assert.AreEqual(ownExercise, exercise.GetProperty("exerciseId").GetGuid());
        Assert.AreEqual("chest", exercise.GetProperty("primaryMuscles").EnumerateArray().Single().GetString());
        Assert.IsTrue(exercise.GetProperty("isCustom").GetBoolean());
        JsonElement plan = root.GetProperty("plans").EnumerateArray().Single();
        Assert.AreEqual("Brust Kontext", plan.GetProperty("planName").GetString());
        Assert.AreEqual(2, plan.GetProperty("position").GetInt32());
        Assert.AreEqual(2, plan.GetProperty("entryCount").GetInt32());
        Assert.AreEqual(4, plan.GetProperty("workingSets").GetInt32());
        JsonElement[] sessions = root.GetProperty("recentSessions").EnumerateArray().ToArray();
        Assert.HasCount(3, sessions);
        Assert.AreEqual(Iso(Today.AddDays(-1)), sessions[0].GetProperty("day").GetString());
        // 60 kg × (1 + 10/30)
        Assert.AreEqual(80m, sessions[0].GetProperty("bestEstimatedOneRepMaxKg").GetDecimal());
        Assert.AreEqual(1800m, sessions[0].GetProperty("volumeKgRepetitions").GetDecimal());
        Assert.AreEqual("Stagnating", root.GetProperty("analysis").GetProperty("status").GetString());
        Assert.AreEqual(JsonValueKind.Null, root.GetProperty("analysis").GetProperty("sessionDetails").ValueKind);
        JsonElement share = root.GetProperty("muscleShares").EnumerateArray().Single();
        Assert.AreEqual("chest", share.GetProperty("muscle").GetString());
        Assert.AreEqual("Primary", share.GetProperty("role").GetString());
        Assert.AreEqual(100m, share.GetProperty("sharePercent").GetDecimal());
    }

    /// <summary>An active plan with the exercise in second place and an archived plan that uses it too.</summary>
    private async Task SeedContextPlansAsync(Guid userId, Guid exerciseId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        DateTime now = DateTime.UtcNow;
        Guid active = Guid.NewGuid();
        Guid archived = Guid.NewGuid();
        context.TrainingPlans.AddRange(
            Plan(active, "Brust Kontext", null, 0, archived: false, now),
            Plan(archived, "Alt Kontext", null, 1, archived: true, now));
        context.TrainingPlanEntries.AddRange(
            PlanEntry(active, 0, await SeedCustomExerciseAsync(userId, "Dips Plan"), 0, 3, null, null),
            PlanEntry(active, 1, exerciseId, 2, 4, null, null),
            PlanEntry(archived, 0, exerciseId, 0, 5, null, null));
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    private async Task<Guid> SeedCustomExerciseAsync(Guid userId, string name, bool archived = false)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        DateTime now = DateTime.UtcNow;
        var exercise = new Exercise
        {
            Id = Guid.NewGuid(),
            OwnerUserId = userId,
            Name = name,
            PrimaryMuscles = ["chest"],
            IsArchived = archived,
            CreatedAtUtc = now,
            UpdatedAtUtc = now,
            Version = 1,
        };
        context.Exercises.Add(exercise);
        await context.SaveChangesAsync(TestContext.CancellationToken);
        return exercise.Id;
    }

    private static string Iso(DateOnly date) => date.ToString("yyyy-MM-dd", System.Globalization.CultureInfo.InvariantCulture);

    private sealed record StageFourSeed(Guid PushPlanId, Guid PullPlanId, Guid ArchivedPlanId, Guid BodyGoalId);

    [TestMethod]
    public async Task CodesAreSingleUseAndBoundToTheVerifier()
    {
        await using WebApplication app = await CreateApplicationAsync();
        await CreateUserAsync(app, "owner@example.test");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        TokenResponse appTokens = await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        using HttpClient anonymous = CreateClient(app);
        string clientId = await RegisterAsync(anonymous, TestContext.CancellationToken);
        string verifier = NewVerifier();

        string code = await ApproveAsync(anonymous, authenticator, clientId, Challenge(verifier));
        using HttpResponseMessage wrongVerifier = await anonymous.PostAsync("/api/v1/oauth/token", CodeForm(clientId, code, NewVerifier()), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.BadRequest, wrongVerifier.StatusCode);
        Assert.AreEqual("invalid_grant", await ErrorAsync(wrongVerifier));

        string second = await ApproveAsync(anonymous, authenticator, clientId, Challenge(verifier));
        using HttpResponseMessage first = await anonymous.PostAsync("/api/v1/oauth/token", CodeForm(clientId, second, verifier), TestContext.CancellationToken);
        using HttpResponseMessage replay = await anonymous.PostAsync("/api/v1/oauth/token", CodeForm(clientId, second, verifier), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.OK, first.StatusCode);
        Assert.AreEqual(HttpStatusCode.BadRequest, replay.StatusCode);
        Assert.AreEqual("invalid_grant", await ErrorAsync(replay));

        // An app refresh token is no connector grant, and rejecting it leaves the app session intact.
        using HttpResponseMessage appRefresh = await anonymous.PostAsync("/api/v1/oauth/token", Form(
            ("grant_type", "refresh_token"), ("client_id", clientId), ("refresh_token", appTokens.RefreshToken)), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.BadRequest, appRefresh.StatusCode);
        using HttpResponseMessage appStillRefreshes = await BearerTestClient.RefreshAsync(anonymous, appTokens.RefreshToken);
        Assert.AreEqual(HttpStatusCode.OK, appStillRefreshes.StatusCode);

        // A connector refresh token works only for its own client and not at the app endpoint.
        OAuthTokens connector = (await first.Content.ReadFromJsonAsync<OAuthTokens>(TestContext.CancellationToken))!;
        string otherClient = await RegisterAsync(anonymous, TestContext.CancellationToken);
        using HttpResponseMessage foreignClient = await anonymous.PostAsync("/api/v1/oauth/token", Form(
            ("grant_type", "refresh_token"), ("client_id", otherClient), ("refresh_token", connector.RefreshToken)), TestContext.CancellationToken);
        using HttpResponseMessage atAppEndpoint = await BearerTestClient.RefreshAsync(anonymous, connector.RefreshToken);
        using HttpResponseMessage ownClient = await anonymous.PostAsync("/api/v1/oauth/token", Form(
            ("grant_type", "refresh_token"), ("client_id", clientId), ("refresh_token", connector.RefreshToken)), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.BadRequest, foreignClient.StatusCode);
        Assert.AreEqual(HttpStatusCode.Unauthorized, atAppEndpoint.StatusCode);
        Assert.AreEqual(HttpStatusCode.OK, ownClient.StatusCode);
    }

    [TestMethod]
    public async Task ReconnectingReplacesTheConnectionAndLogoutEverywhereEndsIt()
    {
        await using WebApplication app = await CreateApplicationAsync();
        await CreateUserAsync(app, "owner@example.test");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        using HttpClient anonymous = CreateClient(app);
        string clientId = await RegisterAsync(anonymous, TestContext.CancellationToken);

        OAuthTokens first = await ExchangeAsync(anonymous, authenticator, clientId);
        OAuthTokens second = await ExchangeAsync(anonymous, authenticator, clientId);

        List<ConnectorSessionResponse>? listed = await appClient.GetFromJsonAsync<List<ConnectorSessionResponse>>(
            "/api/v1/auth/connectors", TestContext.CancellationToken);
        Assert.HasCount(1, listed!);
        Assert.AreEqual(HttpStatusCode.Unauthorized, await McpStatusAsync(app, first.AccessToken));
        Assert.AreNotEqual(HttpStatusCode.Unauthorized, await McpStatusAsync(app, second.AccessToken));

        using HttpResponseMessage logoutAll = await appClient.PostAsync("/api/v1/auth/logout-all", content: null, TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.NoContent, logoutAll.StatusCode);
        Assert.AreEqual(HttpStatusCode.Unauthorized, await McpStatusAsync(app, second.AccessToken));
    }

    private async Task<OAuthTokens> ExchangeAsync(HttpClient client, SoftwarePasskeyAuthenticator authenticator, string clientId)
    {
        string verifier = NewVerifier();
        string code = await ApproveAsync(client, authenticator, clientId, Challenge(verifier));
        using HttpResponseMessage response = await client.PostAsync("/api/v1/oauth/token", CodeForm(clientId, code, verifier), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.OK, response.StatusCode, await response.Content.ReadAsStringAsync(TestContext.CancellationToken));
        return (await response.Content.ReadFromJsonAsync<OAuthTokens>(TestContext.CancellationToken))!;
    }

    private async Task<HttpStatusCode> McpStatusAsync(WebApplication app, string accessToken)
    {
        using HttpClient client = CreateClient(app);
        client.UseAccessToken(accessToken);
        using HttpResponseMessage response = await client.PostAsJsonAsync("/api/v1/mcp", new { }, TestContext.CancellationToken);
        return response.StatusCode;
    }

    private async Task<(string ClientId, OAuthTokens Tokens)> ConnectAsync(WebApplication app, SoftwarePasskeyAuthenticator authenticator)
    {
        using HttpClient anonymous = CreateClient(app);
        string clientId = await RegisterAsync(anonymous, TestContext.CancellationToken);
        string verifier = NewVerifier();
        string code = await ApproveAsync(anonymous, authenticator, clientId, Challenge(verifier));
        using HttpResponseMessage response = await anonymous.PostAsync("/api/v1/oauth/token", CodeForm(clientId, code, verifier), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.OK, response.StatusCode, await response.Content.ReadAsStringAsync(TestContext.CancellationToken));
        OAuthTokens tokens = (await response.Content.ReadFromJsonAsync<OAuthTokens>(TestContext.CancellationToken))!;
        Assert.AreEqual("Bearer", tokens.TokenType);
        return (clientId, tokens);
    }

    private async Task<string> ApproveAsync(HttpClient client, SoftwarePasskeyAuthenticator authenticator, string clientId, string challenge)
    {
        using HttpResponseMessage page = await client.GetAsync(AuthorizeUrl(clientId, RedirectUri, challenge), TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.OK, page.StatusCode);
        string request = ProtectedRequest(await page.Content.ReadAsStringAsync(TestContext.CancellationToken));

        using HttpResponseMessage optionsResponse = await client.PostAsync("/api/v1/auth/passkeys/request-options", content: null, TestContext.CancellationToken);
        PasskeyOptionsResponse options = (await optionsResponse.Content.ReadFromJsonAsync<PasskeyOptionsResponse>(TestContext.CancellationToken))!;
        using HttpResponseMessage approved = await client.PostAsJsonAsync(
            "/api/v1/oauth/authorize/approve",
            new { request, state = options.State, credentialJson = authenticator.SignIn(options.OptionsJson) },
            TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.OK, approved.StatusCode, await approved.Content.ReadAsStringAsync(TestContext.CancellationToken));
        using JsonDocument body = JsonDocument.Parse(await approved.Content.ReadAsStringAsync(TestContext.CancellationToken));
        var redirect = new Uri(body.RootElement.GetProperty("redirectUri").GetString()!);
        Assert.StartsWith(RedirectUri, redirect.ToString());
        Dictionary<string, string?> query = Query(redirect);
        Assert.AreEqual("xyz", query["state"]);
        return query["code"]!;
    }

    private static FormUrlEncodedContent CodeForm(string clientId, string code, string verifier) => Form(
        ("grant_type", "authorization_code"),
        ("client_id", clientId),
        ("code", code),
        ("redirect_uri", RedirectUri),
        ("code_verifier", verifier));

    private async Task<McpClient> ConnectMcpAsync(WebApplication app, string accessToken, McpClientOptions? options = null)
    {
        HttpClient http = CreateClient(app);
        http.DefaultRequestHeaders.Authorization = new AuthenticationHeaderValue("Bearer", accessToken);
        var transport = new HttpClientTransport(
            new HttpClientTransportOptions { Endpoint = new Uri(BaseAddress + "/api/v1/mcp") },
            http,
            null,
            true);
        return await McpClient.CreateAsync(transport, options, null, TestContext.CancellationToken);
    }

    private async Task<CallToolResult> CallAsync(McpClient mcp, string tool, Dictionary<string, object?> arguments) =>
        await mcp.CallToolAsync(tool, arguments, cancellationToken: TestContext.CancellationToken);

    private static string Text(CallToolResult result) =>
        string.Join("\n", result.Content.OfType<TextContentBlock>().Select(block => block.Text));

    private async Task RegisterPasskeyAsync(HttpClient client, SoftwarePasskeyAuthenticator authenticator)
    {
        using HttpResponseMessage optionsResponse = await client.PostAsync("/api/v1/auth/passkeys/creation-options", content: null, TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.OK, optionsResponse.StatusCode, await optionsResponse.Content.ReadAsStringAsync(TestContext.CancellationToken));
        PasskeyOptionsResponse options = (await optionsResponse.Content.ReadFromJsonAsync<PasskeyOptionsResponse>(TestContext.CancellationToken))!;
        using HttpResponseMessage response = await client.PostAsJsonAsync(
            "/api/v1/auth/passkeys",
            new RegisterPasskeyRequest(authenticator.Register(options.OptionsJson), options.State, "iPhone"),
            TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.Created, response.StatusCode, await response.Content.ReadAsStringAsync(TestContext.CancellationToken));
    }

    private async Task<Guid> SeedWorkoutAsync(Guid userId, string title)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var handler = new WorkoutMutationHandler(context, new CurrentUser(userId), TimeProvider.System, null);
        Guid workoutId = Guid.NewGuid();
        await handler.CreateAsync(
            CreateWorkoutMutation.Create(
                MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
                new WorkoutValues(workoutId, title, null, Started, Started.AddHours(1), "exercise", null, null, [])),
            TestContext.CancellationToken);
        return workoutId;
    }

    private async Task<JsonDocument> JsonAsync(McpClient mcp, string tool, Dictionary<string, object?> arguments)
    {
        CallToolResult result = await CallAsync(mcp, tool, arguments);
        Assert.IsFalse(result.IsError ?? false, $"{tool}: {Text(result)}");
        return JsonDocument.Parse(Text(result));
    }

    /// <summary>A nutrition day with one entry yesterday and an active goal for the user.</summary>
    private async Task SeedOwnDataAsync(Guid userId, string product, BodyGoalKind goal)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        DateTime now = DateTime.UtcNow;
        var day = new NutritionDay
        {
            Id = Guid.NewGuid(),
            LocalDate = Today.AddDays(-1),
            CreatedAtUtc = now,
            UpdatedAtUtc = now,
            Version = 1,
        };
        day.Entries.Add(new NutritionEntry
        {
            Id = Guid.NewGuid(),
            NutritionDayId = day.Id,
            Meal = MealType.Breakfast,
            Position = 0,
            ProductName = product,
            AmountGrams = 80m,
            Kilocalories = 300m,
            ProteinGrams = 10m,
            BasisGrams = 100m,
            KilocaloriesPerBasis = 375m,
            ProteinGramsPerBasis = 12.5m,
        });
        context.NutritionDays.Add(day);
        context.BodyGoals.Add(new BodyGoal
        {
            Id = Guid.NewGuid(),
            Kind = goal,
            StartWeightKg = 85m,
            TargetWeightKg = 80m,
            StartDate = Today.AddDays(-30),
            CreatedAtUtc = now,
            Version = 1,
        });
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    private async Task SeedCheckInAsync(Guid userId, DateOnly date, decimal weightKg, int? sleepMinutes = null)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.DailyCheckIns.Add(new DailyCheckIn
        {
            Id = Guid.NewGuid(),
            LocalDate = date,
            WeightKg = weightKg,
            Steps = 9000,
            SleepMinutes = sleepMinutes,
            RestingHrvMs = 52,
            BodyFatPercent = 15.2m,
            LeanBodyMassKg = 69.1m,
            CreatedAtUtc = DateTime.UtcNow,
            UpdatedAtUtc = DateTime.UtcNow,
            Version = 1,
        });
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    /// <param name="configureServices">Replaces services after the API registered them, e.g. to inject a failure.</param>
    private async Task<WebApplication> CreateApplicationAsync(Action<IServiceCollection>? configureServices = null)
    {
        connectionString = await PostgreSqlTestFixture.CreateMigratedDatabaseAsync();

        string keyRingPath = Path.Combine(Path.GetTempPath(), $"gainer-connector-flow-{Guid.NewGuid():N}");
        keyRingPaths.Add(keyRingPath);
        var builder = WebApplication.CreateBuilder();
        builder.Logging.ClearProviders();
        builder.WebHost.UseTestServer();
        builder.Configuration["ConnectionStrings:gainer-db"] = connectionString;
        builder.Configuration[GainerIdentityOptions.DataProtectionKeysPathConfigurationKey] = keyRingPath;
        builder.Configuration[GainerIdentityOptions.PasskeyServerDomainConfigurationKey] = "gainer.markfort.xyz";
        builder.AddGainerApi();
        builder.AddGainerPersistence();
        builder.AddGainerIdentity();
        // The food catalog answers from memory: no Open Food Facts call in tests.
        builder.Services.AddSingleton<IExternalFoodCatalog, FakeFoodCatalog>();
        configureServices?.Invoke(builder.Services);
        var app = builder.Build();
        app.MapGainerApi();
        await app.StartAsync(TestContext.CancellationToken);
        return app;
    }

    private static async Task<Guid> CreateUserAsync(WebApplication app, string email)
    {
        await using AsyncServiceScope scope = app.Services.CreateAsyncScope();
        UserManager<AppUser> userManager = scope.ServiceProvider.GetRequiredService<UserManager<AppUser>>();
        var user = new AppUser
        {
            Id = Guid.NewGuid(),
            UserName = email,
            Email = email,
            EmailConfirmed = true,
            IsActive = true,
        };
        IdentityResult result = await userManager.CreateAsync(user, Password);
        Assert.IsTrue(result.Succeeded, string.Join(", ", result.Errors.Select(error => error.Code)));
        return user.Id;
    }

    private static HttpClient CreateClient(WebApplication app)
    {
        HttpClient client = app.GetTestClient();
        client.BaseAddress = new Uri(BaseAddress);
        return client;
    }

    private sealed record CurrentUser(Guid Value) : IUserContext
    {
        Guid? IUserContext.UserId => Value;
    }

    private sealed record OAuthTokens(
        [property: System.Text.Json.Serialization.JsonPropertyName("access_token")] string AccessToken,
        [property: System.Text.Json.Serialization.JsonPropertyName("token_type")] string TokenType,
        [property: System.Text.Json.Serialization.JsonPropertyName("expires_in")] int ExpiresIn,
        [property: System.Text.Json.Serialization.JsonPropertyName("refresh_token")] string RefreshToken,
        [property: System.Text.Json.Serialization.JsonPropertyName("scope")] string? Scope = null);

    public TestContext TestContext { get; set; } = null!;

    /// <summary>A snake_case name in backticks, as the skill writes tool names.</summary>
    [GeneratedRegex("`([a-z]+(?:_[a-z]+)+)`")]
    private static partial Regex ToolNamePattern();
}
