using System.Text.Json;
using Gainer.Contracts.Sync;
using Gainer.Core.Profile;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;

namespace Gainer.IntegrationTests;

/// <summary>The energy of a training unit (#820) in the training and cardio tools and in log_workout and update_workout.</summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task AssistantEstimatesAndReadsTheEnergyOfOwnUnitsOnly()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        (Guid exerciseId, _) = await BaseStrengthExerciseAsync(owner);
        DateOnly day = Today.AddDays(-1);
        await SeedProfileAsync(owner, new UserProfileValues(day.AddYears(-35).AddDays(-30), 180m, ProfileSex.Male));
        await SeedCheckInAsync(owner, day.AddDays(-3), 80m);
        Guid foreignWorkout = await SeedWorkoutAsync(other, "Fremdtraining");
        Guid cardioId = await SeedSourcedCardioAsync(owner, Started, CardioSessionSources.HealthKit, "Apple Watch");
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            CardioSession session = await context.CardioSessions.SingleAsync(item => item.Id == cardioId, TestContext.CancellationToken);
            session.EnergyKcal = 412m;
            session.EnergyMethod = UnitEnergyMethods.Imported;
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);

        // 58 minutes, man of 35 years, 180 cm, 80 kg from the latest check-in before the day: 3.5 MET net of the BMR.
        Guid logged;
        using (JsonDocument saved = await WriteAsync(mcp, "log_workout", new()
        {
            ["date"] = Iso(day),
            ["startTime"] = "18:00",
            ["durationMinutes"] = 58,
            ["exercises"] = Json(new[] { new { exerciseId, sets = new[] { new { weightKg = 60m, repetitions = 10 } } } }),
        }))
        {
            JsonElement result = saved.RootElement.GetProperty("result");
            logged = result.GetProperty("workoutId").GetGuid();
            AssertEnergy(result, 200m, UnitEnergyMethods.Met);
        }

        using (JsonDocument workout = await JsonAsync(mcp, "get_workout", new() { ["workoutId"] = logged }))
        {
            AssertEnergy(workout.RootElement, 200m, UnitEnergyMethods.Met);
        }
        using (JsonDocument summary = await JsonAsync(mcp, "get_workout_summary", new() { ["workoutId"] = logged }))
        {
            AssertEnergy(summary.RootElement, 200m, UnitEnergyMethods.Met);
        }
        using (JsonDocument list = await JsonAsync(mcp, "list_workouts", []))
        {
            JsonElement[] items = list.RootElement.GetProperty("workouts").EnumerateArray().ToArray();
            Assert.DoesNotContain(foreignWorkout, items.Select(item => item.GetProperty("workoutId").GetGuid()));
            AssertEnergy(items.Single(item => item.GetProperty("workoutId").GetGuid() == logged), 200m, UnitEnergyMethods.Met);
        }
        using (JsonDocument cardio = await JsonAsync(mcp, "get_cardio_session", new() { ["sessionId"] = cardioId }))
        {
            AssertEnergy(cardio.RootElement, 412m, UnitEnergyMethods.Imported);
        }
        using (JsonDocument sessions = await JsonAsync(mcp, "list_cardio_sessions", []))
        {
            AssertEnergy(sessions.RootElement.GetProperty("sessions").EnumerateArray()
                .Single(item => item.GetProperty("sessionId").GetGuid() == cardioId), 412m, UnitEnergyMethods.Imported);
        }
        Assert.IsTrue((await CallAsync(mcp, "get_workout", new() { ["workoutId"] = foreignWorkout })).IsError);

        // A check-in of 90 kg on the day of the workout: the correction calculates the estimate anew.
        await SeedCheckInAsync(owner, day, 90m);
        await ConfirmAndWriteAsync(mcp, "update_workout", new() { ["workoutId"] = logged, ["title"] = "Push neu" });
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            Workout stored = await context.Workouts.SingleAsync(item => item.Id == logged, TestContext.CancellationToken);
            Assert.AreEqual(230m, stored.EnergyKcal);
            Assert.AreEqual(UnitEnergyMethods.Met, stored.EnergyMethod);
            Assert.AreEqual(UnitEnergy.AlgorithmVersion, stored.EnergyAlgorithm);
            // Energy from the watch stays on the next correction.
            stored.EnergyKcal = 321m;
            stored.EnergyMethod = UnitEnergyMethods.Watch;
            stored.EnergyAlgorithm = null;
            await context.SaveChangesAsync(TestContext.CancellationToken);
        }
        await ConfirmAndWriteAsync(mcp, "update_workout", new() { ["workoutId"] = logged, ["title"] = "Push später" });
        await using (AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, owner))
        {
            Workout stored = await context.Workouts.SingleAsync(item => item.Id == logged, TestContext.CancellationToken);
            Assert.AreEqual(321m, stored.EnergyKcal);
            Assert.AreEqual(UnitEnergyMethods.Watch, stored.EnergyMethod);
        }

        await using AppDbContext foreign = PostgreSqlTestFixture.CreateContext(connectionString, other);
        Workout untouched = await foreign.Workouts.SingleAsync(TestContext.CancellationToken);
        Assert.IsNull(untouched.EnergyKcal);
        Assert.AreEqual(1, untouched.Version);
    }

    /// <summary>Cardio inside a workout carries its own energy: the estimate of the workout leaves out its time (#1186).</summary>
    [TestMethod]
    public async Task EstimateOfAWorkoutLeavesOutOwnCardioInTheSamePeriod()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        (Guid exerciseId, _) = await BaseStrengthExerciseAsync(owner);
        DateOnly day = Today.AddDays(-1);
        await SeedProfileAsync(owner, new UserProfileValues(day.AddYears(-35).AddDays(-30), 180m, ProfileSex.Male));
        await SeedCheckInAsync(owner, day.AddDays(-3), 80m);
        DateTime started = Gainer.Core.Insights.LocalDays.StartOfDayUtc(day, Gainer.Core.Insights.LocalDays.Default).AddHours(12);
        TimeSpan localStart = TimeZoneInfo.ConvertTimeFromUtc(started, Gainer.Core.Insights.LocalDays.Default).TimeOfDay;
        // 30 minutes before the end; the ride of the other user must not count.
        await SeedCardioOnWorkoutDayAsync(owner, CardioActivityTypes.Elliptical, null, started.AddMinutes(58));
        await SeedCardioOnWorkoutDayAsync(other, CardioActivityTypes.Elliptical, null, started);
        await using McpClient mcp = await ConnectWriterAsync(app, SyncProtocol.CurrentVersion);

        using JsonDocument saved = await WriteAsync(mcp, "log_workout", new()
        {
            ["date"] = Iso(day),
            ["startTime"] = localStart.ToString(@"hh\:mm", System.Globalization.CultureInfo.InvariantCulture),
            ["durationMinutes"] = 88,
            ["exercises"] = Json(new[] { new { exerciseId, sets = new[] { new { weightKg = 60m, repetitions = 10 } } } }),
        });

        // 88 minutes without 30 of cardio count like the 58 minutes in the test above.
        AssertEnergy(saved.RootElement.GetProperty("result"), 200m, UnitEnergyMethods.Met);
    }

    private static void AssertEnergy(JsonElement item, decimal kcal, string method)
    {
        Assert.AreEqual(kcal, item.GetProperty("energyKcal").GetDecimal(), item.GetRawText());
        Assert.AreEqual(method, item.GetProperty("energyMethod").GetString());
    }
}
