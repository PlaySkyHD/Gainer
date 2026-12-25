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

/// <summary>
/// Cardio blocks of plans in get_training_plan and save_training_plan, their done state in get_workout and ticking them
/// off with log_workout and update_workout.
/// </summary>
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
    public async Task AssistantSetsKeepsAndClearsTargetsWithOwnTemplatesOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        Guid ownTemplate = await SeedTemplateAsync(owner, "Hügel", 90);
        Guid foreignTemplate = await SeedTemplateAsync(other, "Fremd", 90);
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);

        Guid planId;
        Guid[] ids;
        using (JsonDocument saved = await WriteAsync(mcp, "save_training_plan", new()
        {
            ["name"] = "Ausdauer",
            ["cardioBlocks"] = Json(new object[]
            {
                new { activity = "Crosstrainer", targetMinutes = 5, target = new { type = "zone", zone = 2 } },
                new { activity = "Rowing", targetMinutes = 10, target = new { type = "bpm", lowBpm = 120, highBpm = 140 } },
                new { activity = "IndoorCycling", targetMinutes = 10, target = new { type = "template", templateId = "builtin-4x4" } },
                new { activity = "Treadmill", targetMinutes = 10, target = new { type = "template", templateId = ownTemplate } },
            }),
        }))
        {
            JsonElement plan = saved.RootElement.GetProperty("result");
            planId = plan.GetProperty("planId").GetGuid();
            JsonElement[] blocks = [.. plan.GetProperty("cardioBlocks").EnumerateArray()];
            ids = [.. blocks.Select(block => block.GetProperty("cardioBlockId").GetGuid())];
            Assert.AreEqual(2, blocks[0].GetProperty("target").GetProperty("zone").GetInt32());
            Assert.AreEqual(140, blocks[1].GetProperty("target").GetProperty("highBpm").GetInt32());
            // The template sets the duration, rounded up to full minutes.
            Assert.AreEqual(40, blocks[2].GetProperty("targetMinutes").GetInt32());
            Assert.AreEqual(2, blocks[3].GetProperty("targetMinutes").GetInt32());
        }

        // Omitted targets stay, none clears; a template keeps setting the duration.
        await ConfirmAndWriteAsync(mcp, "save_training_plan", new()
        {
            ["planId"] = planId,
            ["cardioBlocks"] = Json(new object[]
            {
                new { cardioBlockId = ids[0], targetMinutes = 8 },
                new { cardioBlockId = ids[1], target = new { type = "none" } },
                new { cardioBlockId = ids[2], targetMinutes = 15 },
            }),
        });
        using (JsonDocument plan = await JsonAsync(mcp, "get_training_plan", new() { ["planId"] = planId }))
        {
            JsonElement[] blocks = [.. plan.RootElement.GetProperty("cardioBlocks").EnumerateArray()];
            Assert.HasCount(3, blocks);
            Assert.AreEqual(8, blocks[0].GetProperty("targetMinutes").GetInt32());
            Assert.AreEqual("zone", blocks[0].GetProperty("target").GetProperty("type").GetString());
            Assert.IsTrue(IsEmpty(blocks[1], "target"));
            Assert.AreEqual("builtin-4x4", blocks[2].GetProperty("target").GetProperty("templateId").GetString());
            Assert.AreEqual(40, blocks[2].GetProperty("targetMinutes").GetInt32());
        }

        await AssertRefusedAsync(mcp, "save_training_plan", "no cardio template with this ID", new()
        {
            ["planId"] = planId,
            ["cardioBlocks"] = Json(new[] { new { cardioBlockId = ids[0], target = new { type = "template", templateId = foreignTemplate } } }),
        });
        await AssertRefusedAsync(mcp, "save_training_plan", "target must be", new()
        {
            ["planId"] = planId,
            ["cardioBlocks"] = Json(new[] { new { cardioBlockId = ids[0], target = new { type = "zone", zone = 6 } } }),
        });
    }

    /// <summary>A plan of cardio only: its sessions complete the day of the rhythm and move a sequence on (#1186).</summary>
    [TestMethod]
    public async Task CardioAloneCompletesAPlanWithoutExercisesForItsOwnerOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        StageFourSeed plans = await SeedStageFourAsync(owner, "Eigen");
        DateTime today = Gainer.Core.Insights.LocalDays.StartOfDayUtc(Today, Gainer.Core.Insights.LocalDays.Default);
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);
        Dictionary<string, object?> weekly = new()
        {
            ["mode"] = "Weekly",
            ["slots"] = Json(Enumerable.Repeat(new { planId = plans.PushPlanId }, 7).ToArray()),
        };
        await ConfirmAndWriteAsync(mcp, "save_training_schedule", weekly);
        Guid block = Guid.NewGuid();
        await SeedCompletingCardioAsync(other, today.AddHours(1), block, plans.PushPlanId);

        using (JsonDocument open = await JsonAsync(mcp, "get_training_today", []))
        {
            Assert.AreEqual("Planned", open.RootElement.GetProperty("day").GetProperty("trainings")[0].GetProperty("status").GetString());
        }

        Guid session = await SeedCompletingCardioAsync(owner, today.AddHours(2), block, plans.PushPlanId);
        using (JsonDocument done = await JsonAsync(mcp, "get_training_today", []))
        {
            JsonElement training = done.RootElement.GetProperty("day").GetProperty("trainings")[0];
            Assert.AreEqual("Done", training.GetProperty("status").GetString());
            Assert.AreEqual(session, training.GetProperty("completedByCardioSessionIds")[0].GetGuid());
            Assert.IsEmpty(training.GetProperty("completedByWorkoutIds").EnumerateArray().ToArray());
        }
        using (JsonDocument read = await JsonAsync(mcp, "get_cardio_session", new() { ["sessionId"] = session }))
        {
            Assert.AreEqual(block, read.RootElement.GetProperty("cardioBlockId").GetGuid());
            Assert.AreEqual(plans.PushPlanId, read.RootElement.GetProperty("completedPlanId").GetGuid());
        }

        // The sequence finds its last completion however old it is.
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            CardioSession stored = await context.CardioSessions.SingleAsync(item => item.Id == session, TestContext.CancellationToken);
            stored.StartedAtUtc = stored.StartedAtUtc.AddDays(-90);
            stored.EndedAtUtc = stored.EndedAtUtc.AddDays(-90);
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }
        await ConfirmAndWriteAsync(mcp, "save_training_schedule", new()
        {
            ["mode"] = "Sequence",
            ["slots"] = Json(new[] { new { planId = plans.PushPlanId }, new { planId = plans.PullPlanId } }),
        });
        using JsonDocument sequence = await JsonAsync(mcp, "get_training_schedule", []);
        Assert.AreEqual(plans.PullPlanId,
            sequence.RootElement.GetProperty("rhythm").GetProperty("nextPlan").GetProperty("planId").GetGuid());
    }

    private async Task<Guid> SeedCompletingCardioAsync(Guid userId, DateTime start, Guid cardioBlockId, Guid planId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        CardioSession session = Cardio(Guid.NewGuid(), start, null, DateTime.UtcNow);
        session.CardioBlockId = cardioBlockId;
        session.CompletedPlanId = planId;
        context.CardioSessions.Add(session);
        await context.SaveChangesAsync(TestContext.CancellationToken);
        return session.Id;
    }

    private async Task<Guid> SeedTemplateAsync(Guid userId, string name, int seconds)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        var template = new CardioTemplate
        {
            Id = Guid.NewGuid(),
            Name = name,
            Phases = [new CardioTemplatePhase("Belastung", seconds, CardioTemplateTarget.ForZone(4))],
            CreatedAtUtc = DateTime.UtcNow,
            UpdatedAtUtc = DateTime.UtcNow,
            Version = 1,
        };
        context.CardioTemplates.Add(template);
        await context.SaveChangesAsync(TestContext.CancellationToken);
        return template.Id;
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

    [TestMethod]
    public async Task AssistantTicksCardioBlocksOfOwnWorkoutsOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        (Guid exerciseId, _) = await BaseStrengthExerciseAsync(owner);
        Guid foreignWorkout = await SeedCardioWorkoutAsync(other, "Fremd",
            [new(Guid.NewGuid(), "before", "warmup", CardioActivityTypes.Elliptical, 5, null, false)]);
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);

        Guid crossTrainer;
        using (JsonDocument plan = await WriteAsync(mcp, "save_training_plan", new()
        {
            ["name"] = "Push",
            ["entries"] = Json(new[] { new { exerciseId } }),
            ["cardioBlocks"] = Json(new object[]
            {
                new { activity = "Crosstrainer", targetMinutes = 5 },
                new { kind = "cooldown", activity = "Rowing", targetMinutes = 10, intensity = "locker" },
            }),
        }))
        {
            crossTrainer = plan.RootElement.GetProperty("result").GetProperty("cardioBlocks")[0].GetProperty("cardioBlockId").GetGuid();
        }

        // The workout takes the plan's blocks with new IDs; the named plan block is ticked off by hand.
        var log = new Dictionary<string, object?>
        {
            ["date"] = Iso(Today.AddDays(-1)),
            ["startTime"] = "18:00",
            ["planName"] = "Push",
            ["exercises"] = Json(new[] { new { exerciseId, sets = new[] { new { weightKg = 60m, repetitions = 10 } } } }),
        };
        using (JsonDocument saved = await WriteAsync(mcp, "log_workout", new Dictionary<string, object?>(log)
        {
            ["completedCardioBlockIds"] = Json(new[] { crossTrainer }),
        }))
        {
            JsonElement[] blocks = [.. saved.RootElement.GetProperty("result").GetProperty("cardioBlocks").EnumerateArray()];
            Assert.HasCount(2, blocks);
            Assert.AreNotEqual(crossTrainer, blocks[0].GetProperty("cardioBlockId").GetGuid());
            Assert.AreEqual("Crosstrainer", blocks[0].GetProperty("activityName").GetString());
            Assert.AreEqual("manual", blocks[0].GetProperty("doneBy").GetString());
            Assert.AreEqual("Rudergerät", blocks[1].GetProperty("activityName").GetString());
            Assert.IsFalse(blocks[1].GetProperty("done").GetBoolean());
        }

        await AssertRefusedAsync(mcp, "log_workout", "needs a plan", new Dictionary<string, object?>(log)
        {
            ["planName"] = null,
            ["completedCardioBlockIds"] = Json(new[] { crossTrainer }),
        });
        await AssertRefusedAsync(mcp, "log_workout", "no cardio block with ID", new Dictionary<string, object?>(log)
        {
            ["completedCardioBlockIds"] = Json(new[] { Guid.NewGuid() }),
        });

        // Without the argument the blocks are open, unless a session of the same activity exists that day. The
        // ticked IDs are part of the key against double logging, so this is a second workout.
        await SeedCardioOnWorkoutDayAsync(owner, CardioActivityTypes.Elliptical, null,
            Gainer.Core.Insights.LocalDays.StartOfDayUtc(Today.AddDays(-1), Gainer.Core.Insights.LocalDays.Default).AddHours(10));
        Guid logged;
        Guid crossTrainerBlock;
        Guid rowingBlock;
        using (JsonDocument saved = await WriteAsync(mcp, "log_workout", log))
        {
            JsonElement result = saved.RootElement.GetProperty("result");
            logged = result.GetProperty("workoutId").GetGuid();
            JsonElement[] blocks = [.. result.GetProperty("cardioBlocks").EnumerateArray()];
            Assert.AreEqual("cardioSession", blocks[0].GetProperty("doneBy").GetString());
            Assert.IsFalse(blocks[1].GetProperty("done").GetBoolean());
            crossTrainerBlock = blocks[0].GetProperty("cardioBlockId").GetGuid();
            rowingBlock = blocks[1].GetProperty("cardioBlockId").GetGuid();
        }

        // Ticking off and taking it back again, each after the user agreed.
        Dictionary<string, object?> tick = new() { ["workoutId"] = logged, ["cardioBlocks"] = Json(new[] { new { cardioBlockId = rowingBlock, completed = true } }) };
        await ConfirmAndWriteAsync(mcp, "update_workout", tick);
        Assert.AreEqual("manual", await CardioDoneByAsync(mcp, logged, 1));
        Dictionary<string, object?> untick = new() { ["workoutId"] = logged, ["cardioBlocks"] = Json(new[] { new { cardioBlockId = rowingBlock, completed = false } }) };
        await ConfirmAndWriteAsync(mcp, "update_workout", untick);
        Assert.IsNull(await CardioDoneByAsync(mcp, logged, 1));

        // A block done by the cardio session stays done, as in the app: nothing of the call changes.
        await AssertRefusedAsync(mcp, "update_workout", $"erledigt durch die Cardio-Einheit vom {Today.AddDays(-1):dd.MM.yyyy}", new()
        {
            ["workoutId"] = logged,
            ["title"] = "Push neu",
            ["cardioBlocks"] = Json(new[] { new { cardioBlockId = crossTrainerBlock, completed = false } }),
        });
        using (JsonDocument done = await JsonAsync(mcp, "update_workout", new()
        {
            ["workoutId"] = logged,
            ["cardioBlocks"] = Json(new[] { new { cardioBlockId = crossTrainerBlock, completed = true } }),
        }))
        {
            Assert.AreEqual("Unchanged", done.RootElement.GetProperty("status").GetString());
        }
        using (JsonDocument workout = await JsonAsync(mcp, "get_workout", new() { ["workoutId"] = logged }))
        {
            Assert.AreEqual("Push", workout.RootElement.GetProperty("title").GetString());
        }

        await AssertRefusedAsync(mcp, "update_workout", "no cardio block with this ID", new()
        {
            ["workoutId"] = logged,
            ["cardioBlocks"] = Json(new[] { new { cardioBlockId = Guid.NewGuid(), completed = true } }),
        });
        await AssertRefusedAsync(mcp, "update_workout", "appears twice", new()
        {
            ["workoutId"] = logged,
            ["cardioBlocks"] = Json(new[] { new { cardioBlockId = rowingBlock, completed = true }, new { cardioBlockId = rowingBlock, completed = false } }),
        });
        await AssertRefusedAsync(mcp, "update_workout", "No workout", new()
        {
            ["workoutId"] = foreignWorkout,
            ["cardioBlocks"] = Json(new[] { new { cardioBlockId = crossTrainerBlock, completed = true } }),
        });
        // A rowing session logged afterwards for the same day completes the open block, as in the app.
        (await WriteAsync(mcp, LogCardioTool, Log(Today.AddDays(-1), "20:00", CardioActivityTypes.Rowing, 10, null))).Dispose();
        Assert.AreEqual("cardioSession", await CardioDoneByAsync(mcp, logged, 1));

        await using AppDbContext others = PostgreSqlTestFixture.CreateContext(connectionString, other);
        Assert.AreEqual(1, (await others.Workouts.SingleAsync(item => item.Id == foreignWorkout, TestContext.CancellationToken)).Version);
        Assert.IsFalse((await others.WorkoutCardioBlocks.SingleAsync(TestContext.CancellationToken)).Completed);
    }

    /// <summary>DoneBy of the block at <paramref name="index"/> in get_workout; null when open.</summary>
    private async Task<string?> CardioDoneByAsync(McpClient mcp, Guid workoutId, int index)
    {
        using JsonDocument workout = await JsonAsync(mcp, "get_workout", new() { ["workoutId"] = workoutId });
        JsonElement doneBy = workout.RootElement.GetProperty("cardioBlocks")[index].GetProperty("doneBy");
        return doneBy.ValueKind == JsonValueKind.Null ? null : doneBy.GetString();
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

    /// <summary>A cardio session two hours after <see cref="Started"/>, or at <paramref name="start"/>.</summary>
    private async Task SeedCardioOnWorkoutDayAsync(Guid userId, string activityType, string? source, DateTime? start = null)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        CardioSession session = Cardio(Guid.NewGuid(), start ?? Started.AddHours(2), null, DateTime.UtcNow, activityType);
        session.AveragePowerWatts = null;
        session.Source = source;
        context.CardioSessions.Add(session);
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }
}
