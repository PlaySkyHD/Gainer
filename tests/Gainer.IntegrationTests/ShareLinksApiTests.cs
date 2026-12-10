using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Gainer.Contracts.Sharing;
using Gainer.Core.Access;
using Gainer.Core.Sharing;

namespace Gainer.IntegrationTests;

/// <summary>The REST endpoints of share links with two users: create, list, end, errors, limit and rate limit.</summary>
[TestClass]
public sealed class ShareLinksApiTests
{
    private static readonly JsonSerializerOptions WebJson = new(JsonSerializerDefaults.Web);

    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task OwnerCreatesListsAndEndsOwnLinksAndNobodyElseSeesOrEndsThem()
    {
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(TestContext.CancellationToken);
        (Guid owner, HttpClient client) = await host.SignedInAsync("owner@example.test");
        (_, HttpClient other) = await host.SignedInAsync("admin@example.test", AccountRoles.Operator);
        Guid workout = await host.SeedSimpleWorkoutAsync(owner, "Push A");

        using HttpResponseMessage created = await ShareLinkTestHost.CreateLinkAsync(client, ShareLinkTestHost.WorkoutLink(workout, displayName: " Alex "));
        Assert.AreEqual(HttpStatusCode.Created, created.StatusCode);
        ShareLinkCreatedResponse body = (await created.Content.ReadFromJsonAsync<ShareLinkCreatedResponse>(TestContext.CancellationToken))!;
        Assert.MatchesRegex("^/s/[A-Za-z0-9_-]{22}$", body.Path);
        Assert.StartsWith("Push A", body.Title);
        Assert.IsNotNull(body.ExpiresAt);
        Assert.AreEqual(DateTimeKind.Utc, body.ExpiresAt.Value.Kind);
        Assert.AreEqual(30, (int)Math.Round((body.ExpiresAt.Value - DateTime.UtcNow).TotalDays));

        string listed = await client.GetStringAsync(ShareLinkTestHost.LinksPath, TestContext.CancellationToken);
        Assert.DoesNotContain(body.Path, listed);
        Assert.DoesNotContain("path", listed);
        ShareLinkListResponse list = JsonSerializer.Deserialize<ShareLinkListResponse>(listed, WebJson)!;
        ShareLinkResponse item = list.Items.Single();
        Assert.AreEqual(body.Id, item.Id);
        Assert.AreEqual("workout", item.Kind);
        Assert.AreEqual(workout, item.WorkoutId);
        Assert.IsNull(item.LocalDate);
        Assert.IsFalse(item.IncludeMeals);
        Assert.AreEqual("Alex", item.DisplayName);

        // An account operator sees, ends and shares nothing of another account.
        ShareLinkListResponse foreignList = (await other.GetFromJsonAsync<ShareLinkListResponse>(ShareLinkTestHost.LinksPath, TestContext.CancellationToken))!;
        Assert.IsEmpty(foreignList.Items);
        using (HttpResponseMessage foreignDelete = await other.DeleteAsync($"{ShareLinkTestHost.LinksPath}/{body.Id}", TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.NotFound, foreignDelete.StatusCode);
            Assert.AreEqual(ShareLinkException.NotFound, await ShareLinkTestHost.ProblemCodeAsync(foreignDelete));
        }

        using (HttpResponseMessage foreignCreate = await ShareLinkTestHost.CreateLinkAsync(other, ShareLinkTestHost.WorkoutLink(workout)))
        {
            Assert.AreEqual(HttpStatusCode.NotFound, foreignCreate.StatusCode);
            Assert.AreEqual(ShareLinkException.NotFound, await ShareLinkTestHost.ProblemCodeAsync(foreignCreate));
        }

        using HttpClient anonymous = host.Client();
        using (HttpResponseMessage stillThere = await anonymous.GetAsync(body.Path, TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.OK, stillThere.StatusCode);
        }

        using (HttpResponseMessage ended = await client.DeleteAsync($"{ShareLinkTestHost.LinksPath}/{body.Id}", TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.NoContent, ended.StatusCode);
        }

        using (HttpResponseMessage again = await client.DeleteAsync($"{ShareLinkTestHost.LinksPath}/{body.Id}", TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.NotFound, again.StatusCode);
        }

        using HttpResponseMessage gone = await anonymous.GetAsync(body.Path, TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.NotFound, gone.StatusCode);
    }

    [TestMethod]
    public async Task InvalidRequestsEmptyDaysAndRunningWorkoutsAreRefusedWithStableCodes()
    {
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(TestContext.CancellationToken);
        (Guid owner, HttpClient client) = await host.SignedInAsync("owner@example.test");
        Guid workout = await host.SeedSimpleWorkoutAsync(owner);
        (Guid exerciseId, string name) = await host.BaseExerciseAsync(owner);
        Guid running = await host.SeedWorkoutAsync(owner, "Läuft", DateTime.UtcNow.AddMinutes(-20), null, null,
            (exerciseId, name, null, [("normal", 60m, 10, null)]));

        object[] invalid =
        [
            new { kind = "week", localDate = ShareLinkTestHost.Yesterday },
            new { kind = "workout" },
            new { kind = "workout", workoutId = workout, localDate = ShareLinkTestHost.Yesterday },
            new { kind = "workout", workoutId = workout, expiresInDays = 14 },
            new { kind = "workout", workoutId = workout, displayName = new string('x', 41) },
        ];
        foreach (object request in invalid)
        {
            using HttpResponseMessage response = await ShareLinkTestHost.CreateLinkAsync(client, request);
            Assert.AreEqual(HttpStatusCode.BadRequest, response.StatusCode, JsonSerializer.Serialize(request));
            Assert.AreEqual(ShareLinkException.Invalid, await ShareLinkTestHost.ProblemCodeAsync(response));
        }

        object[] missing =
        [
            ShareLinkTestHost.WorkoutLink(running),
            ShareLinkTestHost.WorkoutLink(Guid.NewGuid()),
        ];
        foreach (object request in missing)
        {
            using HttpResponseMessage response = await ShareLinkTestHost.CreateLinkAsync(client, request);
            Assert.AreEqual(HttpStatusCode.NotFound, response.StatusCode, JsonSerializer.Serialize(request));
            Assert.AreEqual(ShareLinkException.NotFound, await ShareLinkTestHost.ProblemCodeAsync(response));
        }

        // An empty day has its own code: the app names the reason instead of suggesting a retry.
        using (HttpResponseMessage emptyDay = await ShareLinkTestHost.CreateLinkAsync(
                   client, ShareLinkTestHost.DayLink(ShareLinkTestHost.Yesterday.AddDays(-20))))
        {
            Assert.AreEqual(HttpStatusCode.NotFound, emptyDay.StatusCode);
            Assert.AreEqual(ShareLinkException.EmptyDay, await ShareLinkTestHost.ProblemCodeAsync(emptyDay));
        }

        Assert.IsEmpty((await client.GetFromJsonAsync<ShareLinkListResponse>(ShareLinkTestHost.LinksPath, TestContext.CancellationToken))!.Items);
    }

    [TestMethod]
    public async Task FiftyActiveLinksAreTheLimit()
    {
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(TestContext.CancellationToken);
        (Guid owner, HttpClient client) = await host.SignedInAsync("owner@example.test");
        Guid workout = await host.SeedSimpleWorkoutAsync(owner);
        await host.SeedLinksAsync(owner, ShareLinkRules.MaxActiveLinks);

        using HttpResponseMessage refused = await ShareLinkTestHost.CreateLinkAsync(client, ShareLinkTestHost.WorkoutLink(workout));

        Assert.AreEqual(HttpStatusCode.Conflict, refused.StatusCode);
        Assert.AreEqual(ShareLinkException.LimitReached, await ShareLinkTestHost.ProblemCodeAsync(refused));
    }

    [TestMethod]
    public async Task TheThirtyFirstCreationInAnHourIsRateLimited()
    {
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(TestContext.CancellationToken);
        (Guid owner, HttpClient client) = await host.SignedInAsync("owner@example.test");
        (_, HttpClient other) = await host.SignedInAsync("other@example.test");
        Guid workout = await host.SeedSimpleWorkoutAsync(owner);
        for (int index = 0; index < ShareLinkRules.CreatePermitsPerHour; index++)
        {
            await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.WorkoutLink(workout, expiresInDays: 7));
        }

        using HttpResponseMessage limited = await ShareLinkTestHost.CreateLinkAsync(client, ShareLinkTestHost.WorkoutLink(workout));
        Assert.AreEqual(HttpStatusCode.TooManyRequests, limited.StatusCode);
        Assert.AreEqual("rate_limited", await ShareLinkTestHost.ProblemCodeAsync(limited));

        // The limit belongs to the account.
        using HttpResponseMessage foreign = await ShareLinkTestHost.CreateLinkAsync(other, ShareLinkTestHost.WorkoutLink(workout));
        Assert.AreEqual(HttpStatusCode.NotFound, foreign.StatusCode);
    }
}
