using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Insights;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;

namespace Gainer.IntegrationTests;

/// <summary>Breaks ("Pause") of the training rhythm and the streak of reached weekly goals over MCP (#1192).</summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task AssistantEntersChangesAndDeletesABreakForItsOwnerOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        StageFourSeed own = await SeedStageFourAsync(owner, "Eigen");
        await SeedStageFourAsync(other, "Fremd");
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);
        // Push every day from today on.
        await ConfirmAndWriteAsync(mcp, "save_training_schedule", new()
        {
            ["mode"] = "Cycle",
            ["slots"] = Json(new[] { new { planId = own.PushPlanId } }),
        });

        // A new break needs no confirmation; the same one again changes nothing.
        DateOnly from = Today.AddDays(1);
        using (JsonDocument added = await WriteAsync(mcp, "save_training_break", new() { ["from"] = Iso(from), ["through"] = Iso(from.AddDays(2)) }))
        {
            JsonElement only = added.RootElement.GetProperty("result").GetProperty("rhythm").GetProperty("breaks").EnumerateArray().Single();
            Assert.AreEqual(Iso(from), only.GetProperty("from").GetString());
        }
        using (JsonDocument same = await JsonAsync(mcp, "save_training_break", new() { ["from"] = Iso(from), ["through"] = Iso(from.AddDays(2)) }))
        {
            Assert.AreEqual("Unchanged", same.RootElement.GetProperty("status").GetString());
        }

        using (JsonDocument schedule = await JsonAsync(mcp, "get_training_schedule", new() { ["days"] = 5 }))
        {
            JsonElement[] days = schedule.RootElement.GetProperty("days").EnumerateArray().ToArray();
            Assert.AreEqual("Planned OnBreak OnBreak OnBreak Planned", string.Join(' ',
                days.Select(day => day.GetProperty("trainings")[0].GetProperty("status").GetString())));
            Assert.AreEqual("1 2 3", string.Join(' ',
                Enumerable.Range(0, days.Length).Where(index => days[index].GetProperty("isBreak").GetBoolean())));
            Assert.AreEqual("Rest", days[1].GetProperty("automaticDayKind").GetString());
        }

        await AssertRefusedAsync(mcp, "reschedule_workout", "break of the user", new()
        {
            ["action"] = "Move",
            ["date"] = Iso(Today),
            ["toDate"] = Iso(from),
        });
        await AssertRefusedAsync(mcp, "save_training_break", "before from", new() { ["from"] = Iso(from), ["through"] = Iso(Today) });
        await AssertRefusedAsync(mcp, "save_training_break", "at most 366 days", new() { ["from"] = Iso(from), ["through"] = Iso(from.AddDays(366)) });
        await AssertRefusedAsync(mcp, "save_training_break", "No break starts", new()
        {
            ["from"] = Iso(from),
            ["through"] = Iso(from),
            ["replacesFrom"] = Iso(from.AddDays(1)),
        });

        // Ending it a day earlier and joining a following one change an existing break: both ask first.
        await ConfirmAndWriteAsync(mcp, "save_training_break", new()
        {
            ["from"] = Iso(from),
            ["through"] = Iso(from.AddDays(1)),
            ["replacesFrom"] = Iso(from),
        });
        await ConfirmAndWriteAsync(mcp, "save_training_break", new() { ["from"] = Iso(from.AddDays(2)), ["through"] = Iso(from.AddDays(4)) });
        await AssertBreaksAsync(owner, $"{Iso(from)}..{Iso(from.AddDays(4))}");

        // A new rhythm keeps the break.
        await ConfirmAndWriteAsync(mcp, "save_training_schedule", new()
        {
            ["mode"] = "Sequence",
            ["slots"] = Json(new[] { new { planId = own.PushPlanId }, new { planId = own.PullPlanId } }),
            ["weeklyGoal"] = 2,
        });
        await AssertBreaksAsync(owner, $"{Iso(from)}..{Iso(from.AddDays(4))}");

        await ConfirmAndWriteAsync(mcp, "delete_training_break", new() { ["from"] = Iso(from) });
        await AssertBreaksAsync(owner, string.Empty);
        await using AppDbContext foreignContext = PostgreSqlTestFixture.CreateContext(connectionString, other);
        Assert.AreEqual(1, (await foreignContext.TrainingSchedules.SingleAsync(TestContext.CancellationToken)).Version);
    }

    [TestMethod]
    public async Task AssistantLooksPastALongBreakExplainsItAndShortensAnOldOne()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        StageFourSeed own = await SeedStageFourAsync(owner, "Eigen");
        await SeedStageFourAsync(other, "Fremd");
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);
        // Push today, Pull tomorrow and so on.
        await ConfirmAndWriteAsync(mcp, "save_training_schedule", new()
        {
            ["mode"] = "Cycle",
            ["slots"] = Json(new[] { new { planId = own.PushPlanId }, new { planId = own.PullPlanId } }),
        });

        // Today's workout goes to tomorrow, then a break of 90 days begins there.
        DateOnly from = Today.AddDays(1);
        (await WriteAsync(mcp, "reschedule_workout", Reschedule("Move", Today, own.PushPlanId, from))).Dispose();
        (await WriteAsync(mcp, "save_training_break", Break(from, from.AddDays(89)))).Dispose();
        using (JsonDocument today = await JsonAsync(mcp, "get_training_today", []))
        {
            Assert.AreEqual(Iso(from.AddDays(90)), today.RootElement.GetProperty("nextPlanned").GetProperty("date").GetString());
        }

        const string Reason = "drops out in a break of the user";
        await AssertRefusedAsync(mcp, "reschedule_workout", Reason, Reschedule("Move", from, own.PullPlanId, Today));
        await AssertRefusedAsync(mcp, "reschedule_workout", Reason, Reschedule("Skip", from, own.PullPlanId));
        Assert.AreEqual(1, await ExceptionCountAsync());
        (await WriteAsync(mcp, "reschedule_workout", Reschedule("Restore", from, own.PushPlanId))).Dispose();
        Assert.AreEqual(0, await ExceptionCountAsync());

        // A joined break from 400 days ago until yesterday, for both users.
        DateOnly old = Today.AddDays(-400);
        await SeedBreakAsync(owner, old, Today.AddDays(-1));
        await SeedBreakAsync(other, old, Today.AddDays(-1));

        // Making a break longer or moving its first day keeps the limits.
        await AssertRefusedAsync(mcp, "save_training_break", "at most 366 days", Break(from, from.AddDays(366), from));
        await AssertRefusedAsync(mcp, "save_training_break", "at most 366 days", Break(old, Today, old));
        await AssertRefusedAsync(mcp, "save_training_break", "at most 366 days", Break(old.AddDays(1), old.AddDays(2), old));
        await AssertRefusedAsync(mcp, "save_training_break", "at most 366 days", Break(old, old.AddDays(3)));
        await AssertRefusedAsync(mcp, "save_training_break", "before from", Break(old, old.AddDays(-1), old));

        // Shortening does not: first still longer than 366 days, then only its first day lies too far back.
        string running = $"{Iso(from)}..{Iso(from.AddDays(89))}";
        await ConfirmAndWriteAsync(mcp, "save_training_break", Break(old, Today.AddDays(-10), old));
        await AssertBreaksAsync(owner, $"{Iso(old)}..{Iso(Today.AddDays(-10))};{running}");
        await ConfirmAndWriteAsync(mcp, "save_training_break", Break(old, old.AddDays(6), old));
        await AssertBreaksAsync(owner, $"{Iso(old)}..{Iso(old.AddDays(6))};{running}");
        await AssertBreaksAsync(other, $"{Iso(old)}..{Iso(Today.AddDays(-1))}");

        static Dictionary<string, object?> Break(DateOnly from, DateOnly through, DateOnly? replacesFrom = null) => new()
        {
            ["from"] = Iso(from),
            ["through"] = Iso(through),
            ["replacesFrom"] = replacesFrom is { } start ? Iso(start) : null,
        };

        static Dictionary<string, object?> Reschedule(string action, DateOnly date, Guid planId, DateOnly? toDate = null) => new()
        {
            ["action"] = action,
            ["date"] = Iso(date),
            ["planId"] = planId,
            ["toDate"] = toDate is { } target ? Iso(target) : null,
        };

        async Task<int> ExceptionCountAsync()
        {
            await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner);
            return await context.TrainingScheduleExceptions.CountAsync(TestContext.CancellationToken);
        }
    }

    /// <summary>A stored break without the limits for entering one, as joined breaks can become.</summary>
    private async Task SeedBreakAsync(Guid userId, DateOnly from, DateOnly through)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.TrainingScheduleBreaks.Add(new TrainingScheduleBreak
        {
            Id = Guid.NewGuid(),
            ScheduleId = await context.TrainingSchedules.Select(item => item.Id).SingleAsync(TestContext.CancellationToken),
            FromDate = from,
            ThroughDate = through,
        });
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    [TestMethod]
    public async Task AssistantReadsTheWeekStreakWithEarlierGoalsAndBreaks()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        StageFourSeed own = await SeedStageFourAsync(owner, "Eigen");
        StageFourSeed foreign = await SeedStageFourAsync(other, "Fremd");
        DateOnly week = WeekStreak.MondayOf(Today);
        // One training day in each of the weeks -1, -2, -4 and -5; week -3 has none, for the other user every week does.
        foreach (int back in new[] { 1, 2, 4, 5 }) await SeedWeekdayWorkoutAsync(owner, week.AddDays(-7 * back), own.PushPlanId);
        foreach (int back in Enumerable.Range(1, 8)) await SeedWeekdayWorkoutAsync(other, week.AddDays(-7 * back), foreign.PushPlanId);
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);
        await SaveSequenceAsync(1);
        Assert.AreEqual(2, await StreakTodayAsync());

        // A single day of break in the empty week carries the streak over it.
        DateOnly empty = week.AddDays(-21);
        (await WriteAsync(mcp, "save_training_break", new() { ["from"] = Iso(empty.AddDays(6)), ["through"] = Iso(empty.AddDays(6)) })).Dispose();
        Assert.AreEqual(4, await StreakTodayAsync());
        using (JsonDocument review = await JsonAsync(mcp, "get_week_review", new() { ["weekStart"] = Iso(empty) }))
        {
            JsonElement streak = review.RootElement.GetProperty("weekStreak");
            Assert.AreEqual(2, streak.GetProperty("weeks").GetInt32());
            Assert.IsTrue(streak.GetProperty("paused").GetBoolean());
        }

        // The first goal began ten weeks ago; a higher one applies from this week on, the last week keeps the goal it had.
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            Assert.IsNull((await context.TrainingScheduleGoalPeriods.SingleAsync(TestContext.CancellationToken)).Goal);
            DateOnly begin = week.AddDays(-70);
            await context.TrainingScheduleGoalPeriods.ExecuteUpdateAsync(
                set => set.SetProperty(item => item.ThroughWeek, begin), TestContext.CancellationToken);
        }

        await SaveSequenceAsync(4);
        Assert.AreEqual(4, await StreakTodayAsync());
        using (JsonDocument review = await JsonAsync(mcp, "get_week_review", []))
        {
            Assert.AreEqual(1, review.RootElement.GetProperty("training").GetProperty("weeklyGoal").GetInt32());
            Assert.AreEqual(4, review.RootElement.GetProperty("weekStreak").GetProperty("weeks").GetInt32());
        }

        // Without a weekly goal there is no streak.
        await SaveSequenceAsync(0);
        using JsonDocument today = await JsonAsync(mcp, "get_training_today", []);
        Assert.IsTrue(IsEmpty(today.RootElement.GetProperty("rhythm"), "weekStreak"));
        Assert.DoesNotContain("Fremd", today.RootElement.GetRawText());

        Task SaveSequenceAsync(int goal) => ConfirmAndWriteAsync(mcp, "save_training_schedule", new()
        {
            ["mode"] = "Sequence",
            ["slots"] = Json(new[] { new { planId = own.PushPlanId }, new { planId = own.PullPlanId } }),
            ["weeklyGoal"] = goal,
        });

        async Task<int> StreakTodayAsync()
        {
            using JsonDocument result = await JsonAsync(mcp, "get_training_today", []);
            return result.RootElement.GetProperty("rhythm").GetProperty("weekStreak").GetInt32();
        }
    }

    /// <summary>A finished workout on the Tuesday of the week starting on <paramref name="week"/>.</summary>
    private Task<Guid> SeedWeekdayWorkoutAsync(Guid userId, DateOnly week, Guid planId) =>
        SeedStrengthWorkoutAsync(userId, "Push", LocalDays.StartOfDayUtc(week.AddDays(1), LocalDays.Default).AddHours(9), planId);

    private async Task AssertBreaksAsync(Guid userId, string expected)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        TrainingScheduleBreak[] stored = await context.TrainingScheduleBreaks.OrderBy(item => item.FromDate).ToArrayAsync(TestContext.CancellationToken);
        Assert.AreEqual(expected, string.Join(';', stored.Select(item => $"{Iso(item.FromDate)}..{Iso(item.ThroughDate)}")));
    }
}
