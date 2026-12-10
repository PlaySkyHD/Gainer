using System.Net;
using System.Text.Json;
using Gainer.Api.Controllers;
using Gainer.Contracts.Sharing;
using Gainer.Contracts.Sync;
using Gainer.Core.Access;
using Gainer.Core.Sharing;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.DependencyInjection;

namespace Gainer.IntegrationTests;

/// <summary>Links follow the account: deactivation, a withdrawn consent and the deletion remove them; the export names them.</summary>
[TestClass]
public sealed class ShareLinkAccountTests
{
    private static readonly JsonSerializerOptions WebJson = new(JsonSerializerDefaults.Web);

    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task DeactivationAndAWithdrawnConsentRemoveAllLinksOfThatAccountOnly()
    {
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(TestContext.CancellationToken);
        (Guid deactivated, _) = await host.SignedInAsync("deactivated@example.test");
        (Guid withdrawing, HttpClient withdrawingClient) = await host.SignedInAsync("withdrawing@example.test");
        (Guid other, _) = await host.SignedInAsync("other@example.test");
        await host.SeedLinksAsync(deactivated, 2);
        await host.SeedLinksAsync(withdrawing, 2);
        await host.SeedLinksAsync(other, 1);

        await using (AsyncServiceScope scope = host.App.Services.CreateAsyncScope())
        {
            AccountChangeResult result = await scope.ServiceProvider.GetRequiredService<IAccountStatusService>()
                .SetActiveAsync(deactivated, false, TestContext.CancellationToken);
            Assert.AreEqual(AccountChangeResult.Changed, result);
        }

        using HttpResponseMessage withdrawn = await withdrawingClient.DeleteAsync(
            "/api/v1/account/health-consent", TestContext.CancellationToken);
        Assert.IsTrue(withdrawn.IsSuccessStatusCode, await withdrawn.Content.ReadAsStringAsync(TestContext.CancellationToken));

        Assert.AreEqual(0, await CountAsync(host, deactivated));
        Assert.AreEqual(0, await CountAsync(host, withdrawing));
        Assert.AreEqual(1, await CountAsync(host, other));
    }

    [TestMethod]
    public async Task DeletionRemovesTheLinks()
    {
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(TestContext.CancellationToken);
        (Guid deleted, _) = await host.SignedInAsync("deleted@example.test");
        (Guid other, _) = await host.SignedInAsync("other@example.test");
        await host.SeedLinksAsync(deleted, 3);
        await host.SeedLinksAsync(other, 1);

        // Deactivated without the status service, so only the deletion step can remove the links.
        await using (AppDbContext context = host.Context())
        {
            await context.Users.Where(user => user.Id == deleted).ExecuteUpdateAsync(
                update => update.SetProperty(user => user.IsActive, false), TestContext.CancellationToken);
        }

        Assert.AreEqual(3, await CountAsync(host, deleted));
        await using (AsyncServiceScope scope = host.App.Services.CreateAsyncScope())
        {
            AccountDeletionResult result = await scope.ServiceProvider.GetRequiredService<IAccountDeletionService>()
                .DeleteAsync(deleted, TestContext.CancellationToken);
            Assert.AreEqual(AccountDeletionResult.Deleted, result, result.ToString());
        }

        Assert.AreEqual(0, await CountAsync(host, deleted));
        Assert.AreEqual(1, await CountAsync(host, other));
    }

    [TestMethod]
    public async Task ExportNamesTheOwnLinksWithoutTokenHashOrSnapshot()
    {
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(TestContext.CancellationToken);
        (Guid owner, HttpClient client) = await host.SignedInAsync("owner@example.test");
        (Guid other, HttpClient otherClient) = await host.SignedInAsync("other@example.test");
        Guid workout = await host.SeedSimpleWorkoutAsync(owner, "Export Push");
        (Guid id, string path) = await ShareLinkTestHost.CreatedLinkAsync(
            client, ShareLinkTestHost.WorkoutLink(workout, notes: true, displayName: "Alex"));
        Guid foreignWorkout = await host.SeedSimpleWorkoutAsync(other, "Fremdes Training");
        await ShareLinkTestHost.CreatedLinkAsync(otherClient, ShareLinkTestHost.WorkoutLink(foreignWorkout));

        await using AppDbContext context = host.Context(owner);
        var controller = new AccountExportController(new AccountDataExportQuery(context), TimeProvider.System)
        {
            ControllerContext = new ControllerContext { HttpContext = new DefaultHttpContext() },
        };
        ActionResult<AccountExportResponse> action = await controller.Get(TestContext.CancellationToken);
        AccountExportResponse response = (AccountExportResponse)((OkObjectResult)action.Result!).Value!;

        ShareLinkExportResponse exported = response.ShareLinks!.Single();
        Assert.AreEqual("workout", exported.Kind);
        Assert.AreEqual(workout, exported.WorkoutId);
        Assert.StartsWith("Export Push", exported.Title);
        Assert.IsTrue(exported.IncludeNotes);
        Assert.IsFalse(exported.IncludeMeals);
        Assert.IsFalse(exported.IncludeHeartRate);
        Assert.AreEqual("Alex", exported.DisplayName);
        string json = JsonSerializer.Serialize(response, WebJson);
        Assert.Contains("\"shareLinks\":[", json);
        Assert.DoesNotContain(path["/s/".Length..], json);
        Assert.DoesNotContain(id.ToString(), json);
        Assert.DoesNotContain("tokenHash", json);
        Assert.DoesNotContain("snapshot", json, StringComparison.OrdinalIgnoreCase);
        Assert.DoesNotContain("Fremdes Training", json);
    }

    private static async Task<int> CountAsync(ShareLinkTestHost host, Guid userId)
    {
        await using AppDbContext context = host.Context();
        return await context.ShareLinks.IgnoreQueryFilters().CountAsync(link => link.UserId == userId);
    }
}
