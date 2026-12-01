using System.Globalization;
using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.BodyTracking;
using Gainer.Core.Insights;
using Gainer.Core.Mutations;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>
/// preview_nutrition_targets and apply_calculated_nutrition_targets: own data only, speaking errors for missing data,
/// and a new target phase only after the user's confirmation.
/// </summary>
public sealed partial class ConnectorFlowTests
{
    private const string Preview = "preview_nutrition_targets";
    private const string Apply = "apply_calculated_nutrition_targets";
    private const string FixtureFourTargets = "Trainingstag 3.138 kcal, Ruhetag 2.730 kcal";

    private static readonly string[] OwnSessionOrigins = ["suggested"];
    private static readonly string[] OverrideSessionOrigins = ["suggested", "manual"];

    [TestMethod]
    public async Task AssistantCalculatesAndAppliesTargetsOnlyForItsOwner()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        await SeedCalculatorDataAsync(other, BodyGoalKind.Cut, 99m, workouts: 12);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        Guid phone = await RegisterWriterAsync(appClient, SyncProtocol.TrainingMergeVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        // The input schema names the values as the derivation spells them.
        McpClientTool previewTool = (await mcp.ListToolsAsync(cancellationToken: TestContext.CancellationToken))
            .Single(tool => tool.Name == Preview);
        string schema = previewTool.JsonSchema.GetRawText();
        Assert.Contains("veryActive", schema);
        Assert.Contains("quick", schema);
        Assert.Contains("perWeek", schema);

        // One error names every missing input and where it comes from; the other user's data fill none of them.
        string nothing = await ToolErrorAsync(mcp, Preview, []);
        Assert.Contains("birthDate, heightCm, sex", nothing);
        Assert.Contains("Persönliche Daten", nothing);
        Assert.Contains("no active body goal", nothing);
        Assert.Contains("check-in", nothing);
        Assert.Contains("dailyActivityLevel is required", nothing);
        await SeedProfileAsync(owner, AdultProfile(Today.AddYears(-22)));
        string noGoal = await ToolErrorAsync(mcp, Preview, []);
        Assert.Contains("no active body goal", noGoal);
        Assert.DoesNotContain("Persönliche Daten", noGoal);
        await SeedBodyGoalAsync(owner, BodyGoalKind.Bulk);
        string noWeight = await ToolErrorAsync(mcp, Preview, []);
        Assert.Contains("check-in", noWeight);
        Assert.DoesNotContain("Persönliche Daten", noWeight);
        Assert.DoesNotContain("body goal", noWeight);
        await SeedCheckInAsync(owner, Today.AddDays(-1), 80.47m);
        await SeedStrengthSessionsAsync(owner, 8);
        // One step day suggests no daily activity, and the quick mode needs its level.
        Assert.Contains("dailyActivityLevel is required", await ToolErrorAsync(mcp, Preview, []));
        Assert.Contains("palLevel is required", await ToolErrorAsync(mcp, Preview, new() { ["mode"] = "quick" }));
        Assert.Contains("proteinGPerKg", await ToolErrorAsync(mcp, Preview, Sedentary(("proteinGPerKg", 3))));
        Assert.Contains("Each session needs", await ToolErrorAsync(
            mcp, Preview, Sedentary(("sessions", new[] { new { kind = "strength", perWeek = 2 } }))));

        Guid ownGoal = await ActiveGoalIdAsync(owner);
        await AssertFixtureFourPreviewAsync(mcp, ownGoal);
        await AssertOverridesAsync(mcp);

        // The first call only asks; the second one needs an app that knows the derivation (protocol 8).
        string token = await ApplyTokenAsync(mcp, Sedentary(), "Neues Kalorienziel ab heute: " + FixtureFourTargets +
            " (Aufbau, +10 %). Übernehmen?");
        Assert.IsNull(await TargetScheduleAsync(owner));
        string oldApp = await ToolErrorAsync(mcp, Apply, Sedentary(("confirmationToken", token)));
        Assert.Contains("update the app", oldApp);
        Assert.IsNull(await TargetScheduleAsync(owner));
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion, phone);

        (await WriteAsync(mcp, Apply, Sedentary(("confirmationToken", token)))).Dispose();

        NutritionTargetVersionDraft stored = AssertSingleCalculatedVersion(await TargetScheduleAsync(owner), ownGoal);
        Assert.AreEqual(3138m, stored.Kilocalories);
        Assert.AreEqual(2730m, stored.RestDay!.Kilocalories);
        Assert.AreEqual(452m, stored.CarbohydrateGrams);
        Assert.AreEqual(350m, stored.RestDay.CarbohydrateGrams);
        Assert.AreEqual("Mifflin-St Jeor 1.830 · Alltag ×1,35 + Sport 116 · +10 % (Aufbau, moderat)", stored.Reason);
        using (JsonDocument targets = await JsonAsync(mcp, "get_nutrition_targets", []))
        {
            JsonElement version = targets.RootElement.GetProperty("versions").EnumerateArray().Single();
            Assert.AreEqual("Calculated", version.GetProperty("origin").GetString());
            Assert.AreEqual(2730, version.GetProperty("derivation").GetProperty("results").GetProperty("restDayKcal").GetInt32());
        }

        await AssertChangedValuesNeedANewConfirmationAsync(mcp, owner, ownGoal, stored.TargetVersionId);
        Assert.IsNull(await TargetScheduleAsync(other));
    }

    [TestMethod]
    public async Task CalculatedTargetEndsTheRunningOneYesterdayAndRefusesMinors()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);
        await SeedProfileAsync(owner, AdultProfile(Today.AddYears(-18).AddDays(1)));
        await SeedBodyGoalAsync(owner, BodyGoalKind.Maintain);
        await SeedTargetAsync(owner, Today.AddDays(-5));
        Dictionary<string, object?> quick = new() { ["mode"] = "quick", ["palLevel"] = "moderate", ["weightKg"] = 80 };

        Assert.Contains("only for adults", await ToolErrorAsync(mcp, Preview, quick));
        Assert.Contains("only for adults", await ToolErrorAsync(mcp, Apply, quick));
        await ChangeBirthDateAsync(owner, new DateOnly(1996, 1, 15));

        // The kcal depend on the age of today, so the question is compared with the preview.
        string kilocalories;
        using (JsonDocument preview = await JsonAsync(mcp, Preview, quick))
        {
            // A given weight needs no check-in and counts as manual; the quick mode has no rest day.
            JsonElement derivation = preview.RootElement.GetProperty("derivation");
            kilocalories = derivation.GetProperty("results").GetProperty("trainingDayKcal").GetInt32()
                .ToString("#,##0", CultureInfo.GetCultureInfo("de-DE"));
            Assert.AreEqual("manual", derivation.GetProperty("inputOrigins").GetProperty("weightKg").GetString());
            Assert.IsTrue(IsEmpty(derivation.GetProperty("results"), "restDayKcal"));
            Assert.AreEqual(0, derivation.GetProperty("rateTargetKgPerWeek").GetDouble());
            Assert.IsTrue(IsEmpty(preview.RootElement, "weightCheckInDate"));
        }

        string token = await ApplyTokenAsync(mcp, quick, $"Neues Kalorienziel ab heute: {kilocalories} kcal " +
            "(Halten, ±0 %). Das aktuelle Ziel endet gestern. Übernehmen?");
        using (JsonDocument saved = await WriteAsync(mcp, Apply, new(quick) { ["confirmationToken"] = token }))
        {
            Assert.Contains("kcal", saved.RootElement.GetProperty("summary").GetString()!);
        }

        NutritionTargetScheduleSnapshot schedule = (await TargetScheduleAsync(owner))!;
        Assert.HasCount(2, schedule.Versions);
        Assert.AreEqual(Today.AddDays(-1), schedule.Versions[0].EffectiveUntil);
        Assert.AreEqual(Today, schedule.Versions[1].EffectiveFrom);
        Assert.AreEqual(NutritionGoalCategory.Maintenance, schedule.Versions[1].Category);
        Assert.IsNull(schedule.Versions[1].RestDay);
        Assert.IsNull(schedule.Versions[1].SaltGrams);
    }

    [TestMethod]
    public async Task ATargetOfTodayIsReplacedAndABegunPlannedOneIsExplained()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        await ConfirmAndWriteAsync(mcp, "set_nutrition_targets", ManualTarget(2300m));
        Guid firstId = (await TargetScheduleAsync(owner))!.Versions.Single().TargetVersionId;
        // The server never removes a version that has begun, so the new target of today keeps its ID; the question says
        // that today's target is replaced, not that one ends yesterday.
        using (JsonDocument asked = await JsonAsync(mcp, "set_nutrition_targets", ManualTarget(2200m)))
        {
            string question = asked.RootElement.GetProperty("summary").GetString()!;
            Assert.Contains("Das Ziel von heute wird ersetzt. Übernehmen?", question);
            Assert.DoesNotContain("Vortag", question);
            Assert.DoesNotContain("entfallen", question);
        }

        await ConfirmAndWriteAsync(mcp, "set_nutrition_targets", ManualTarget(2200m));

        NutritionTargetVersionDraft replaced = (await TargetScheduleAsync(owner))!.Versions.Single();
        Assert.AreEqual(firstId, replaced.TargetVersionId);
        Assert.AreEqual(2200m, replaced.Kilocalories);

        // A version dated tomorrow in UTC has begun for the server, unless the local day already is that day.
        DateOnly planned = DateOnly.FromDateTime(DateTime.UtcNow).AddDays(1);
        await ConfirmAndWriteAsync(mcp, "set_nutrition_targets",
            new(ManualTarget(2000m)) { ["effectiveFrom"] = Iso(planned) });
        if (planned > Today)
        {
            string refused = await ToolErrorAsync(mcp, "set_nutrition_targets", ManualTarget(2100m));
            Assert.Contains($"planned target from {planned:dd.MM.yyyy} can no longer be removed", refused);

            // A calculated target has no start argument: the error says when it works again.
            await SeedProfileAsync(owner, AdultProfile(new DateOnly(1996, 1, 15)));
            await SeedBodyGoalAsync(owner, BodyGoalKind.Maintain);
            string calculated = await ToolErrorAsync(mcp, Apply,
                new() { ["mode"] = "quick", ["palLevel"] = "moderate", ["weightKg"] = 80 });
            Assert.Contains($"works again from {planned:dd.MM.yyyy}", calculated);
            Assert.DoesNotContain("as the start", calculated);
        }
    }

    /// <summary>
    /// The coaching session: an own pace with body fat and compared paces in one call, the loss limit, the daily level
    /// of the current target as fallback, and no body-goal hint for a goal created again unchanged.
    /// </summary>
    [TestMethod]
    public async Task AssistantComparesOwnPacesAndReusesTheStoredDailyLevel()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        await SeedCalculatorDataAsync(other, BodyGoalKind.Cut, 99m, workouts: 0);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);
        await SeedProfileAsync(owner, AdultProfile(Today.AddYears(-22)));
        (await WriteAsync(mcp, "set_body_goal", CutGoal())).Dispose();
        await SeedCheckInAsync(owner, Today.AddDays(-1), 81.5m);

        Dictionary<string, object?> ownPace = Sedentary(("ratePercent", 25), ("bodyFatPercent", 23));
        using (JsonDocument preview = await JsonAsync(mcp, Preview, new(ownPace)
        {
            ["scenarios"] = new object[] { new { rate = "fast" }, new { ratePercent = 40 } },
        }))
        {
            JsonElement root = preview.RootElement;
            JsonElement inputs = root.GetProperty("derivation").GetProperty("inputs");
            Assert.AreEqual(25, inputs.GetProperty("customRatePercent").GetInt32());
            Assert.IsTrue(IsEmpty(inputs, "rate"));
            Assert.AreEqual(23, inputs.GetProperty("bodyFatPercent").GetDouble());
            Assert.AreEqual("manual", root.GetProperty("derivation").GetProperty("inputOrigins")
                .GetProperty("bodyFatPercent").GetString());
            Assert.IsGreaterThan(0, root.GetProperty("derivation").GetProperty("formulaResults")
                .GetProperty("comparisons").GetProperty("katchMcArdleKcal").GetInt32());

            JsonElement pace = root.GetProperty("pace");
            Assert.AreEqual(-25, pace.GetProperty("ratePercent").GetInt32());
            Assert.IsLessThan(0, pace.GetProperty("adjustmentKcal").GetInt32());
            double percent = pace.GetProperty("percentBodyWeightPerWeek").GetDouble();
            Assert.IsTrue(percent is < 0 and >= -1, $"{percent}");
            JsonElement projection = root.GetProperty("goalProjection");
            Assert.AreEqual(-5.5, projection.GetProperty("remainingKg").GetDouble());
            Assert.IsLessThan(projection.GetProperty("maxWeeks").GetInt32(), projection.GetProperty("minWeeks").GetInt32());
            Assert.AreEqual(62.8, root.GetProperty("leanMass").GetProperty("leanMassKg").GetDouble());

            JsonElement[] scenarios = [.. root.GetProperty("scenarios").EnumerateArray()];
            Assert.HasCount(2, scenarios);
            Assert.AreEqual("Fast", scenarios[0].GetProperty("rate").GetString());
            Assert.AreEqual(-20, scenarios[0].GetProperty("pace").GetProperty("ratePercent").GetInt32());
            Assert.Contains("fastRate", Strings(scenarios[0].GetProperty("warnings")));
            Assert.IsTrue(IsEmpty(scenarios[0], "error"));
            Assert.Contains("1 % of the body weight", scenarios[1].GetProperty("error").GetString()!);
            Assert.IsTrue(IsEmpty(scenarios[1], "targets"));
        }

        // The limit is in the calculator, not in the prompt; rate and ratePercent exclude each other.
        string tooFast = await ToolErrorAsync(mcp, Preview, Sedentary(("ratePercent", 40)));
        Assert.Contains("at most ratePercent 3", tooFast);
        Assert.Contains("either rate or ratePercent", await ToolErrorAsync(
            mcp, Preview, Sedentary(("rate", "slow"), ("ratePercent", 10))));
        Assert.Contains("1 to 15 to gain", await ToolErrorAsync(
            mcp, Preview, Sedentary(("ratePercent", 0))));

        await ConfirmAndWriteAsync(mcp, Apply, ownPace);
        JsonElement stored = (await TargetScheduleAsync(owner))!.Versions.Single().Derivation!.Value;
        Assert.AreEqual(25, stored.GetProperty("inputs").GetProperty("customRatePercent").GetInt32());
        Assert.AreEqual("manual", stored.GetProperty("inputOrigins").GetProperty("dailyActivityLevel").GetString());
        Assert.Contains("eigenes Tempo", (await TargetScheduleAsync(owner))!.Versions.Single().Reason!);

        // One step day suggests nothing: the daily level of the current target applies and says so. The body fat of
        // the newest check-in (a scale through Apple Health) is the default.
        await SetBodyFatAsync(owner, Today.AddDays(-1), 22.5m);
        using (JsonDocument again = await JsonAsync(mcp, Preview, []))
        {
            JsonElement derivation = again.RootElement.GetProperty("derivation");
            Assert.AreEqual(22.5, derivation.GetProperty("inputs").GetProperty("bodyFatPercent").GetDouble());
            Assert.AreEqual("checkIn", derivation.GetProperty("inputOrigins").GetProperty("bodyFatPercent").GetString());
            Assert.AreEqual(Iso(Today.AddDays(-1)), again.RootElement.GetProperty("bodyFatCheckInDate").GetString());
            Assert.AreEqual("sedentary", derivation.GetProperty("inputs").GetProperty("dailyActivityLevel").GetString());
            Assert.AreEqual("previousTarget",
                derivation.GetProperty("inputOrigins").GetProperty("dailyActivityLevel").GetString());
            Assert.AreEqual(-15, derivation.GetProperty("results").GetProperty("ratePercent").GetInt32());
        }

        // The same goal created again gets a new ID but is no change, so there is no body-goal hint.
        await ConfirmAndWriteAsync(mcp, "set_body_goal", CutGoal());
        Assert.AreNotEqual(
            stored.GetProperty("bodyGoal").GetProperty("id").GetGuid(), await ActiveGoalIdAsync(owner));
        using (JsonDocument targets = await JsonAsync(mcp, "get_nutrition_targets", []))
        {
            Assert.IsTrue(IsEmpty(targets.RootElement, "recalculationHint"), targets.RootElement.GetRawText());
        }

        await ConfirmAndWriteAsync(mcp, "set_body_goal", new(CutGoal()) { ["targetWeightKg"] = 74m });
        using (JsonDocument targets = await JsonAsync(mcp, "get_nutrition_targets", []))
        {
            Assert.AreEqual("BodyGoal",
                targets.RootElement.GetProperty("recalculationHint").GetProperty("reason").GetString());
        }

        Assert.IsNull(await TargetScheduleAsync(other));
    }

    private async Task SetBodyFatAsync(Guid userId, DateOnly day, decimal bodyFatPercent)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        DailyCheckIn checkIn = await context.DailyCheckIns.SingleAsync(
            item => item.LocalDate == day, TestContext.CancellationToken);
        checkIn.BodyFatPercent = bodyFatPercent;
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    private static Dictionary<string, object?> CutGoal() => new()
    {
        ["kind"] = "Cut",
        ["targetWeightKg"] = 76m,
        ["startWeightKg"] = 80.5m,
        ["startDate"] = Iso(Today.AddDays(-28)),
    };

    private async Task AssertFixtureFourPreviewAsync(McpClient mcp, Guid ownGoal)
    {
        using JsonDocument preview = await JsonAsync(mcp, Preview, Sedentary());
        JsonElement root = preview.RootElement;
        Assert.AreEqual(Iso(Today), root.GetProperty("effectiveFrom").GetString());
        Assert.AreEqual(Iso(Today.AddDays(-1)), root.GetProperty("weightCheckInDate").GetString());
        JsonElement derivation = root.GetProperty("derivation");
        foreach (string results in new[] { "formulaResults", "results" })
        {
            Assert.AreEqual(2730, derivation.GetProperty(results).GetProperty("restDayKcal").GetInt32(), results);
            Assert.AreEqual(3138, derivation.GetProperty(results).GetProperty("trainingDayKcal").GetInt32(), results);
        }

        Assert.AreEqual(80.47, derivation.GetProperty("inputs").GetProperty("weightKg").GetDouble());
        Assert.AreEqual(0.3296363636363636, derivation.GetProperty("rateTargetKgPerWeek").GetDouble(), 1e-12);
        Assert.AreEqual(ownGoal, derivation.GetProperty("bodyGoal").GetProperty("id").GetGuid());
        Assert.AreEqual("bulk", derivation.GetProperty("bodyGoal").GetProperty("kind").GetString());
        Assert.IsFalse(derivation.GetProperty("adjustedByUser").GetBoolean());
        JsonElement origins = derivation.GetProperty("inputOrigins");
        Assert.AreEqual("checkIn", origins.GetProperty("weightKg").GetString());
        Assert.AreEqual("manual", origins.GetProperty("dailyActivityLevel").GetString());
        Assert.AreSequenceEqual(OwnSessionOrigins, Strings(origins.GetProperty("sessions")));
        // The other user's twelve workouts do not count: 8 workouts of 75 minutes in 4 weeks.
        JsonElement suggestion = root.GetProperty("activitySuggestion");
        JsonElement session = suggestion.GetProperty("sessions").EnumerateArray().Single();
        Assert.AreEqual(2, session.GetProperty("perWeek").GetDouble());
        Assert.AreEqual("8 Krafttrainings in 4 Wochen, Ø 75 min", session.GetProperty("text").GetString());
        Assert.AreEqual(1, suggestion.GetProperty("stepDays").GetInt32());
        // Without enough nutrition days nothing is blended, and the reason is named.
        JsonElement observed = root.GetProperty("observedExpenditure");
        Assert.IsFalse(observed.GetProperty("applied").GetBoolean());
        Assert.Contains("notEnoughCompleteDays", Strings(observed.GetProperty("reasons")));
        Assert.IsTrue(IsEmpty(observed, "observedTdeeKcal"));
        Assert.IsFalse(derivation.TryGetProperty("observed", out _));
        Assert.AreEqual("formula", derivation.GetProperty("results").GetProperty("tdeeSource").GetString());
    }

    /// <summary>A repeated suggested session stays suggested, an added one is manual, and the rate changes the targets.</summary>
    private async Task AssertOverridesAsync(McpClient mcp)
    {
        object[] sessions =
        [
            new { kind = "strength", perWeek = 2, minutes = 75, intensity = "moderate" },
            new { kind = "Running", perWeek = 0, minutes = 30, intensity = "light" },
            new { kind = "Walking", perWeek = 1, minutes = 30, intensity = "light" },
        ];
        using JsonDocument preview = await JsonAsync(mcp, Preview, Sedentary(("sessions", sessions), ("rate", "slow")));
        JsonElement derivation = preview.RootElement.GetProperty("derivation");
        Assert.AreSequenceEqual(
            OverrideSessionOrigins, Strings(derivation.GetProperty("inputOrigins").GetProperty("sessions")));
        Assert.AreEqual(5, derivation.GetProperty("results").GetProperty("ratePercent").GetInt32());
    }

    /// <summary>A new weight between preview and confirmation asks again; confirming it replaces today's target.</summary>
    private async Task AssertChangedValuesNeedANewConfirmationAsync(McpClient mcp, Guid owner, Guid ownGoal, Guid versionId)
    {
        string stale = await ConfirmationTokenAsync(mcp, Apply, Sedentary());
        await SeedCheckInAsync(owner, Today, 82m);

        using (JsonDocument again = await JsonAsync(mcp, Apply, Sedentary(("confirmationToken", stale))))
        {
            Assert.AreEqual("ConfirmationRequired", again.RootElement.GetProperty("status").GetString());
            string summary = again.RootElement.GetProperty("summary").GetString()!;
            Assert.Contains("Das Ziel von heute wird ersetzt.", summary);
            Assert.DoesNotContain(FixtureFourTargets, summary);
            Assert.AreEqual(3138m, AssertSingleCalculatedVersion(await TargetScheduleAsync(owner), ownGoal).Kilocalories);
            string token = again.RootElement.GetProperty("confirmationToken").GetString()!;
            (await WriteAsync(mcp, Apply, Sedentary(("confirmationToken", token)))).Dispose();
        }

        NutritionTargetVersionDraft latest = AssertSingleCalculatedVersion(await TargetScheduleAsync(owner), ownGoal);
        Assert.AreEqual(versionId, latest.TargetVersionId);
        Assert.AreNotEqual(3138m, latest.Kilocalories);
        Assert.AreEqual(82, latest.Derivation!.Value.GetProperty("inputs").GetProperty("weightKg").GetDouble());
    }

    private static NutritionTargetVersionDraft AssertSingleCalculatedVersion(
        NutritionTargetScheduleSnapshot? schedule, Guid goalId)
    {
        Assert.IsNotNull(schedule);
        NutritionTargetVersionDraft version = schedule.Versions.Single();
        Assert.AreEqual(Today, version.EffectiveFrom);
        Assert.AreEqual(NutritionTargetOrigin.Calculated, version.Origin);
        Assert.AreEqual(EnergyCalculator.AlgorithmVersion, version.AlgorithmVersion);
        Assert.AreEqual("Berechnet", version.Name);
        Assert.AreEqual(NutritionGoalCategory.Bulk, version.Category);
        Assert.AreEqual(goalId, version.BodyGoalId);
        Assert.AreEqual(JsonValueKind.Object, version.Derivation!.Value.ValueKind);
        return version;
    }

    private async Task<string> ToolErrorAsync(McpClient mcp, string tool, Dictionary<string, object?> arguments)
    {
        CallToolResult result = await CallAsync(mcp, tool, arguments);
        Assert.IsTrue(result.IsError, $"{tool}: {Text(result)}");
        return Text(result);
    }

    private async Task<string> ApplyTokenAsync(McpClient mcp, Dictionary<string, object?> arguments, string question)
    {
        using JsonDocument pending = await JsonAsync(mcp, Apply, arguments);
        Assert.AreEqual("ConfirmationRequired", pending.RootElement.GetProperty("status").GetString());
        Assert.AreEqual(question, pending.RootElement.GetProperty("summary").GetString());
        return pending.RootElement.GetProperty("confirmationToken").GetString()!;
    }

    /// <summary>The arguments of fixture case 4: sedentary daily life, everything else from the stored data.</summary>
    private static Dictionary<string, object?> Sedentary(params (string Name, object Value)[] more)
    {
        var arguments = new Dictionary<string, object?> { ["dailyActivityLevel"] = "sedentary" };
        foreach ((string name, object value) in more) arguments[name] = value;
        return arguments;
    }

    private static Dictionary<string, object?> ManualTarget(decimal kcal) =>
        new() { ["kcal"] = kcal, ["protein"] = 160m, ["carbs"] = 230m, ["fat"] = 70m };

    private static UserProfileValues AdultProfile(DateOnly birthDate) =>
        new(birthDate, 180.9m, ProfileSex.Male);

    private async Task SeedCalculatorDataAsync(Guid userId, BodyGoalKind goal, decimal weightKg, int workouts)
    {
        await SeedProfileAsync(userId, new UserProfileValues(new DateOnly(1980, 1, 1), 199m, ProfileSex.Female));
        await SeedBodyGoalAsync(userId, goal);
        await SeedCheckInAsync(userId, Today, weightKg);
        await SeedStrengthSessionsAsync(userId, workouts);
    }

    private async Task ChangeBirthDateAsync(Guid userId, DateOnly birthDate)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        UserProfile profile = await context.UserProfiles.SingleAsync(TestContext.CancellationToken);
        profile.BirthDate = birthDate;
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    private async Task SeedBodyGoalAsync(Guid userId, BodyGoalKind kind)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.BodyGoals.Add(new BodyGoal
        {
            Id = Guid.NewGuid(),
            Kind = kind,
            StartWeightKg = 80m,
            TargetWeightKg = 85m,
            StartDate = Today.AddDays(-30),
            CreatedAtUtc = DateTime.UtcNow,
            Version = 1,
        });
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    private async Task<Guid> ActiveGoalIdAsync(Guid userId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return (await context.BodyGoals.SingleAsync(goal => goal.EndedAtUtc == null, TestContext.CancellationToken)).Id;
    }

    /// <summary>Finished strength workouts of 75 minutes, one every third local day before today.</summary>
    private async Task SeedStrengthSessionsAsync(Guid userId, int count)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var handler = new WorkoutMutationHandler(context, new CurrentUser(userId), TimeProvider.System, null);
        for (int index = 0; index < count; index++)
        {
            DateOnly day = Today.AddDays(-1 - (index * 2));
            DateTime started = LocalDays.StartOfDayUtc(day, LocalDays.Default).AddHours(12);
            await handler.CreateAsync(
                CreateWorkoutMutation.Create(
                    MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
                    new WorkoutValues(Guid.NewGuid(), "Kraft", null, started, started.AddMinutes(75), "exercise", null, null, [])),
                TestContext.CancellationToken);
        }
    }

    private async Task SeedTargetAsync(Guid userId, DateOnly from)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        await new NutritionTargetScheduleMutationHandler(context, new CurrentUser(userId), TimeProvider.System).SaveAsync(
            SaveNutritionTargetScheduleMutation.Create(
                MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
                Guid.NewGuid(),
                0,
                NutritionTargetScheduleDraft.Create(
                [
                    NutritionTargetVersionDraft.Create(Guid.NewGuid(), from, new NutritionMacroTargets(2400m, 160m, 260m, 80m),
                        new NutritionTargetOptions(SaltGrams: 5m)),
                ])),
            TestContext.CancellationToken);
    }

    private async Task<NutritionTargetScheduleSnapshot?> TargetScheduleAsync(Guid userId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return await new SmartNutritionQueries(context).GetNutritionTargetScheduleAsync(TestContext.CancellationToken);
    }
}
