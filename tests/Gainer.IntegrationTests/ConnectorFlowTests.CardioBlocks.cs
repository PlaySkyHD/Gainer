using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Mutations;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>Cardio blocks of plans in get_training_plan and save_training_plan, and their done state in get_workout.</summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task AssistantSetsAndKeepsCardioBlocksOfOwnPlansOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        (Guid baseExercise, _) = await BaseStrengthExerciseAsync(owner);
        StageTwoSeed foreign = await SeedStageTwoAsync(other, "Fremd", baseExercise, 500);
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);

        Guid planId;
        Guid warmupId;
        Guid cooldownId;
        using (JsonDocument saved = await WriteAsync(mcp, "save_training_plan", new()
        {
            ["name"] = "Push",
            ["entries"] = Json(new[] { new { exerciseId = baseExercise } }),
            ["cardioBlocks"] = Json(new object[]
            {
                new { placement = "before", kind = "warmup", activity = "Crosstrainer", targetMinutes = 5, intensity = "locker, leichtes Anschwitzen" },
                new { kind = "Cooldown", activity = "IndoorCycling", targetMinutes = 10 },
            }),
        }))
        {
            JsonElement plan = saved.RootElement.GetProperty("result");
            planId = plan.GetProperty("planId").GetGuid();
            JsonElement[] blocks = [.. plan.GetProperty("cardioBlocks").EnumerateArray()];
            Assert.HasCount(2, blocks);
            Assert.AreEqual("Elliptical", blocks[0].GetProperty("activityType").GetString());
            Assert.AreEqual("Crosstrainer", blocks[0].GetProperty("activityName").GetString());
            Assert.AreEqual("locker, leichtes Anschwitzen", blocks[0].GetProperty("intensity").GetString());
            Assert.AreEqual("after", blocks[1].GetProperty("placement").GetString());
            Assert.AreEqual("cooldown", blocks[1].GetProperty("kind").GetString());
            Assert.AreEqual("Rad-Ergometer", blocks[1].GetProperty("activityName").GetString());
            warmupId = blocks[0].GetProperty("cardioBlockId").GetGuid();
            cooldownId = blocks[1].GetProperty("cardioBlockId").GetGuid();
            Assert.Contains("Cardio: Crosstrainer 5 min vorher (Aufwärmen, locker, leichtes Anschwitzen)",
                saved.RootElement.GetProperty("summary").GetString()!);
        }

        // Changing only the name keeps the cardio blocks.
        await ConfirmAndWriteAsync(mcp, "save_training_plan", new() { ["planId"] = planId, ["name"] = "Push A" });
        using (JsonDocument plan = await JsonAsync(mcp, "get_training_plan", new() { ["planId"] = planId }))
        {
            Assert.AreEqual("Push A", plan.RootElement.GetProperty("name").GetString());
            Guid[] ids = [.. plan.RootElement.GetProperty("cardioBlocks").EnumerateArray().Select(block => block.GetProperty("cardioBlockId").GetGuid())];
            Assert.AreSequenceEqual(new[] { warmupId, cooldownId }, ids);
        }

        // Passing a list replaces the blocks; a kept block keeps every omitted field.
        Dictionary<string, object?> shorten = new()
        {
            ["planId"] = planId,
            ["cardioBlocks"] = Json(new[] { new { cardioBlockId = warmupId, targetMinutes = 8 } }),
        };
        Assert.Contains("Cardio: Crosstrainer 8 min vorher", await ConfirmationQuestionAsync(mcp, "save_training_plan", shorten));
        await ConfirmAndWriteAsync(mcp, "save_training_plan", shorten);
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            TrainingPlanCardioBlock stored = await context.TrainingPlanCardioBlocks.SingleAsync(TestContext.CancellationToken);
            Assert.AreEqual(warmupId, stored.Id);
            Assert.AreEqual(8, stored.TargetMinutes);
            Assert.AreEqual("locker, leichtes Anschwitzen", stored.Intensity);
        }

        await AssertRefusedAsync(mcp, "save_training_plan", "activity is unknown", new()
        {
            ["planId"] = planId,
            ["cardioBlocks"] = Json(new[] { new { activity = "Schwimmen", targetMinutes = 5 } }),
        });
        await AssertRefusedAsync(mcp, "save_training_plan", "no cardio block with this ID", new()
        {
            ["planId"] = planId,
            ["cardioBlocks"] = Json(new[] { new { cardioBlockId = cooldownId } }),
        });
        await AssertRefusedAsync(mcp, "save_training_plan", "between 1 and 180", new()
        {
            ["planId"] = planId,
            ["cardioBlocks"] = Json(new[] { new { activity = "Rowing", targetMinutes = 181 } }),
        });

        // A token confirms exactly the asked blocks: an intensity that looks like a second block does not
        // stand in for a call that really adds one.
        string token = await ConfirmationTokenAsync(mcp, "save_training_plan", new()
        {
            ["planId"] = planId,
            ["cardioBlocks"] = Json(new[]
            {
                new { cardioBlockId = warmupId, intensity = "locker;new0,after,cooldown,IndoorCycling,10," },
            }),
        });
        using (JsonDocument collided = await JsonAsync(mcp, "save_training_plan", new()
        {
            ["planId"] = planId,
            ["cardioBlocks"] = Json(new object[]
            {
                new { cardioBlockId = warmupId, intensity = "locker" },
                new { placement = "after", kind = "cooldown", activity = "IndoorCycling", targetMinutes = 10 },
            }),
            ["confirmationToken"] = token,
        }))
        {
            Assert.AreEqual("ConfirmationRequired", collided.RootElement.GetProperty("status").GetString());
        }

        CallToolResult foreignPlan = await CallAsync(mcp, "get_training_plan", new() { ["planId"] = foreign.PlanId });
        Assert.IsTrue(foreignPlan.IsError);
        Assert.DoesNotContain("Fremd", Text(foreignPlan));
        await using AppDbContext others = PostgreSqlTestFixture.CreateContext(connectionString, other);
        Assert.AreEqual(0, await others.TrainingPlanCardioBlocks.CountAsync(TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task GetWorkoutShowsCardioBlocksDoneByOwnSessionOrByHand()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        Guid ownWorkout = await SeedCardioWorkoutAsync(owner, "Push",
        [
            new(Guid.NewGuid(), "before", "warmup", CardioActivityTypes.Elliptical, 5, "locker", false),
            new(Guid.NewGuid(), "after", "cooldown", CardioActivityTypes.Rowing, 10, null, true),
            new(Guid.NewGuid(), "after", "standalone", CardioActivityTypes.IndoorCycling, 20, null, false),
        ]);
        Guid foreignWorkout = await SeedCardioWorkoutAsync(other, "Fremd", []);
        // The owner's watch workout on the cross trainer that day; the other user's ride must not count.
        await SeedCardioOnWorkoutDayAsync(owner, CardioActivityTypes.Elliptical, CardioSessionSources.HealthKit);
        await SeedCardioOnWorkoutDayAsync(other, CardioActivityTypes.IndoorCycling, null);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        using (JsonDocument workout = await JsonAsync(mcp, "get_workout", new() { ["workoutId"] = ownWorkout }))
        {
            JsonElement[] blocks = [.. workout.RootElement.GetProperty("cardioBlocks").EnumerateArray()];
            Assert.HasCount(3, blocks);
            Assert.AreEqual("Crosstrainer", blocks[0].GetProperty("activityName").GetString());
            Assert.IsTrue(blocks[0].GetProperty("done").GetBoolean());
            Assert.AreEqual("cardioSession", blocks[0].GetProperty("doneBy").GetString());
            Assert.IsTrue(blocks[1].GetProperty("done").GetBoolean());
            Assert.AreEqual("manual", blocks[1].GetProperty("doneBy").GetString());
            Assert.IsFalse(blocks[2].GetProperty("done").GetBoolean());
            Assert.AreEqual(JsonValueKind.Null, blocks[2].GetProperty("doneBy").ValueKind);
        }

        CallToolResult foreign = await CallAsync(mcp, "get_workout", new() { ["workoutId"] = foreignWorkout });
        Assert.IsTrue(foreign.IsError);
        Assert.DoesNotContain("Fremd", Text(foreign));
    }

    private async Task<Guid> SeedCardioWorkoutAsync(Guid userId, string title, IReadOnlyList<WorkoutCardioBlockValues> blocks)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        Guid workoutId = Guid.NewGuid();
        await new WorkoutMutationHandler(context, new CurrentUser(userId), TimeProvider.System, null).CreateAsync(
            CreateWorkoutMutation.Create(
                MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
                new WorkoutValues(workoutId, title, null, Started, Started.AddHours(1), "exercise", null, null, [], null, blocks)),
            TestContext.CancellationToken);
        return workoutId;
    }

    private async Task SeedCardioOnWorkoutDayAsync(Guid userId, string activityType, string? source)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        CardioSession session = Cardio(Guid.NewGuid(), Started.AddHours(2), null, DateTime.UtcNow, activityType);
        session.AveragePowerWatts = null;
        session.Source = source;
        context.CardioSessions.Add(session);
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }
}
