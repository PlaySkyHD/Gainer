using System.Text.Json;
using Gainer.Core.Mutations;
using Gainer.Core.Training;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.EntityFrameworkCore;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;

namespace Gainer.IntegrationTests;

/// <summary>The block "Dehnen &amp; Mobilität" of a workout in get_workout.</summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task GetWorkoutShowsOwnMobilityEntriesWithNamesAndTotalDuration()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        (Guid stretchId, string stretchName, Guid drillId, string drillName) = await MobilityPairAsync();
        Guid ownWorkout = await SeedMobilityWorkoutAsync(owner, "Push",
            [new(Guid.NewGuid(), stretchId, 60, true), new(Guid.NewGuid(), drillId, 30, false)]);
        Guid foreignWorkout = await SeedMobilityWorkoutAsync(other, "Fremd", [new(Guid.NewGuid(), drillId, 90, false)]);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        using (JsonDocument workout = await JsonAsync(mcp, "get_workout", new() { ["workoutId"] = ownWorkout }))
        {
            JsonElement[] entries = [.. workout.RootElement.GetProperty("mobilityEntries").EnumerateArray()];
            Assert.HasCount(2, entries);
            Assert.AreEqual(stretchId, entries[0].GetProperty("mobilityExerciseId").GetGuid());
            Assert.AreEqual(stretchName, entries[0].GetProperty("name").GetString());
            Assert.AreEqual(60, entries[0].GetProperty("durationSeconds").GetInt32());
            Assert.IsTrue(entries[0].GetProperty("perSide").GetBoolean());
            Assert.AreEqual(drillId, entries[1].GetProperty("mobilityExerciseId").GetGuid());
            Assert.AreEqual(drillName, entries[1].GetProperty("name").GetString());
            Assert.AreEqual(30, entries[1].GetProperty("durationSeconds").GetInt32());
            Assert.IsFalse(entries[1].GetProperty("perSide").GetBoolean());
            Assert.AreEqual(150, workout.RootElement.GetProperty("mobilitySeconds").GetInt32());
        }

        CallToolResult foreign = await CallAsync(mcp, "get_workout", new() { ["workoutId"] = foreignWorkout });
        Assert.IsTrue(foreign.IsError);
        Assert.Contains("not found", Text(foreign));
        Assert.DoesNotContain("Fremd", Text(foreign));
    }

    /// <summary>A per-side stretch and a mobility drill without sides from the static catalog.</summary>
    private async Task<(Guid StretchId, string StretchName, Guid DrillId, string DrillName)> MobilityPairAsync()
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString);
        MobilityExercise stretch = await context.MobilityExercises.AsNoTracking()
            .Where(item => item.Kind == MobilityExerciseKind.Stretch && item.PerSide)
            .OrderBy(item => item.Name).FirstAsync(TestContext.CancellationToken);
        MobilityExercise drill = await context.MobilityExercises.AsNoTracking()
            .Where(item => item.Kind == MobilityExerciseKind.Mobility && !item.PerSide)
            .OrderBy(item => item.Name).FirstAsync(TestContext.CancellationToken);
        return (stretch.Id, stretch.Name, drill.Id, drill.Name);
    }

    private async Task<Guid> SeedMobilityWorkoutAsync(Guid userId, string title, IReadOnlyList<WorkoutMobilityEntryValues> entries)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        Guid workoutId = Guid.NewGuid();
        await new WorkoutMutationHandler(context, new CurrentUser(userId), TimeProvider.System, null).CreateAsync(
            CreateWorkoutMutation.Create(
                MutationMetadata.Create(Guid.NewGuid(), Guid.NewGuid(), 1),
                new WorkoutValues(workoutId, title, null, Started, Started.AddHours(1), "exercise", null, null, [], entries)),
            TestContext.CancellationToken);
        return workoutId;
    }
}
