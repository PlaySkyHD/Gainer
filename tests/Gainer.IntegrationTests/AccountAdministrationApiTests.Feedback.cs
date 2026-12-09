using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using Gainer.Api.Security;
using Gainer.Contracts.Feedback;
using Gainer.Core.Access;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using Microsoft.AspNetCore.Identity;
using Microsoft.Extensions.DependencyInjection;

namespace Gainer.IntegrationTests;

/// <summary>Feedback from the app and its review by admins, with real accounts.</summary>
public sealed partial class AccountAdministrationApiTests
{
    private const string FeedbackPath = "/api/v1/feedback";
    private const string FeedbackReviewPath = "/api/v1/account-operator/feedback";

    [TestMethod]
    public async Task AppFeedbackReachesAdminsWithEmailAndIsFinishedOnce()
    {
        await using WebApplication app = await CreateApplicationAsync();
        using HttpClient client = CreateClient(app);
        TestSession owner = await CreateOwnerAsync(app, client);
        (_, TestSession member) = await InviteAndAcceptAsync(client, owner, "member@example.test");

        using (HttpResponseMessage created = await SendAsync(client, member, HttpMethod.Post, FeedbackPath,
                   new SubmitFeedbackRequest("bug", "Training", "Nach 82 kg stürzt die App ab", "1.4.0 (212)")))
        {
            Assert.AreEqual(HttpStatusCode.Created, created.StatusCode, await created.Content.ReadAsStringAsync(TestContext.CancellationToken));
            Assert.AreNotEqual(Guid.Empty, (await created.Content.ReadFromJsonAsync<SubmitFeedbackResponse>(TestContext.CancellationToken))!.Id);
        }

        await AssertCodeAsync(HttpStatusCode.BadRequest, "feedback_invalid",
            SendAsync(client, member, HttpMethod.Post, FeedbackPath, new SubmitFeedbackRequest("bug", null, "   ", null)));
        await AssertCodeAsync(HttpStatusCode.BadRequest, "feedback_invalid",
            SendAsync(client, member, HttpMethod.Post, FeedbackPath, new SubmitFeedbackRequest("bug", null, new string('x', 2001), null)));
        await AssertCodeAsync(HttpStatusCode.BadRequest, "feedback_invalid",
            SendAsync(client, member, HttpMethod.Post, FeedbackPath, new SubmitFeedbackRequest("praise", null, "Toll", null)));
        await AssertStatusAsync(HttpStatusCode.Created,
            SendAsync(client, owner, HttpMethod.Post, FeedbackPath, new SubmitFeedbackRequest("wish", null, "Eigenes Feedback", null)));

        // A member without the admin role sees nothing.
        await AssertStatusAsync(HttpStatusCode.Forbidden, SendAsync(client, member, HttpMethod.Get, FeedbackReviewPath));

        FeedbackListResponse fresh = await ReadAsync<FeedbackListResponse>(
            SendAsync(client, owner, HttpMethod.Get, FeedbackReviewPath + "?status=new"));
        Assert.AreEqual(2, fresh.NewCount);
        FeedbackSummaryResponse bug = fresh.Items.Single(item => item.Category == "bug");
        Assert.AreEqual("member@example.test", bug.Email);
        Assert.AreEqual("app", bug.Source);
        Assert.AreEqual("1.4.0 (212)", bug.Client);
        Assert.AreEqual("Training", bug.Area);
        Assert.AreEqual("new", bug.Status);
        Assert.AreEqual(OwnerEmail, fresh.Items.Single(item => item.Category == "wish").Email);

        FeedbackDetailResponse detail = await ReadAsync<FeedbackDetailResponse>(
            SendAsync(client, owner, HttpMethod.Get, $"{FeedbackReviewPath}/{bug.Id}"));
        Assert.AreEqual("seen", detail.Status);
        Assert.AreEqual("Nach 82 kg stürzt die App ab", detail.Text);
        Assert.AreEqual(bug.Id, (await ReadAsync<FeedbackListResponse>(
            SendAsync(client, owner, HttpMethod.Get, FeedbackReviewPath + "?status=seen"))).Items.Single().Id);
        await AssertCodeAsync(HttpStatusCode.NotFound, "feedback_not_found",
            SendAsync(client, owner, HttpMethod.Get, $"{FeedbackReviewPath}/{Guid.NewGuid()}"));
        await AssertCodeAsync(HttpStatusCode.BadRequest, "feedback_invalid",
            SendAsync(client, owner, HttpMethod.Get, FeedbackReviewPath + "?status=all"));

        await AssertCodeAsync(HttpStatusCode.BadRequest, "feedback_invalid",
            SendAsync(client, owner, HttpMethod.Post, $"{FeedbackReviewPath}/{bug.Id}/status", new SetFeedbackStatusRequest("seen")));
        await AssertStatusAsync(HttpStatusCode.NoContent,
            SendAsync(client, owner, HttpMethod.Post, $"{FeedbackReviewPath}/{bug.Id}/status", new SetFeedbackStatusRequest("discarded")));
        await AssertCodeAsync(HttpStatusCode.Conflict, "feedback_status_final",
            SendAsync(client, owner, HttpMethod.Post, $"{FeedbackReviewPath}/{bug.Id}/status", new SetFeedbackStatusRequest("adopted")));
        await AssertCodeAsync(HttpStatusCode.NotFound, "feedback_not_found",
            SendAsync(client, owner, HttpMethod.Post, $"{FeedbackReviewPath}/{Guid.NewGuid()}/status", new SetFeedbackStatusRequest("adopted")));
        FeedbackListResponse done = await ReadAsync<FeedbackListResponse>(
            SendAsync(client, owner, HttpMethod.Get, FeedbackReviewPath + "?status=done"));
        Assert.AreEqual("discarded", done.Items.Single().Status);
        Assert.AreEqual(1, done.NewCount);
    }

    [TestMethod]
    public async Task EleventhAppFeedbackIsRateLimited()
    {
        await using WebApplication app = await CreateApplicationAsync();
        using HttpClient client = CreateClient(app);
        TestSession owner = await CreateOwnerAsync(app, client);
        (_, TestSession member) = await InviteAndAcceptAsync(client, owner, "member@example.test");
        for (int index = 0; index < 10; index++)
        {
            await AssertStatusAsync(HttpStatusCode.Created,
                SendAsync(client, member, HttpMethod.Post, FeedbackPath, new SubmitFeedbackRequest("bug", null, $"Fehler {index}", null)));
        }

        await AssertCodeAsync(HttpStatusCode.TooManyRequests, "feedback_rate_limited",
            SendAsync(client, member, HttpMethod.Post, FeedbackPath, new SubmitFeedbackRequest("bug", null, "Elf", null)));
        await AssertStatusAsync(HttpStatusCode.Created,
            SendAsync(client, owner, HttpMethod.Post, FeedbackPath, new SubmitFeedbackRequest("bug", null, "Anderes Konto", null)));
    }

    [TestMethod]
    public async Task FeedbackReviewNeedsAnActiveAdminRoleAndAnAppToken()
    {
        await using WebApplication app = await CreateApplicationAsync();
        using HttpClient client = CreateClient(app);
        TestSession owner = await CreateOwnerAsync(app, client);
        (Guid memberId, TestSession member) = await InviteAndAcceptAsync(client, owner, "member@example.test");
        await AssertStatusAsync(HttpStatusCode.NoContent, SetRoleAsync(client, owner, memberId, isAccountOperator: true));
        await AssertStatusAsync(HttpStatusCode.OK, SendAsync(client, member, HttpMethod.Get, FeedbackReviewPath));

        // Same access token after the role was revoked in the database.
        await AssertStatusAsync(HttpStatusCode.NoContent, SetRoleAsync(client, owner, memberId, isAccountOperator: false));
        await AssertStatusAsync(HttpStatusCode.Forbidden, SendAsync(client, member, HttpMethod.Get, FeedbackReviewPath));

        string connectorToken;
        await using (AsyncServiceScope scope = app.Services.CreateAsyncScope())
        {
            UserManager<AppUser> users = scope.ServiceProvider.GetRequiredService<UserManager<AppUser>>();
            IDeviceSessionService sessions = scope.ServiceProvider.GetRequiredService<IDeviceSessionService>();
            AccessTokenIssuer issuer = scope.ServiceProvider.GetRequiredService<AccessTokenIssuer>();
            AppUser user = await users.FindByIdAsync(owner.AccountId!.Value.ToString()) ?? throw new AssertFailedException();
            IssuedDeviceSession session = await sessions.CreateConnectorAsync(
                user.Id, "Claude", "test-client", canWrite: true, TestContext.CancellationToken);
            connectorToken = await issuer.IssueAsync(user, session.SessionId, session.Kind, session.CanWrite);
        }

        var connector = new TestSession { AccessToken = connectorToken };
        await AssertStatusAsync(HttpStatusCode.Unauthorized, SendAsync(client, connector, HttpMethod.Get, FeedbackReviewPath));
        await AssertStatusAsync(HttpStatusCode.Unauthorized,
            SendAsync(client, connector, HttpMethod.Post, $"{FeedbackReviewPath}/{Guid.NewGuid()}/status", new SetFeedbackStatusRequest("adopted")));
    }

    private static async Task<T> ReadAsync<T>(Task<HttpResponseMessage> pending)
    {
        using HttpResponseMessage response = await pending;
        Assert.AreEqual(HttpStatusCode.OK, response.StatusCode, await response.Content.ReadAsStringAsync());
        return await response.Content.ReadFromJsonAsync<T>() ?? throw new InvalidOperationException("Empty response.");
    }

    private static async Task AssertCodeAsync(HttpStatusCode status, string code, Task<HttpResponseMessage> pending)
    {
        using HttpResponseMessage response = await pending;
        string json = await response.Content.ReadAsStringAsync();
        Assert.AreEqual(status, response.StatusCode, json);
        using JsonDocument problem = JsonDocument.Parse(json);
        Assert.AreEqual(code, problem.RootElement.GetProperty("code").GetString());
    }
}
