using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Insights;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>The training rhythm in the mode Sequence: save, read, next plan, weekly goal, day kind and the protocol gate.</summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task AssistantKeepsASequenceForItsOwnerOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        StageFourSeed own = await SeedStageFourAsync(owner, "Eigen");
        StageFourSeed foreign = await SeedStageFourAsync(other, "Fremd");
        // The last workout from the list lies 90 days back, far outside any read window.
        DateTime longAgo = LocalDays.StartOfDayUtc(Today.AddDays(-90), LocalDays.Default);
        await SeedStrengthWorkoutAsync(owner, "Push", longAgo.AddHours(9), own.PushPlanId);
        // A newer workout of another user changes nothing for the owner.
        await SeedStrengthWorkoutAsync(other, "Fremd", longAgo.AddDays(80).AddHours(9), foreign.PullPlanId);
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);

        // Replacing the seeded cycle needs the user's confirmation.
        await ConfirmAndWriteAsync(mcp, "save_training_schedule", new()
        {
            ["mode"] = "Sequence",
            ["slots"] = Json(new object[] { new { planId = own.PushPlanId }, new { planName = "Pull Eigen" } }),
            ["weeklyGoal"] = 3,
        });
        DateOnly weekStart = Today.AddDays(-(((int)Today.DayOfWeek + 6) % 7));
        using (JsonDocument schedule = await JsonAsync(mcp, "get_training_schedule", []))
        {
            JsonElement rhythm = schedule.RootElement.GetProperty("rhythm");
            Assert.AreEqual("Sequence", rhythm.GetProperty("mode").GetString());
            Assert.AreEqual(own.PullPlanId, rhythm.GetProperty("nextPlan").GetProperty("planId").GetGuid());
            Assert.AreEqual("Pull Eigen", rhythm.GetProperty("nextPlan").GetProperty("planName").GetString());
            Assert.AreEqual(3, rhythm.GetProperty("weeklyGoal").GetInt32());
            JsonElement progress = rhythm.GetProperty("weekProgress");
            Assert.AreEqual(0, progress.GetProperty("done").GetInt32());
            Assert.AreEqual(3, progress.GetProperty("goal").GetInt32());
            Assert.AreEqual(Iso(weekStart), progress.GetProperty("weekStart").GetString());
            Assert.AreEqual(own.PushPlanId, rhythm.GetProperty("slots")[0].GetProperty("planId").GetGuid());
            foreach (JsonElement day in schedule.RootElement.GetProperty("days").EnumerateArray())
            {
                Assert.AreEqual("None", day.GetProperty("baseKind").GetString());
                Assert.AreEqual(0, day.GetProperty("trainings").GetArrayLength());
            }

            Assert.DoesNotContain("Fremd", schedule.RootElement.GetRawText());
        }

        // A foreign plan is no next plan; nothing changes.
        CallToolResult foreignNext = await CallAsync(mcp, "save_training_schedule", new()
        {
            ["mode"] = "Sequence",
            ["slots"] = Json(new[] { new { planId = own.PushPlanId }, new { planId = own.PullPlanId } }),
            ["nextPlanId"] = foreign.PushPlanId,
        });
        Assert.IsTrue(foreignNext.IsError);
        Assert.DoesNotContain("Fremd", Text(foreignNext));

        // "Überspringen": Push is chosen as next, valid until a later workout from the list.
        await ConfirmAndWriteAsync(mcp, "save_training_schedule", new()
        {
            ["mode"] = "Sequence",
            ["slots"] = Json(new[] { new { planId = own.PushPlanId }, new { planId = own.PullPlanId } }),
            ["nextPlanName"] = "Push Eigen",
            ["weeklyGoal"] = 3,
        });
        DateTime yesterday = LocalDays.StartOfDayUtc(Today.AddDays(-1), LocalDays.Default);
        await SeedStrengthWorkoutAsync(owner, "Pull", yesterday.AddHours(9), own.PullPlanId);
        await AssertSequenceTodayAsync(mcp, own, weekStart);
        await AssertSequenceDayKindsAsync(mcp);

        await AssertRefusedAsync(mcp, "reschedule_workout", "no dates", new() { ["action"] = "Skip", ["date"] = Iso(Today) });
        await AssertRefusedAsync(mcp, "shift_training_schedule", "no dates", new() { ["fromDate"] = Iso(Today), ["days"] = 1 });
        await AssertRefusedAsync(mcp, "save_training_schedule", "rest days", new()
        {
            ["mode"] = "Sequence",
            ["slots"] = Json(new object[] { new { planId = own.PushPlanId }, new { } }),
        });
        await AssertRefusedAsync(mcp, "save_training_schedule", "only once", new()
        {
            ["mode"] = "Sequence",
            ["slots"] = Json(new[] { new { planId = own.PushPlanId }, new { planId = own.PushPlanId } }),
        });
        await AssertRefusedAsync(mcp, "save_training_schedule", "one of the slots", new()
        {
            ["mode"] = "Sequence",
            ["slots"] = Json(new[] { new { planId = own.PushPlanId } }),
            ["nextPlanId"] = own.PullPlanId,
        });
        await AssertRefusedAsync(mcp, "save_training_schedule", "Sequence only", new()
        {
            ["mode"] = "Cycle",
            ["slots"] = Json(new[] { new { planId = own.PushPlanId } }),
            ["weeklyGoal"] = 2,
        });
        await AssertRefusedAsync(mcp, "save_training_schedule", "weeklyGoal", new()
        {
            ["mode"] = "Sequence",
            ["slots"] = Json(new[] { new { planId = own.PushPlanId } }),
            ["weeklyGoal"] = 8,
        });

        DateTime? chosenAt;
        await using (AppDbContext ownContext = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            TrainingSchedule saved = await ownContext.TrainingSchedules.SingleAsync(item => item.DeletedAtUtc == null, TestContext.CancellationToken);
            Assert.AreEqual(TrainingScheduleMode.Sequence, saved.Mode);
            Assert.AreEqual(own.PushPlanId, saved.NextPlanId);
            Assert.IsNotNull(saved.NextSetAtUtc);
            Assert.AreEqual(3, saved.WeeklyGoal);
            Assert.IsNull(saved.AnchorDate);
            Assert.AreEqual(0, await ownContext.TrainingScheduleExceptions.CountAsync(TestContext.CancellationToken));
            chosenAt = saved.NextSetAtUtc;
        }

        // Saving without nextPlanId keeps the chosen plan, and without weeklyGoal the goal: skipping must not drop it.
        using (JsonDocument same = await JsonAsync(mcp, "save_training_schedule", new()
        {
            ["mode"] = "Sequence",
            ["slots"] = Json(new[] { new { planId = own.PushPlanId }, new { planId = own.PullPlanId } }),
        }))
        {
            Assert.AreEqual("Unchanged", same.RootElement.GetProperty("status").GetString());
        }

        await using (AppDbContext ownContext = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            TrainingSchedule kept = await ownContext.TrainingSchedules.SingleAsync(item => item.DeletedAtUtc == null, TestContext.CancellationToken);
            Assert.AreEqual(own.PushPlanId, kept.NextPlanId);
            Assert.AreEqual(chosenAt, kept.NextSetAtUtc);
            Assert.AreEqual(3, kept.WeeklyGoal);
        }

        // weeklyGoal 0 removes the goal.
        await ConfirmAndWriteAsync(mcp, "save_training_schedule", new()
        {
            ["mode"] = "Sequence",
            ["slots"] = Json(new[] { new { planId = own.PushPlanId }, new { planId = own.PullPlanId } }),
            ["weeklyGoal"] = 0,
        });
        await using (AppDbContext ownContext = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            TrainingSchedule withoutGoal = await ownContext.TrainingSchedules.SingleAsync(item => item.DeletedAtUtc == null, TestContext.CancellationToken);
            Assert.IsNull(withoutGoal.WeeklyGoal);
            Assert.AreEqual(own.PushPlanId, withoutGoal.NextPlanId);
        }

        await using AppDbContext foreignContext = PostgreSqlTestFixture.CreateContext(connectionString, other);
        TrainingSchedule untouched = await foreignContext.TrainingSchedules.SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(TrainingScheduleMode.Cycle, untouched.Mode);
        Assert.AreEqual(1, untouched.Version);
    }

    /// <summary>The chosen Push stays next after yesterday's Pull, which ended before it was chosen.</summary>
    private async Task AssertSequenceTodayAsync(McpClient mcp, StageFourSeed own, DateOnly weekStart)
    {
        using JsonDocument today = await JsonAsync(mcp, "get_training_today", []);
        JsonElement root = today.RootElement;
        Assert.IsTrue(root.GetProperty("hasSchedule").GetBoolean());
        Assert.AreEqual(JsonValueKind.Null, root.GetProperty("nextPlanned").ValueKind);
        Assert.AreEqual(0, root.GetProperty("day").GetProperty("trainings").GetArrayLength());
        Assert.AreEqual("Rest", root.GetProperty("day").GetProperty("automaticDayKind").GetString());
        JsonElement rhythm = root.GetProperty("rhythm");
        Assert.AreEqual("Sequence", rhythm.GetProperty("mode").GetString());
        Assert.AreEqual(own.PushPlanId, rhythm.GetProperty("nextPlan").GetProperty("planId").GetGuid());
        int expectedDone = Today.AddDays(-1) >= weekStart ? 1 : 0;
        Assert.AreEqual(expectedDone, rhythm.GetProperty("weekProgress").GetProperty("done").GetInt32());
    }

    /// <summary>A sequence plans no day: training day only with a finished workout, else the rest-day target.</summary>
    private async Task AssertSequenceDayKindsAsync(McpClient mcp)
    {
        using JsonDocument nutrition = await JsonAsync(mcp, "get_nutrition_days", new()
        {
            ["from"] = Iso(Today.AddDays(-1)),
            ["through"] = Iso(Today),
        });
        JsonElement[] days = nutrition.RootElement.GetProperty("days").EnumerateArray().ToArray();
        Assert.HasCount(2, days);
        Assert.AreEqual("Training", days[0].GetProperty("automaticDayKind").GetString());
        Assert.AreEqual(2000m, days[0].GetProperty("appliedTarget").GetProperty("kilocalories").GetDecimal());
        Assert.AreEqual("Rest", days[1].GetProperty("automaticDayKind").GetString());
        Assert.AreEqual(1800m, days[1].GetProperty("appliedTarget").GetProperty("kilocalories").GetDecimal());
    }

    [TestMethod]
    public async Task ScheduleWritesWaitForAnAppThatKnowsSequences()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        (Guid baseExercise, _) = await BaseStrengthExerciseAsync(owner);
        StageTwoSeed own = await SeedStageTwoAsync(owner, "Eigen", baseExercise, 1500);
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.SequenceScheduleVersion - 1);

        // Protocol 10 still merges plans, but no training schedule in any mode.
        (await WriteAsync(mcp, "save_training_plan", new() { ["name"] = "Ganzkörper" })).Dispose();
        foreach (string mode in new[] { "Cycle", "Sequence" })
        {
            CallToolResult oldApp = await CallAsync(mcp, "save_training_schedule", new()
            {
                ["mode"] = mode,
                ["slots"] = Json(new[] { new { planId = own.PlanId } }),
            });
            Assert.IsTrue(oldApp.IsError, mode);
            Assert.Contains("update the app", Text(oldApp), mode);
        }

        Assert.AreEqual(0, await CountAsync<TrainingSchedule>(owner));
    }
}
