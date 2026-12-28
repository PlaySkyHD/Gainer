using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Insights;
using Gainer.Core.Mutations;
using Microsoft.AspNetCore.Builder;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>
/// The repetition target of a plan entry (#1349) in save_training_plan and get_training_plan, and the analysis that
/// follows it.
/// </summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task AssistantSetsKeepsAndClearsRepetitionTargetsOfOwnPlansOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        (Guid baseExercise, _) = await BaseStrengthExerciseAsync(owner);
        StageTwoSeed foreign = await SeedStageTwoAsync(other, "Fremd", baseExercise, 500);
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);

        Guid planId;
        Guid[] ids;
        using (JsonDocument saved = await WriteAsync(mcp, "save_training_plan", new()
        {
            ["name"] = "Push",
            ["entries"] = Json(new object[]
            {
                new { exerciseId = baseExercise, repetitionTarget = new { type = "range", low = 8, high = 10 } },
                new { exerciseId = baseExercise },
            }),
        }))
        {
            JsonElement plan = saved.RootElement.GetProperty("result");
            planId = plan.GetProperty("planId").GetGuid();
            JsonElement[] entries = [.. plan.GetProperty("entries").EnumerateArray()];
            ids = [.. entries.Select(entry => entry.GetProperty("entryId").GetGuid())];
            AssertTarget(entries[0], 8, 10);
            AssertTarget(entries[1], null, null);
        }

        // An omitted target stays.
        await ConfirmAndWriteAsync(mcp, "save_training_plan", new()
        {
            ["planId"] = planId,
            ["entries"] = Json(new[] { new { entryId = ids[0], workingSets = 4 }, new { entryId = ids[1], workingSets = 2 } }),
        });
        using (JsonDocument plan = await JsonAsync(mcp, "get_training_plan", new() { ["planId"] = planId }))
        {
            AssertTarget(plan.RootElement.GetProperty("entries")[0], 8, 10);
        }

        // The question before a change names the target; none clears it.
        Dictionary<string, object?> clear = new()
        {
            ["planId"] = planId,
            ["entries"] = Json(new object[]
            {
                new { entryId = ids[0], repetitionTarget = new { type = "none" } },
                new { entryId = ids[1], repetitionTarget = new { type = "range", low = 5, high = 5 } },
            }),
        };
        using (JsonDocument asked = await JsonAsync(mcp, "save_training_plan", clear))
        {
            Assert.AreEqual("ConfirmationRequired", asked.RootElement.GetProperty("status").GetString());
            Assert.Contains("Ziel 5 Wdh.", asked.RootElement.GetProperty("summary").GetString()!);
        }
        await ConfirmAndWriteAsync(mcp, "save_training_plan", clear);
        using (JsonDocument plan = await JsonAsync(mcp, "get_training_plan", new() { ["planId"] = planId }))
        {
            AssertTarget(plan.RootElement.GetProperty("entries")[0], null, null);
            AssertTarget(plan.RootElement.GetProperty("entries")[1], 5, 5);
        }

        foreach (object target in new object[]
        {
            new { type = "range", low = 10, high = 8 }, new { type = "range", low = 0, high = 8 }, new { type = "range", low = 8 },
            new { type = "none", low = 8 }, new { type = "amrap" },
        })
        {
            await AssertRefusedAsync(mcp, "save_training_plan", "repetitionTarget must be", new()
            {
                ["planId"] = planId,
                ["entries"] = Json(new[] { new { entryId = ids[0], repetitionTarget = target } }),
            });
        }

        CallToolResult foreignAnalysis = await CallAsync(mcp, "get_training_analysis", new() { ["planId"] = foreign.PlanId });
        Assert.IsTrue(foreignAnalysis.IsError);
        Assert.Contains("No training plan with this ID.", Text(foreignAnalysis));
    }

    [TestMethod]
    public async Task AssistantTrainingAnalysisFollowsTheTargetOfTheChosenPlan()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        (Guid baseExercise, string name) = await BaseStrengthExerciseAsync(owner);
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);
        Guid heavy = await SavePlanAsync(mcp, "Schwer", baseExercise, 5, 7);
        DateTime today = LocalDays.StartOfDayUtc(Today, LocalDays.Default);
        await SeedStrengthWorkoutAsync(owner, "Leicht", today.AddDays(-5), null, (baseExercise, name, [("normal", 70m, 12)]));
        await SeedStrengthWorkoutAsync(owner, "Schwer", today.AddDays(-2), heavy, (baseExercise, name, [("normal", 100m, 6)]));
        // The other account's heavier workout of the same base exercise changes nothing.
        await SeedStrengthWorkoutAsync(other, "Fremd", today.AddDays(-1), null, (baseExercise, name, [("normal", 200m, 7)]));

        // The only active plan with the exercise applies without planId, also in the exercise context.
        await AssertSuggestionAsync(mcp, null, heavy, withoutSession: false, "IncreaseReps", 100m, 7);
        using (JsonDocument context = await JsonAsync(mcp, "get_exercise_context", new() { ["exerciseId"] = baseExercise }))
        {
            Assert.AreEqual(7, context.RootElement.GetProperty("analysis").GetProperty("recommendation").GetProperty("repetitionRangeHigh").GetInt32());
        }

        // With a second active plan nothing applies until one is chosen.
        Guid light = await SavePlanAsync(mcp, "Leicht", baseExercise, 10, 12);
        await AssertSuggestionAsync(mcp, null, null, withoutSession: false, "IncreaseReps", 100m, 7);
        await AssertSuggestionAsync(mcp, light, light, withoutSession: true, "IncreaseReps", 100m, 7);
        await SeedStrengthWorkoutAsync(owner, "Leicht", today.AddDays(-4), light, (baseExercise, name, [("normal", 70m, 12)]));
        await AssertSuggestionAsync(mcp, light, light, withoutSession: false, "IncreaseWeight", 72.5m, 10);
    }

    private async Task<Guid> SavePlanAsync(McpClient mcp, string name, Guid exerciseId, int low, int high)
    {
        using JsonDocument saved = await WriteAsync(mcp, "save_training_plan", new()
        {
            ["name"] = name,
            ["entries"] = Json(new[] { new { exerciseId, repetitionTarget = new { type = "range", low, high } } }),
        });
        return saved.RootElement.GetProperty("result").GetProperty("planId").GetGuid();
    }

    private async Task AssertSuggestionAsync(
        McpClient mcp, Guid? planId, Guid? targetPlanId, bool withoutSession, string kind, decimal weightKg, int repetitions)
    {
        Dictionary<string, object?> arguments = planId is null ? [] : new() { ["planId"] = planId };
        using JsonDocument analysis = await JsonAsync(mcp, "get_training_analysis", arguments);
        JsonElement exercise = analysis.RootElement.GetProperty("exercises").EnumerateArray().Single();
        JsonElement target = exercise.GetProperty("targetPlanId");
        Assert.AreEqual(targetPlanId, target.ValueKind == JsonValueKind.Null ? null : target.GetGuid());
        Assert.AreEqual(withoutSession, exercise.GetProperty("planTargetWithoutSession").GetBoolean());
        JsonElement recommendation = exercise.GetProperty("recommendation");
        Assert.AreEqual(kind, recommendation.GetProperty("kind").GetString());
        Assert.AreEqual(weightKg, recommendation.GetProperty("suggestedWeightKg").GetDecimal());
        Assert.AreEqual(repetitions, recommendation.GetProperty("suggestedRepetitions").GetInt32());
    }

    private static void AssertTarget(JsonElement entry, int? low, int? high)
    {
        Assert.AreEqual(low, OptionalInt(entry, "targetRepetitionsLow"));
        Assert.AreEqual(high, OptionalInt(entry, "targetRepetitionsHigh"));
    }

    private static int? OptionalInt(JsonElement item, string name) =>
        IsEmpty(item, name) ? null : item.GetProperty(name).GetInt32();
}
