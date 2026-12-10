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

/// <summary>Training write tools: plans, rhythm, workouts and own exercises, isolation, confirmation and the protocol gate.</summary>
public sealed partial class ConnectorFlowTests
{
    private static readonly string[] OwnPlanOrder = ["Push", "Plan Eigen"];
    private static readonly string[] LoggedSetTypes = ["warmup", "normal"];
    private static readonly string[] WorkoutChangeTools = ["update_workout", "delete_workout"];
    private static readonly string[] ChestOnly = ["Chest"];

    [TestMethod]
    public async Task AssistantChangesPlansAndTheRhythmOnlyForItsOwner()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        (Guid baseExercise, _) = await BaseStrengthExerciseAsync(owner);
        StageTwoSeed own = await SeedStageTwoAsync(owner, "Eigen", baseExercise, 1500);
        StageTwoSeed foreign = await SeedStageTwoAsync(other, "Fremd", baseExercise, 500);
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);

        // A new plan: exercises by name and ID, a superset label for both.
        Guid push;
        Guid[] pushEntries;
        Dictionary<string, object?> create = new()
        {
            ["name"] = "Push",
            ["entries"] = Json(new object[]
            {
                new { exerciseName = "drücken eigen", warmupSets = 1, workingSets = 3, superset = "A" },
                new { exerciseId = baseExercise, superset = "A" },
            }),
        };
        using (JsonDocument saved = await WriteAsync(mcp, "save_training_plan", create))
        {
            JsonElement plan = saved.RootElement.GetProperty("result");
            push = plan.GetProperty("planId").GetGuid();
            JsonElement[] entries = [.. plan.GetProperty("entries").EnumerateArray()];
            Assert.HasCount(2, entries);
            pushEntries = [.. entries.Select(entry => entry.GetProperty("entryId").GetGuid())];
            Assert.AreEqual(own.PressExerciseId, entries[0].GetProperty("exerciseId").GetGuid());
            Assert.AreEqual(3, entries[1].GetProperty("workingSets").GetInt32());
            Assert.AreEqual(entries[0].GetProperty("supersetId").GetGuid(), entries[1].GetProperty("supersetId").GetGuid());
            Assert.Contains("Drücken Eigen (1 Aufwärmsatz, 3 Sätze, Superset A)", saved.RootElement.GetProperty("summary").GetString()!);
        }

        // A retried call does not create the plan twice.
        using (JsonDocument repeated = await JsonAsync(mcp, "save_training_plan", create))
        {
            Assert.AreEqual("AlreadyDone", repeated.RootElement.GetProperty("status").GetString());
            Assert.AreEqual(push, repeated.RootElement.GetProperty("result").GetProperty("planId").GetGuid());
        }

        Assert.AreEqual(1, await CountPlansAsync(owner, "Push"));

        // Splitting the superset changes only the grouping; the question still shows the new grouping.
        using (JsonDocument regrouped = await JsonAsync(mcp, "save_training_plan", new()
        {
            ["planId"] = push,
            ["entries"] = Json(new object[] { new { entryId = pushEntries[0] }, new { entryId = pushEntries[1], superset = "B" } }),
        }))
        {
            Assert.AreEqual("ConfirmationRequired", regrouped.RootElement.GetProperty("status").GetString());
            string question = regrouped.RootElement.GetProperty("summary").GetString()!;
            Assert.Contains("Drücken Eigen (1 Aufwärmsatz, 3 Sätze, Superset A)", question);
            Assert.Contains("Superset B)", question);
        }

        // Exercises, plans and plan entries of the other user are not found, and their names stay hidden.
        foreach (Dictionary<string, object?> arguments in new Dictionary<string, object?>[]
        {
            new() { ["name"] = "Zugriff", ["entries"] = Json(new[] { new { exerciseName = "Drücken Fremd" } }) },
            new() { ["name"] = "Zugriff", ["entries"] = Json(new[] { new { exerciseId = foreign.PressExerciseId } }) },
            new() { ["planId"] = foreign.PlanId, ["name"] = "Übernommen" },
        })
        {
            CallToolResult refused = await CallAsync(mcp, "save_training_plan", arguments);
            Assert.IsTrue(refused.IsError);
            Assert.DoesNotContain("Fremd", Text(refused));
        }

        // Changing the seeded plan keeps the entry the assistant names and needs a confirmation.
        Guid keptEntry;
        using (JsonDocument plan = await JsonAsync(mcp, "get_training_plan", new() { ["planId"] = own.PlanId }))
        {
            keptEntry = plan.RootElement.GetProperty("entries")[1].GetProperty("entryId").GetGuid();
        }

        await ConfirmAndWriteAsync(mcp, "save_training_plan", new()
        {
            ["planId"] = own.PlanId,
            ["previousValues"] = "Plan",
            ["entries"] = Json(new[] { new { entryId = keptEntry, workingSets = 5 } }),
        });
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            TrainingPlanEntry entry = await context.TrainingPlanEntries.SingleAsync(item => item.PlanId == own.PlanId, TestContext.CancellationToken);
            Assert.AreEqual(keptEntry, entry.Id);
            Assert.AreEqual(5, entry.WorkingSets);
            Assert.AreEqual("Langsam", entry.Notes);
        }

        // Order of the active plans: a second identical call changes nothing.
        using (JsonDocument ordered = await WriteAsync(mcp, "reorder_training_plans", new() { ["planIds"] = Json(new[] { push, own.PlanId }) }))
        {
            Assert.AreSequenceEqual(OwnPlanOrder, ordered.RootElement.GetProperty("result").GetProperty("plans").EnumerateArray()
                .Select(plan => plan.GetProperty("name").GetString()!).ToArray());
        }

        using (JsonDocument again = await JsonAsync(mcp, "reorder_training_plans", new() { ["planIds"] = Json(new[] { push, own.PlanId }) }))
        {
            Assert.AreEqual("Unchanged", again.RootElement.GetProperty("status").GetString());
        }

        await AssertRhythmAsync(mcp, owner, push, foreign);

        // Archiving a plan and deleting the rhythm wait for the user's confirmation.
        await ConfirmAndWriteAsync(mcp, "archive_training_plan", new() { ["planId"] = own.PlanId });
        await ConfirmAndWriteAsync(mcp, "delete_training_schedule", new());
        Assert.IsTrue((await CallAsync(mcp, "archive_training_plan", new() { ["planId"] = foreign.PlanId })).IsError);

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            Assert.IsTrue((await context.TrainingPlans.SingleAsync(plan => plan.Id == own.PlanId, TestContext.CancellationToken)).IsArchived);
            Assert.IsNotNull((await context.TrainingSchedules.SingleAsync(TestContext.CancellationToken)).DeletedAtUtc);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, other))
        {
            Assert.IsTrue(await context.TrainingPlans.AllAsync(plan => plan.Version == 1, TestContext.CancellationToken));
            Assert.AreEqual(0, await context.TrainingSchedules.CountAsync(TestContext.CancellationToken));
        }

        Assert.IsGreaterThanOrEqualTo(8, await ServerBatchesAsync(owner));
        Assert.AreEqual(0, await ServerBatchesAsync(other));
    }

    /// <summary>The rhythm: create, replace with confirmation, move, skip and restore one workout, shift once.</summary>
    private async Task AssertRhythmAsync(McpClient mcp, Guid owner, Guid push, StageTwoSeed foreign)
    {
        string today = Iso(Today);
        (await WriteAsync(mcp, "save_training_schedule", new()
        {
            ["mode"] = "Weekly",
            ["slots"] = Json(new object[] { new { planId = push }, new { }, new { planName = "Plan Eigen" }, new { }, new { }, new { }, new { } }),
        })).Dispose();
        CallToolResult foreignSlot = await CallAsync(mcp, "save_training_schedule", new()
        {
            ["mode"] = "Cycle",
            ["slots"] = Json(new[] { new { planId = foreign.PlanId } }),
        });
        Assert.IsTrue(foreignSlot.IsError);
        Assert.DoesNotContain("Fremd", Text(foreignSlot));

        // Replacing a rhythm drops shifts and exceptions; the user confirms first. Today is slot 0: Push.
        await ConfirmAndWriteAsync(mcp, "save_training_schedule", new()
        {
            ["mode"] = "Cycle",
            ["slots"] = Json(new object[] { new { planName = "Push" }, new { } }),
        });

        using (JsonDocument skipped = await WriteAsync(mcp, "reschedule_workout", new() { ["action"] = "Skip", ["date"] = today }))
        {
            Assert.AreEqual("Skipped", skipped.RootElement.GetProperty("result").GetProperty("days")[0]
                .GetProperty("trainings")[0].GetProperty("status").GetString());
        }

        (await WriteAsync(mcp, "reschedule_workout", new() { ["action"] = "Restore", ["date"] = today })).Dispose();
        (await WriteAsync(mcp, "reschedule_workout", new()
        {
            ["action"] = "Move",
            ["date"] = today,
            ["planId"] = push,
            ["toDate"] = Iso(Today.AddDays(1)),
        })).Dispose();
        using (JsonDocument same = await JsonAsync(mcp, "reschedule_workout", new()
        {
            ["action"] = "Move",
            ["date"] = today,
            ["toDate"] = Iso(Today.AddDays(1)),
        }))
        {
            Assert.AreEqual("Unchanged", same.RootElement.GetProperty("status").GetString());
        }

        Dictionary<string, object?> shift = new() { ["fromDate"] = Iso(Today.AddDays(2)), ["days"] = 1 };
        (await WriteAsync(mcp, "shift_training_schedule", shift)).Dispose();
        using (JsonDocument repeated = await JsonAsync(mcp, "shift_training_schedule", shift))
        {
            Assert.AreEqual("AlreadyDone", repeated.RootElement.GetProperty("status").GetString());
        }

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        TrainingSchedule schedule = await context.TrainingSchedules.SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(TrainingScheduleMode.Cycle, schedule.Mode);
        Assert.AreEqual(Today, schedule.AnchorDate);
        TrainingScheduleDeviation moved = await context.TrainingScheduleExceptions.SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(Today.AddDays(1), moved.MovedToDate);
        TrainingScheduleShift shifted = await context.TrainingScheduleShifts.SingleAsync(TestContext.CancellationToken);
        Assert.AreEqual(1, shifted.Days);
    }

    [TestMethod]
    public async Task AssistantLogsWorkoutsAndOwnExercisesOnlyForItsOwner()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        (Guid baseExercise, string baseName) = await BaseStrengthExerciseAsync(owner);
        StageTwoSeed own = await SeedStageTwoAsync(owner, "Eigen", baseExercise, 1500);
        StageTwoSeed foreign = await SeedStageTwoAsync(other, "Fremd", baseExercise, 500);
        Guid foreignWorkout = await SeedWorkoutAsync(other, "Fremdtraining");
        Guid recording = await SeedRecordingWorkoutAsync(owner, own.CustomExerciseId);
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);

        // A finished workout of yesterday: names are resolved and shown, a repeat within two minutes is not logged twice.
        var log = new Dictionary<string, object?>
        {
            ["date"] = Iso(Today.AddDays(-1)),
            ["startTime"] = "18:00",
            ["durationMinutes"] = 70,
            ["planId"] = own.PlanId,
            ["exercises"] = Json(new object[]
            {
                new
                {
                    exerciseName = "Drücken Eigen",
                    sets = new object[] { new { type = "Warmup", weightKg = 40m, repetitions = 10 }, new { weightKg = 80m, repetitions = 8 } },
                },
                new { exerciseId = baseExercise, sets = new[] { new { weightKg = 60m, repetitions = 12 } } },
            }),
        };
        Guid logged;
        using (JsonDocument saved = await WriteAsync(mcp, "log_workout", log))
        {
            logged = saved.RootElement.GetProperty("result").GetProperty("workoutId").GetGuid();
            string summary = saved.RootElement.GetProperty("summary").GetString()!;
            Assert.Contains("Plan Eigen", summary);
            Assert.Contains("Drücken Eigen (Aufwärmen 40 kg × 10, 80 kg × 8)", summary);
        }

        using (JsonDocument repeated = await JsonAsync(mcp, "log_workout", log))
        {
            Assert.AreEqual("AlreadyDone", repeated.RootElement.GetProperty("status").GetString());
        }

        Assert.IsTrue((await CallAsync(mcp, "log_workout", new Dictionary<string, object?>(log)
        {
            ["exercises"] = Json(new[] { new { exerciseId = foreign.PressExerciseId, sets = new[] { new { repetitions = 5 } } } }),
        })).IsError);
        Assert.IsTrue((await CallAsync(mcp, "log_workout", new Dictionary<string, object?>(log)
        {
            ["date"] = Iso(Today),
            ["startTime"] = "23:59",
        })).IsError);

        await AssertWorkoutCorrectionsAsync(mcp, owner, logged, recording, foreignWorkout);
        await AssertOwnExercisesAsync(mcp, owner, own, foreign, baseExercise, baseName);

        // Deleting the logged workout needs a confirmation.
        await ConfirmAndWriteAsync(mcp, "delete_workout", new() { ["workoutId"] = logged });
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            Assert.IsNotNull((await context.Workouts.SingleAsync(item => item.Id == logged, TestContext.CancellationToken)).DeletedAtUtc);
        }

        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, other))
        {
            Assert.IsTrue(await context.Workouts.AllAsync(item => item.Version == 1, TestContext.CancellationToken));
            Assert.IsTrue(await context.Exercises.Where(item => item.OwnerUserId == other)
                .AllAsync(item => item.Version == 1, TestContext.CancellationToken));
        }

        Assert.AreEqual(0, await ServerBatchesAsync(other));
    }

    /// <summary>Corrections keep the IDs the call does not change; the recording workout and foreign ones stay untouched.</summary>
    private async Task AssertWorkoutCorrectionsAsync(McpClient mcp, Guid owner, Guid logged, Guid recording, Guid foreignWorkout)
    {
        Guid kept;
        using (JsonDocument workout = await JsonAsync(mcp, "get_workout", new() { ["workoutId"] = logged }))
        {
            kept = workout.RootElement.GetProperty("exercises")[0].GetProperty("workoutExerciseId").GetGuid();
        }

        Guid[] setsBefore = await SetIdsAsync(owner, kept);
        Guid mobilityEntry = await AddMobilityEntryAsync(owner, logged);
        await ConfirmAndWriteAsync(mcp, "update_workout", new()
        {
            ["workoutId"] = logged,
            ["title"] = "Push am Abend",
            ["exercises"] = Json(new[]
            {
                new { workoutExerciseId = kept, sets = new object[] { new { type = "Warmup", weightKg = 40m, repetitions = 10 }, new { weightKg = 82.5m, repetitions = 8 } } },
            }),
        });
        Assert.AreSequenceEqual(setsBefore, await SetIdsAsync(owner, kept));
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            // Without mobilityEntries a correction keeps the block "Dehnen & Mobilität" as it is.
            Assert.AreEqual(mobilityEntry, (await context.WorkoutMobilityEntries
                .SingleAsync(item => item.WorkoutId == logged, TestContext.CancellationToken)).Id);
            Assert.AreEqual(1, await context.WorkoutExercises.CountAsync(item => item.WorkoutId == logged, TestContext.CancellationToken));
            Assert.AreSequenceEqual(LoggedSetTypes, await context.WorkoutSets.Where(item => item.WorkoutExerciseId == kept)
                .OrderBy(item => item.Position).Select(item => WorkoutSetTypes.ToStorageValue(item.SetType))
                .ToArrayAsync(TestContext.CancellationToken));
        }

        // The phone records this workout: neither a correction nor a deletion reaches it.
        foreach (string tool in WorkoutChangeTools)
        {
            CallToolResult refused = await CallAsync(mcp, tool, new() { ["workoutId"] = recording });
            Assert.IsTrue(refused.IsError);
            Assert.Contains("recording", Text(refused));
            CallToolResult foreign = await CallAsync(mcp, tool, new() { ["workoutId"] = foreignWorkout });
            Assert.IsTrue(foreign.IsError);
            Assert.DoesNotContain("Fremd", Text(foreign));
        }
    }

    private async Task<Guid> AddMobilityEntryAsync(Guid owner, Guid workoutId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        Guid catalogId = await context.MobilityExercises.OrderBy(item => item.Name).Select(item => item.Id)
            .FirstAsync(TestContext.CancellationToken);
        var entry = new WorkoutMobilityEntry
        {
            Id = Guid.NewGuid(),
            WorkoutId = workoutId,
            MobilityExerciseId = catalogId,
            DurationSeconds = 30,
        };
        context.WorkoutMobilityEntries.Add(entry);
        await context.SaveChangesAsync(TestContext.CancellationToken);
        return entry.Id;
    }

    /// <summary>Own exercises: create, duplicate name, change with confirmation, archive, merge and the recording guard.</summary>
    private async Task AssertOwnExercisesAsync(
        McpClient mcp, Guid owner, StageTwoSeed own, StageTwoSeed foreign, Guid baseExercise, string baseName)
    {
        Guid created;
        using (JsonDocument saved = await WriteAsync(mcp, "save_exercise", new()
        {
            ["name"] = "Kabelzug Eigen",
            ["type"] = "Strength",
            ["primaryMuscles"] = Json(ChestOnly),
            ["equipment"] = "Kabel",
        }))
        {
            created = saved.RootElement.GetProperty("result").GetProperty("exerciseId").GetGuid();
            Assert.AreEqual("chest", saved.RootElement.GetProperty("result").GetProperty("primaryMuscles")[0].GetString());
        }

        Assert.Contains("already called", Text(await CallAsync(mcp, "save_exercise", new() { ["name"] = baseName, ["type"] = "Strength" })));
        Assert.IsTrue((await CallAsync(mcp, "save_exercise", new() { ["exerciseId"] = baseExercise, ["notes"] = "x" })).IsError);
        CallToolResult foreignExercise = await CallAsync(mcp, "save_exercise", new() { ["exerciseId"] = foreign.CustomExerciseId, ["notes"] = "x" });
        Assert.IsTrue(foreignExercise.IsError);
        Assert.DoesNotContain("Fremd", Text(foreignExercise));

        await ConfirmAndWriteAsync(mcp, "save_exercise", new() { ["exerciseId"] = created, ["weightFactor"] = 2m });
        await ConfirmAndWriteAsync(mcp, "archive_exercise", new() { ["name"] = "Kabelzug Eigen" });

        // The phone records a workout with the own exercise: merging it would rewrite that workout.
        CallToolResult busy = await CallAsync(mcp, "merge_exercises", new()
        {
            ["sourceExerciseId"] = own.CustomExerciseId,
            ["targetExerciseId"] = baseExercise,
            ["confirmationToken"] = await ConfirmationTokenAsync(mcp, "merge_exercises", new()
            {
                ["sourceExerciseId"] = own.CustomExerciseId,
                ["targetExerciseId"] = baseExercise,
            }),
        });
        Assert.IsTrue(busy.IsError);
        Assert.Contains("recording", Text(busy));

        Dictionary<string, object?> merge = new() { ["sourceName"] = "Drücken Eigen", ["targetExerciseId"] = baseExercise };
        string token = await ConfirmationTokenAsync(mcp, "merge_exercises", merge);
        using (JsonDocument merged = await WriteAsync(mcp, "merge_exercises", new Dictionary<string, object?>(merge) { ["confirmationToken"] = token }))
        {
            Assert.AreEqual(1, merged.RootElement.GetProperty("result").GetProperty("updatedWorkouts").GetInt32());
        }

        Assert.IsTrue((await CallAsync(mcp, "merge_exercises", new()
        {
            ["sourceExerciseId"] = foreign.PressExerciseId,
            ["targetExerciseId"] = baseExercise,
        })).IsError);
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        Assert.IsTrue((await context.Exercises.SingleAsync(item => item.Id == own.PressExerciseId, TestContext.CancellationToken)).IsArchived);
        Assert.IsFalse(await context.WorkoutExercises.AnyAsync(item => item.SourceExerciseId == own.PressExerciseId, TestContext.CancellationToken));
        Exercise archived = await context.Exercises.SingleAsync(item => item.Id == created, TestContext.CancellationToken);
        Assert.IsTrue(archived.IsArchived);
        Assert.AreEqual(2m, archived.WeightFactor);
    }

    [TestMethod]
    public async Task TrainingWriteToolsRejectInvalidCallsWithoutWriting()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        (Guid baseExercise, _) = await BaseStrengthExerciseAsync(owner);
        StageTwoSeed own = await SeedStageTwoAsync(owner, "Eigen", baseExercise, 1500);
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);
        string today = Iso(Today);
        object[] restOnly = [new { }, new { }];

        // Plans: unknown value source, foreign entry ID, archived plan, sets and names the rules reject.
        await AssertRefusedAsync(mcp, "save_training_plan", "previousValues", new() { ["name"] = "X", ["previousValues"] = "Workout" });
        await AssertRefusedAsync(mcp, "save_training_plan", "no entry with this ID", new()
        {
            ["planId"] = own.PlanId,
            ["entries"] = Json(new[] { new { entryId = Guid.NewGuid() } }),
        });
        await AssertRefusedAsync(mcp, "save_training_plan", "archived", new() { ["planId"] = own.ArchivedPlanId, ["name"] = "Neu" });
        await AssertRefusedAsync(mcp, "save_training_plan", "invalid", new()
        {
            ["name"] = "Leer",
            ["entries"] = Json(new[] { new { exerciseId = baseExercise, warmupSets = 0, workingSets = 0 } }),
        });
        await AssertRefusedAsync(mcp, "save_training_plan", "Several exercises match", new()
        {
            ["name"] = "Mehrdeutig",
            ["entries"] = Json(new[] { new { exerciseName = "Eigen" } }),
        });
        await AssertRefusedAsync(mcp, "reorder_training_plans", "every active plan", new() { ["planIds"] = Json(Array.Empty<Guid>()) });
        Guid second;
        using (JsonDocument created = await WriteAsync(mcp, "save_training_plan", new() { ["name"] = "Plan Eigen" }))
        {
            second = created.RootElement.GetProperty("result").GetProperty("planId").GetGuid();
        }

        // An archived plan is no slot of a new rhythm.
        await AssertRefusedAsync(mcp, "save_training_schedule", "archived", new()
        {
            ["mode"] = "Cycle",
            ["slots"] = Json(new[] { new { planId = second }, new { planId = own.ArchivedPlanId } }),
        });

        // Rhythm: mode, slot counts, rest days only, ambiguous plan names, actions without a rhythm.
        await AssertRefusedAsync(mcp, "reschedule_workout", "no training rhythm", new() { ["action"] = "Skip", ["date"] = today });
        await AssertRefusedAsync(mcp, "save_training_schedule", "Cycle, Weekly or Sequence", new() { ["mode"] = "Daily", ["slots"] = Json(restOnly) });
        await AssertRefusedAsync(mcp, "save_training_schedule", "seven slots", new() { ["mode"] = "Weekly", ["slots"] = Json(restOnly) });
        await AssertRefusedAsync(mcp, "save_training_schedule", "active plan", new() { ["mode"] = "Cycle", ["slots"] = Json(restOnly) });
        await AssertRefusedAsync(mcp, "save_training_schedule", "Several plans", new()
        {
            ["mode"] = "Cycle",
            ["slots"] = Json(new[] { new { planName = "Plan Eigen" } }),
        });
        (await WriteAsync(mcp, "save_training_schedule", new()
        {
            ["mode"] = "Cycle",
            ["slots"] = Json(new object[] { new { planId = own.PlanId }, new { } }),
        })).Dispose();
        await AssertRefusedAsync(mcp, "reschedule_workout", "Move, Skip or Restore", new() { ["action"] = "Jump", ["date"] = today });
        await AssertRefusedAsync(mcp, "reschedule_workout", "toDate", new() { ["action"] = "Move", ["date"] = today });
        await AssertRefusedAsync(mcp, "reschedule_workout", "No workout", new() { ["action"] = "Skip", ["date"] = Iso(Today.AddDays(1)) });
        await AssertRefusedAsync(mcp, "reschedule_workout", "neither moved nor skipped", new() { ["action"] = "Restore", ["date"] = today });
        await AssertRefusedAsync(mcp, "shift_training_schedule", "before the rhythm starts", new() { ["fromDate"] = Iso(Today.AddDays(-1)), ["days"] = 1 });
        (await WriteAsync(mcp, "shift_training_schedule", new() { ["fromDate"] = today, ["days"] = 31 })).Dispose();
        await AssertRefusedAsync(mcp, "shift_training_schedule", "at most 31 days", new() { ["fromDate"] = today, ["days"] = 1 });

        // A plan archived after it was put into the rhythm may stay in its slot.
        await ConfirmAndWriteAsync(mcp, "archive_training_plan", new() { ["planId"] = own.PlanId });
        await ConfirmAndWriteAsync(mcp, "save_training_schedule", new()
        {
            ["mode"] = "Cycle",
            ["slots"] = Json(new[] { new { planId = own.PlanId }, new { planId = second } }),
        });

        // Workouts: times, sets and exercises the rules reject.
        Dictionary<string, object?> workout = new()
        {
            ["date"] = Iso(Today.AddDays(-1)),
            ["startTime"] = "25:00",
            ["exercises"] = Json(new[] { new { exerciseId = baseExercise, sets = new[] { new { type = "Normal", repetitions = 5 } } } }),
        };
        await AssertRefusedAsync(mcp, "log_workout", "startTime", workout);
        await AssertRefusedAsync(mcp, "log_workout", "type must be", new Dictionary<string, object?>(workout)
        {
            ["startTime"] = "07:00",
            ["exercises"] = Json(new[] { new { exerciseId = baseExercise, sets = new[] { new { type = "Superset", repetitions = 5 } } } }),
        });
        await AssertRefusedAsync(mcp, "log_workout", "needs its sets", new Dictionary<string, object?>(workout)
        {
            ["startTime"] = "07:00",
            ["exercises"] = Json(new[] { new { exerciseId = baseExercise } }),
        });
        await AssertRefusedAsync(mcp, "log_workout", "durationMinutes", new Dictionary<string, object?>(workout)
        {
            ["startTime"] = "07:00",
            ["durationMinutes"] = 0,
        });
        await AssertRefusedAsync(mcp, "update_workout", "No workout", new() { ["workoutId"] = Guid.NewGuid() });

        // Own exercises: archived, unknown type, factors out of range.
        await AssertRefusedAsync(mcp, "save_exercise", "archived", new() { ["exerciseId"] = own.ArchivedExerciseId, ["notes"] = "x" });
        await AssertRefusedAsync(mcp, "save_exercise", "type must be", new() { ["name"] = "Rudern Neu", ["type"] = "Cardio" });
        await AssertRefusedAsync(mcp, "save_exercise", "invalid", new() { ["name"] = "Rudern Neu", ["type"] = "Strength", ["weightFactor"] = 20m });
        await AssertRefusedAsync(mcp, "archive_exercise", "Catalog exercises", new() { ["exerciseId"] = baseExercise });
        await AssertRefusedAsync(mcp, "merge_exercises", "another active exercise", new()
        {
            ["sourceExerciseId"] = own.PressExerciseId,
            ["targetExerciseId"] = own.PressExerciseId,
        });

        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner);
        Assert.AreEqual(0, await context.Workouts.CountAsync(TestContext.CancellationToken));
        // The plan the assistant created is unchanged since; the seeded one was only archived.
        Assert.AreEqual(1, await context.TrainingPlans.CountAsync(plan => plan.Id == second && plan.Version == 1,
            TestContext.CancellationToken));
        Assert.IsTrue(await context.Exercises.Where(item => item.OwnerUserId == owner)
            .AllAsync(item => item.Version == 1, TestContext.CancellationToken));
    }

    [TestMethod]
    public async Task TrainingWritesWaitForAnAppThatMergesTrainingChanges()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        Guid writer = await RegisterWriterAsync(appClient, SyncProtocol.TrainingMergeVersion - 1);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        // Protocol 6 merges nutrition but not training: water is logged, the plan waits for the update.
        (await WriteAsync(mcp, "log_water", new() { ["addMl"] = 250 })).Dispose();
        Dictionary<string, object?> plan = new() { ["name"] = "Ganzkörper" };
        CallToolResult oldApp = await CallAsync(mcp, "save_training_plan", plan);
        Assert.IsTrue(oldApp.IsError);
        Assert.Contains("update the app", Text(oldApp));
        Assert.AreEqual(0, await CountAsync<TrainingPlan>(owner));
        Assert.AreEqual(1, await ServerBatchesAsync(owner));

        await RegisterWriterAsync(appClient, SyncProtocol.TrainingMergeVersion, writer);
        (await WriteAsync(mcp, "save_training_plan", plan)).Dispose();
        Assert.AreEqual(1, await CountAsync<TrainingPlan>(owner));
    }

    /// <summary>The call is a tool error whose message contains <paramref name="reason"/>.</summary>
    private async Task AssertRefusedAsync(McpClient mcp, string tool, string reason, Dictionary<string, object?> arguments)
    {
        CallToolResult result = await CallAsync(mcp, tool, arguments);
        Assert.IsTrue(result.IsError, $"{tool}: {Text(result)}");
        Assert.Contains(reason, Text(result), tool);
    }

    /// <summary>The owner with a passkey, an app on <paramref name="protocol"/> as writer and a connection that may write.</summary>
    private async Task<McpClient> ConnectWriterAsync(WebApplication app, int protocol)
    {
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        await RegisterWriterAsync(appClient, protocol);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        return await ConnectMcpAsync(app, tokens.AccessToken);
    }

    /// <summary>A workout the phone is recording (no end), with one exercise.</summary>
    private async Task<Guid> SeedRecordingWorkoutAsync(Guid userId, Guid exerciseId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        Guid workoutId = Guid.NewGuid();
        DateTime started = DateTime.UtcNow.AddMinutes(-20);
        await new WorkoutMutationHandler(context, new CurrentUser(userId), TimeProvider.System, null).CreateAsync(
            CreateWorkoutMutation.Create(
                MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
                new WorkoutValues(workoutId, "Läuft", null, started, null, "exercise", null, null,
                [
                    new WorkoutExerciseValues(Guid.NewGuid(), exerciseId, "Eigene Übung Eigen", "strength", null, null,
                        [new WorkoutSetValues(Guid.NewGuid(), "normal", 50m, 10, null, null)]),
                ])),
            TestContext.CancellationToken);
        return workoutId;
    }

    private async Task<int> CountPlansAsync(Guid userId, string name)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return await context.TrainingPlans.CountAsync(plan => plan.Name == name, TestContext.CancellationToken);
    }

    private async Task<Guid[]> SetIdsAsync(Guid userId, Guid workoutExerciseId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        return await context.WorkoutSets.Where(item => item.WorkoutExerciseId == workoutExerciseId)
            .OrderBy(item => item.Position).Select(item => item.Id).ToArrayAsync(TestContext.CancellationToken);
    }

    private static JsonElement Json(object value) => JsonSerializer.SerializeToElement(value, SyncJson);
}
