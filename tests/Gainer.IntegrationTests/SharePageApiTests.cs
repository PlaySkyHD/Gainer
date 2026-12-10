using System.Net;
using Gainer.Api.Sharing;
using Gainer.Core.Sharing;
using Gainer.Infrastructure.Persistence;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

/// <summary>The public page over HTTP: a valid link, one 404 page for every invalid case, headers and the rate limit.</summary>
[TestClass]
public sealed class SharePageApiTests
{
    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task ValidLinkShowsTheSnapshotWithItsHeadersAndKeepsItAfterTheWorkoutChanges()
    {
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(TestContext.CancellationToken);
        (Guid owner, HttpClient client) = await host.SignedInAsync("owner@example.test");
        Guid workout = await host.SeedSimpleWorkoutAsync(owner, "Push A");
        (_, string path) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.WorkoutLink(workout));
        using HttpClient anonymous = host.Client();

        using HttpResponseMessage page = await anonymous.GetAsync(path, TestContext.CancellationToken);
        string html = await page.Content.ReadAsStringAsync(TestContext.CancellationToken);

        Assert.AreEqual(HttpStatusCode.OK, page.StatusCode);
        Assert.AreEqual("text/html", page.Content.Headers.ContentType?.MediaType);
        Assert.Contains("<h1>Push A", html);
        AssertShareHeaders(page, cacheable: false);

        await using (AppDbContext context = host.Context(owner))
        {
            await context.Workouts.Where(item => item.Id == workout)
                .ExecuteUpdateAsync(update => update.SetProperty(item => item.Title, "Umbenannt"), TestContext.CancellationToken);
        }

        string again = await anonymous.GetStringAsync(path, TestContext.CancellationToken);
        Assert.Contains("<h1>Push A", again);
        Assert.DoesNotContain("Umbenannt", again);

        using HttpResponseMessage image = await anonymous.GetAsync(SharePage.ImagePath, TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.OK, image.StatusCode);
        Assert.AreEqual("image/png", image.Content.Headers.ContentType?.MediaType);
        byte[] png = await image.Content.ReadAsByteArrayAsync(TestContext.CancellationToken);
        Assert.AreSequenceEqual(new byte[] { 0x89, 0x50, 0x4E, 0x47 }, png[..4]);
        AssertShareHeaders(image, cacheable: true);
    }

    [TestMethod]
    public async Task EveryInvalidLinkGetsTheSameNotFoundPage()
    {
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(TestContext.CancellationToken);
        (Guid owner, HttpClient client) = await host.SignedInAsync("owner@example.test");
        (Guid inactive, HttpClient inactiveClient) = await host.SignedInAsync("inactive@example.test");
        Guid workout = await host.SeedSimpleWorkoutAsync(owner, "Push A");
        (Guid revokedId, string revoked) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.WorkoutLink(workout));
        (Guid expiredId, string expired) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.WorkoutLink(workout));
        Guid inactiveWorkout = await host.SeedSimpleWorkoutAsync(inactive, "Pull B");
        (_, string ofInactive) = await ShareLinkTestHost.CreatedLinkAsync(inactiveClient, ShareLinkTestHost.WorkoutLink(inactiveWorkout));

        using (HttpResponseMessage deleted = await client.DeleteAsync($"{ShareLinkTestHost.LinksPath}/{revokedId}", TestContext.CancellationToken))
        {
            Assert.AreEqual(HttpStatusCode.NoContent, deleted.StatusCode);
        }

        await using (AppDbContext context = host.Context())
        {
            await context.ShareLinks.IgnoreQueryFilters().Where(link => link.Id == expiredId).ExecuteUpdateAsync(
                update => update
                    .SetProperty(link => link.CreatedAtUtc, DateTime.UtcNow.AddDays(-8))
                    .SetProperty(link => link.ExpiresAtUtc, DateTime.UtcNow.AddDays(-1)),
                TestContext.CancellationToken);
            await context.Users.Where(user => user.Id == inactive).ExecuteUpdateAsync(
                update => update.SetProperty(user => user.IsActive, false), TestContext.CancellationToken);
        }

        using HttpClient anonymous = host.Client();
        string[] paths =
        [
            "/s/kurz",
            "/s/" + new string('A', 23),
            "/s/" + ShareLinkRules.NewToken(),
            revoked,
            expired,
            ofInactive,
        ];
        byte[] expected = System.Text.Encoding.UTF8.GetBytes(SharePage.NotFound);
        foreach (string path in paths)
        {
            using HttpResponseMessage response = await anonymous.GetAsync(path, TestContext.CancellationToken);
            Assert.AreEqual(HttpStatusCode.NotFound, response.StatusCode, path);
            Assert.AreSequenceEqual(expected, await response.Content.ReadAsByteArrayAsync(TestContext.CancellationToken), path);
            AssertShareHeaders(response, cacheable: false);
        }
    }

    [TestMethod]
    public async Task TheSixtyFirstCallInAMinuteGetsTheFixedTooManyPage()
    {
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(TestContext.CancellationToken);
        using HttpClient anonymous = host.Client();
        string path = "/s/" + ShareLinkRules.NewToken();
        for (int call = 0; call < ShareLinkRules.PagePermitsPerMinute; call++)
        {
            using HttpResponseMessage allowed = await anonymous.GetAsync(path, TestContext.CancellationToken);
            Assert.AreEqual(HttpStatusCode.NotFound, allowed.StatusCode, $"call {call + 1}");
        }

        using HttpResponseMessage limited = await anonymous.GetAsync(path, TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.TooManyRequests, limited.StatusCode);
        Assert.AreEqual("text/html", limited.Content.Headers.ContentType?.MediaType);
        Assert.AreEqual(SharePage.TooMany, await limited.Content.ReadAsStringAsync(TestContext.CancellationToken));
        AssertShareHeaders(limited, cacheable: false);

        using HttpResponseMessage image = await anonymous.GetAsync(SharePage.ImagePath, TestContext.CancellationToken);
        Assert.AreEqual(HttpStatusCode.TooManyRequests, image.StatusCode);

        // The API keeps its ProblemDetails on 429.
        using HttpResponseMessage api = await anonymous.GetAsync("/api/v1/system/status", TestContext.CancellationToken);
        Assert.AreNotEqual("text/html", api.Content.Headers.ContentType?.MediaType);
    }

    private static void AssertShareHeaders(HttpResponseMessage response, bool cacheable)
    {
        Assert.AreEqual(SharePage.ContentSecurityPolicy, response.Headers.GetValues("Content-Security-Policy").Single());
        Assert.AreEqual("noindex, nofollow, noarchive", response.Headers.GetValues("X-Robots-Tag").Single());
        Assert.AreEqual("no-referrer", response.Headers.GetValues("Referrer-Policy").Single());
        Assert.AreEqual("nosniff", response.Headers.GetValues("X-Content-Type-Options").Single());
        Assert.AreEqual(cacheable ? "public, max-age=86400" : "no-store", response.Headers.CacheControl?.ToString());
    }
}
