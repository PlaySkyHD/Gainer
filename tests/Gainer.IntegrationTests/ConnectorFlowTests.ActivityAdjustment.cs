using System.Globalization;
using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.BodyTracking;
using Gainer.Core.Mutations;
using Gainer.Core.Nutrition;
using Gainer.Core.Sync;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using ModelContextProtocol.Client;

namespace Gainer.IntegrationTests;

/// <summary>
/// The activity adjustment (activity-adjustment-v1) over MCP: the day target as the app's day card shows it from the
/// owner's active energy only, and switching it on only with an app that knows it.
/// </summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task AssistantReadsTheActivityAdjustmentOfItsOwnerOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        await SeedAdjustedTargetAsync(owner);
        await SeedAdjustedTargetAsync(other);
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            DateTime now = DateTime.UtcNow;
            // Rest day today and yesterday: 1150 kcal yesterday against the mean of 630 kcal of 12 rest days.
            context.NutritionDays.Add(NutritionDayWith(Today, 2500m, NutritionDayKind.Rest, now));
            context.NutritionDays.Add(NutritionDayWith(Today.AddDays(-1), 2500m, NutritionDayKind.Rest, now));
            context.DailyActivityDays.Add(ActiveEnergyDay(Today.AddDays(-1), 1150, now));
            for (int back = 2; back <= 13; back++)
            {
                context.NutritionDays.Add(NutritionDayWith(Today.AddDays(-back), 2500m, NutritionDayKind.Rest, now));
                context.DailyActivityDays.Add(ActiveEnergyDay(Today.AddDays(-back), 630, now));
            }

            // Training days have another day type and do not count for a rest day.
            for (int back = 14; back <= 18; back++)
            {
                context.NutritionDays.Add(NutritionDayWith(Today.AddDays(-back), 3000m, NutritionDayKind.Training, now));
                context.DailyActivityDays.Add(ActiveEnergyDay(Today.AddDays(-back), 2000, now));
            }

            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, other))
        {
            DateTime now = DateTime.UtcNow;
            context.NutritionDays.Add(NutritionDayWith(Today.AddDays(-1), 1000m, NutritionDayKind.Rest, now));
            context.DailyActivityDays.Add(ActiveEnergyDay(Today.AddDays(-1), 5000, now));
            for (int back = 2; back <= 9; back++)
            {
                context.DailyActivityDays.Add(ActiveEnergyDay(Today.AddDays(-back), 100, now));
            }

            await context.SaveChangesAsync(TestContext.CancellationToken);
        }

        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        using (JsonDocument days = await JsonAsync(mcp, "get_nutrition_days", []))
        {
            JsonElement applied = days.RootElement.GetProperty("days")[0].GetProperty("appliedTarget");
            Assert.AreEqual(3120m, applied.GetProperty("kilocalories").GetDecimal(), applied.GetRawText());
            Assert.AreEqual(447m, applied.GetProperty("carbohydrateGrams").GetDecimal());
            Assert.AreEqual(180m, applied.GetProperty("proteinGrams").GetDecimal());
            JsonElement adjustment = applied.GetProperty("activityAdjustment");
            Assert.AreEqual(ActivityAdjustmentRule.Algorithm, adjustment.GetProperty("algorithmVersion").GetString());
            Assert.AreEqual("Applied", adjustment.GetProperty("status").GetString());
            Assert.AreEqual(390, adjustment.GetProperty("adjustmentKcal").GetInt32());
            Assert.AreEqual(97, adjustment.GetProperty("carbohydrateGrams").GetInt32());
            Assert.AreEqual(Iso(Today.AddDays(-1)), adjustment.GetProperty("referenceDate").GetString());
            Assert.AreEqual("Rest", adjustment.GetProperty("referenceDayKind").GetString());
            Assert.AreEqual(1150, adjustment.GetProperty("activeEnergyKcal").GetInt32());
            Assert.AreEqual(630, adjustment.GetProperty("baselineKcal").GetInt32());
            Assert.AreEqual(12, adjustment.GetProperty("baselineDays").GetInt32());
            Assert.AreEqual(520, adjustment.GetProperty("deviationKcal").GetInt32());
            Assert.AreEqual(75, adjustment.GetProperty("creditPercent").GetInt32());
            Assert.IsFalse(adjustment.GetProperty("limited").GetBoolean());
        }

        // Yesterday's reference day had the mean itself: applied, but nothing changes.
        using (JsonDocument yesterday = await JsonAsync(mcp, "get_nutrition_days", new() { ["from"] = Iso(Today.AddDays(-1)), ["through"] = Iso(Today.AddDays(-1)) }))
        {
            JsonElement applied = yesterday.RootElement.GetProperty("days")[0].GetProperty("appliedTarget");
            Assert.AreEqual(2730m, applied.GetProperty("kilocalories").GetDecimal(), applied.GetRawText());
            Assert.AreEqual(0, applied.GetProperty("activityAdjustment").GetProperty("adjustmentKcal").GetInt32());
            Assert.AreEqual(11, applied.GetProperty("activityAdjustment").GetProperty("baselineDays").GetInt32());
        }

        using (JsonDocument averages = await JsonAsync(mcp, "get_nutrition_averages", []))
        {
            JsonElement today = averages.RootElement.GetProperty("dailyKilocalories").EnumerateArray()
                .Single(day => day.GetProperty("date").GetString() == Iso(Today));
            Assert.AreEqual(3120m, today.GetProperty("targetKilocalories").GetDecimal(), averages.RootElement.GetRawText());
            Assert.IsFalse(today.GetProperty("withinTarget").GetBoolean());
        }

        using (JsonDocument targets = await JsonAsync(mcp, "get_nutrition_targets", []))
        {
            JsonElement version = targets.RootElement.GetProperty("versions").EnumerateArray().Single();
            Assert.IsTrue(version.GetProperty("activityAdjustment").GetBoolean(), version.GetRawText());
        }
    }

    [TestMethod]
    public async Task AssistantSwitchesTheActivityAdjustmentOnOnlyWithACurrentApp()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        Guid phone = await RegisterWriterAsync(appClient, SyncResourceProtocol.ProtocolSixteen - 1);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);
        Dictionary<string, object?> adjusted = new(ManualTarget(2300m)) { ["activityAdjustment"] = true };

        // An older writing phone would show and save the target without the adjustment: nothing is stored.
        string question = await ConfirmationQuestionAsync(mcp, "set_nutrition_targets", adjusted);
        Assert.Contains("Aktivitätsausgleich an.", question);
        string token = await ConfirmationTokenAsync(mcp, "set_nutrition_targets", adjusted);
        string oldApp = await ToolErrorAsync(
            mcp, "set_nutrition_targets", new Dictionary<string, object?>(adjusted) { ["confirmationToken"] = token });
        Assert.Contains("update the app", oldApp);
        Assert.IsNull(await TargetScheduleAsync(owner));

        // Without the argument the new target has the adjustment off, also for the older phone.
        await ConfirmAndWriteAsync(mcp, "set_nutrition_targets", ManualTarget(2300m));
        Assert.IsFalse((await TargetScheduleAsync(owner))!.Versions.Single().ActivityAdjustment);
        using (JsonDocument days = await JsonAsync(mcp, "get_nutrition_days", []))
        {
            JsonElement applied = days.RootElement.GetProperty("days")[0].GetProperty("appliedTarget");
            Assert.AreEqual(2300m, applied.GetProperty("kilocalories").GetDecimal());
            Assert.IsTrue(IsEmpty(applied, "activityAdjustment"), applied.GetRawText());
        }

        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion, phone);
        await ConfirmAndWriteAsync(mcp, "set_nutrition_targets", adjusted);
        Assert.IsTrue((await TargetScheduleAsync(owner))!.Versions.Single().ActivityAdjustment);
        using (JsonDocument targets = await JsonAsync(mcp, "get_nutrition_targets", []))
        {
            Assert.IsTrue(targets.RootElement.GetProperty("versions")[0].GetProperty("activityAdjustment").GetBoolean());
        }

        // Without active energy the switch is on but adds nothing.
        using (JsonDocument days = await JsonAsync(mcp, "get_nutrition_days", []))
        {
            JsonElement applied = days.RootElement.GetProperty("days")[0].GetProperty("appliedTarget");
            Assert.AreEqual(2300m, applied.GetProperty("kilocalories").GetDecimal());
            Assert.AreEqual("NoData", applied.GetProperty("activityAdjustment").GetProperty("status").GetString());
        }

        // A calculated target keeps the setting of today's target, as in the app.
        await SeedProfileAsync(owner, AdultProfile(new DateOnly(1996, 1, 15)));
        await SeedBodyGoalAsync(owner, BodyGoalKind.Maintain);
        await ConfirmAndWriteAsync(mcp, Apply, new() { ["mode"] = "quick", ["palLevel"] = "moderate", ["weightKg"] = 80 });
        NutritionTargetVersionDraft calculated = (await TargetScheduleAsync(owner))!.Versions.Single();
        Assert.AreEqual(NutritionTargetOrigin.Calculated, calculated.Origin);
        Assert.IsTrue(calculated.ActivityAdjustment);

        // The same values again only switch the adjustment: the target stays calculated, as in the app's editor, and
        // the confirmation names that the adjustment goes off.
        Dictionary<string, object?> same = SameValues(calculated);
        string offQuestion = await ConfirmationQuestionAsync(mcp, "set_nutrition_targets", same);
        Assert.Contains("Aktivitätsausgleich aus.", offQuestion);
        Assert.Contains("Das berechnete Ziel bleibt berechnet.", offQuestion);
        await ConfirmAndWriteAsync(mcp, "set_nutrition_targets", same);
        NutritionTargetVersionDraft kept = (await TargetScheduleAsync(owner))!.Versions
            .Single(item => item.EffectiveUntil is null);
        Assert.AreEqual(NutritionTargetOrigin.Calculated, kept.Origin);
        Assert.IsFalse(kept.ActivityAdjustment);
        Assert.AreEqual(calculated.Kilocalories, kept.Kilocalories);
        Assert.AreEqual(calculated.BodyGoalId, kept.BodyGoalId);
        Assert.IsNotNull(kept.Derivation);

        // A changed value makes it a manual target.
        Dictionary<string, object?> changed = new(same) { ["kcal"] = calculated.Kilocalories + 1m };
        Assert.DoesNotContain("bleibt berechnet", await ConfirmationQuestionAsync(mcp, "set_nutrition_targets", changed));
        await ConfirmAndWriteAsync(mcp, "set_nutrition_targets", changed);
        NutritionTargetVersionDraft manual = (await TargetScheduleAsync(owner))!.Versions
            .Single(item => item.EffectiveUntil is null);
        Assert.AreEqual(NutritionTargetOrigin.Manual, manual.Origin);
        Assert.IsNull(await TargetScheduleAsync(other));
    }

    [TestMethod]
    public async Task SwitchingTheActivityAdjustmentKeepsTheAgeOfACalculatedTarget()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        foreach (Guid user in new[] { owner, other })
        {
            await SeedProfileAsync(user, AdultProfile(Today.AddYears(-30)));
            await SeedBodyGoalAsync(user, BodyGoalKind.Bulk);
            await SeedCalculatedTargetAsync(user, Today.AddDays(-20));
        }

        // 76 kg against 80.47 kg of the calculation: the weight hint of a 20 days old target.
        await SeedCheckInAsync(owner, Today.AddDays(-1), 76m);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, SyncProtocol.CurrentVersion);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);
        NutritionTargetVersionDraft calculated = (await TargetScheduleAsync(owner))!.Versions.Single();
        Dictionary<string, object?> switchedOn = new(SameValues(calculated)) { ["activityAdjustment"] = true };

        // Only the switch changes: the new version from today continues the calculated phase, so its age stays.
        await ConfirmAndWriteAsync(mcp, "set_nutrition_targets", switchedOn);
        Assert.HasCount(2, (await TargetScheduleAsync(owner))!.Versions);
        using (JsonDocument targets = await JsonAsync(mcp, "get_nutrition_targets", []))
        {
            JsonElement hint = targets.RootElement.GetProperty("recalculationHint");
            Assert.AreEqual("Weight", hint.GetProperty("reason").GetString());
            Assert.AreEqual(20, hint.GetProperty("ageDays").GetInt32());
            Assert.AreEqual(
                Today.AddDays(-20).ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
                hint.GetProperty("targetEffectiveFrom").GetString());
        }

        // The same values and switch again change nothing, as in the app's editor: nothing is written.
        using (JsonDocument unchanged = await JsonAsync(mcp, "set_nutrition_targets", switchedOn))
        {
            Assert.AreEqual("Unchanged", unchanged.RootElement.GetProperty("status").GetString());
        }

        Assert.HasCount(2, (await TargetScheduleAsync(owner))!.Versions);

        // Also with a planned target from tomorrow, which can no longer be removed: nothing is written,
        // and the planned target stays.
        DateOnly planned = Today.AddDays(1);
        await ConfirmAndWriteAsync(mcp, "set_nutrition_targets", new(ManualTarget(2300m))
        {
            ["effectiveFrom"] = planned.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture),
        });
        using (JsonDocument unchanged = await JsonAsync(mcp, "set_nutrition_targets", switchedOn))
        {
            Assert.AreEqual("Unchanged", unchanged.RootElement.GetProperty("status").GetString());
        }

        IReadOnlyList<NutritionTargetVersionDraft> versions = (await TargetScheduleAsync(owner))!.Versions;
        Assert.HasCount(3, versions);
        Assert.AreEqual(planned, versions[^1].EffectiveFrom);
        Assert.HasCount(1, (await TargetScheduleAsync(other))!.Versions);
    }

    /// <summary>The arguments of <c>set_nutrition_targets</c> that repeat the values of <paramref name="version"/>.</summary>
    private static Dictionary<string, object?> SameValues(NutritionTargetVersionDraft version)
    {
        Dictionary<string, object?> arguments = new()
        {
            ["kcal"] = version.Kilocalories,
            ["protein"] = version.ProteinGrams,
            ["carbs"] = version.CarbohydrateGrams,
            ["fat"] = version.FatGrams,
            ["fiber"] = version.FiberGrams,
            ["salt"] = version.SaltGrams,
        };
        if (version.RestDay is { } rest)
        {
            arguments["restKcal"] = rest.Kilocalories;
            arguments["restProtein"] = rest.ProteinGrams;
            arguments["restCarbs"] = rest.CarbohydrateGrams;
            arguments["restFat"] = rest.FatGrams;
        }

        return arguments;
    }

    private async Task SeedAdjustedTargetAsync(Guid userId)
    {
        NutritionTargetVersionDraft version = NutritionTargetVersionDraft.Create(
            Guid.NewGuid(), Today.AddDays(-60), new NutritionMacroTargets(3000m, 180m, 400m, 85m), new NutritionTargetOptions());
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        await new NutritionTargetScheduleMutationHandler(context, new CurrentUser(userId), TimeProvider.System).SaveAsync(
            SaveNutritionTargetScheduleMutation.Create(
                MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
                Guid.NewGuid(),
                0,
                NutritionTargetScheduleDraft.Create(
                [
                    version with
                    {
                        ActivityAdjustment = true,
                        RestDay = NutritionRestDayTargetDraft.Create(
                            NutritionTargetInputMode.Grams, new NutritionMacroTargets(2730m, 180m, 350m, 85m)),
                    },
                ])),
            TestContext.CancellationToken);
    }

    private static DailyActivityDay ActiveEnergyDay(DateOnly date, int kilocalories, DateTime now) => new()
    {
        Id = Guid.NewGuid(),
        LocalDate = date,
        ActiveEnergyKcal = kilocalories,
        CreatedAtUtc = now,
        UpdatedAtUtc = now,
        Version = 1,
    };
}
