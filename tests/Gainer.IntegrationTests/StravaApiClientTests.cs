using System.Net;
using System.Text;
using Gainer.Core.Integrations;
using Gainer.Infrastructure.Integrations;
using Microsoft.Extensions.Options;

namespace Gainer.IntegrationTests;

[TestClass]
public sealed class StravaApiClientTests
{
    [TestMethod]
    public async Task CodeExchangeSendsClientCredentialsAndReadsAthlete()
    {
        var handler = new RecordingHandler(_ => Json(HttpStatusCode.OK,
            """{"access_token":"a","refresh_token":"r","expires_at":1893456000,"athlete":{"id":7,"firstname":"Nic","lastname":"M"}}"""));
        StravaApiClient client = Client(handler);

        StravaTokens tokens = await client.ExchangeCodeAsync("the-code", TestContext.CancellationToken);

        Assert.AreEqual("a", tokens.AccessToken);
        Assert.AreEqual("r", tokens.RefreshToken);
        Assert.AreEqual(7, tokens.AthleteId);
        Assert.AreEqual("Nic M", tokens.AthleteName);
        Assert.AreEqual(new DateTime(2030, 1, 1, 0, 0, 0, DateTimeKind.Utc), tokens.ExpiresAtUtc);
        Assert.AreEqual("https://strava.test/oauth/token", handler.Requests[0].Uri);
        Assert.Contains("grant_type=authorization_code", handler.Requests[0].Body);
        Assert.Contains("client_id=123", handler.Requests[0].Body);
        Assert.Contains("client_secret=secret", handler.Requests[0].Body);
        Assert.Contains("code=the-code", handler.Requests[0].Body);
    }

    [TestMethod]
    public async Task RefreshWithoutAthleteAndRejectedRefreshAreDistinguished()
    {
        StravaTokens refreshed = await Client(new RecordingHandler(_ => Json(HttpStatusCode.OK,
            """{"access_token":"a2","refresh_token":"r2","expires_at":1893456000}"""))).RefreshAsync("r", TestContext.CancellationToken);
        Assert.AreEqual("a2", refreshed.AccessToken);
        Assert.IsNull(refreshed.AthleteId);

        StravaApiException rejected = await Assert.ThrowsExactlyAsync<StravaApiException>(() =>
            Client(new RecordingHandler(_ => Json(HttpStatusCode.BadRequest, "{}"))).RefreshAsync("r", TestContext.CancellationToken));
        Assert.AreEqual(StravaFailure.Unauthorized, rejected.Failure);

        StravaApiException incomplete = await Assert.ThrowsExactlyAsync<StravaApiException>(() =>
            Client(new RecordingHandler(_ => Json(HttpStatusCode.OK, """{"access_token":"","refresh_token":"","expires_at":0}""")))
                .RefreshAsync("r", TestContext.CancellationToken));
        Assert.AreEqual(StravaFailure.Transient, incomplete.Failure);
    }

    [TestMethod]
    [DataRow("""{"access_token":"a","refresh_token":"r","expires_at":"soon"}""")]
    [DataRow("""{"access_token":1,"refresh_token":"r","expires_at":1893456000}""")]
    [DataRow("""{"access_token":"a","refresh_token":"r","expires_at":99999999999999}""")]
    [DataRow("""{"access_token":"a","refresh_token":"r"}""")]
    [DataRow("""{"access_token":"a","refresh_token":"r","expires_at":0}""")]
    [DataRow("""[1,2]""")]
    [DataRow("""not json""")]
    public async Task TokenResponsesWithUnexpectedStructureFailAsStravaErrors(string body)
    {
        StravaApiException error = await Assert.ThrowsExactlyAsync<StravaApiException>(() =>
            Client(new RecordingHandler(_ => Json(HttpStatusCode.OK, body))).RefreshAsync("r", TestContext.CancellationToken));
        Assert.AreEqual(StravaFailure.Transient, error.Failure);
    }

    [TestMethod]
    public async Task UploadStatusWithAnUnsupportedMediaTypeFailsAsStravaError()
    {
        var handler = new RecordingHandler(_ => new HttpResponseMessage(HttpStatusCode.OK)
        {
            Content = new StringContent("<html/>", Encoding.UTF8, "text/html"),
        });

        StravaApiException error = await Assert.ThrowsExactlyAsync<StravaApiException>(() =>
            Client(handler).GetUploadAsync("token", 9, TestContext.CancellationToken));
        Assert.AreEqual(StravaFailure.Transient, error.Failure);
    }

    [TestMethod]
    public async Task UploadSendsMultipartTcxAndReadsTheUpload()
    {
        var handler = new RecordingHandler(_ => Json(HttpStatusCode.Created, """{"id":55,"error":null,"activity_id":null}"""));
        StravaUpload upload = new("gainer-cardio-x", "Ride", "Notes", Trainer: true, Encoding.UTF8.GetBytes("<tcx/>"), null);

        StravaUploadState state = await Client(handler).UploadAsync("token", upload, TestContext.CancellationToken);

        Assert.AreEqual(55, state.UploadId);
        Assert.IsTrue(state.IsProcessing);
        RecordedRequest request = handler.Requests.Single();
        Assert.AreEqual("https://strava.test/api/v3/uploads", request.Uri);
        Assert.AreEqual("Bearer token", request.Authorization);
        foreach (string part in new[] { "name=data_type", "tcx", "name=external_id", "gainer-cardio-x", "name=trainer", "name=description", "<tcx/>" })
        {
            Assert.Contains(part, request.Body);
        }
    }

    [TestMethod]
    public async Task UploadRejectedAsDuplicateReturnsTheExistingActivity()
    {
        var handler = new RecordingHandler(_ => Json(HttpStatusCode.BadRequest,
            """{"id":56,"error":"gainer-cardio-x.tcx duplicate of activity 4242","activity_id":null}"""));
        StravaUpload upload = new("gainer-cardio-x", "Ride", null, Trainer: false, [1], null);

        StravaUploadState state = await Client(handler).UploadAsync("token", upload, TestContext.CancellationToken);

        Assert.AreEqual(4242, state.DuplicateOfActivityId);
        Assert.IsFalse(state.IsProcessing);
    }

    [TestMethod]
    public async Task ManualActivityIsPostedAsFormAndReturnsItsId()
    {
        var handler = new RecordingHandler(_ => Json(HttpStatusCode.Created, """{"id":7001,"name":"Laufen"}"""));
        var activity = new StravaManualActivity("Laufen", "Run", "2026-12-09T18:00:00", 1800, "Locker\nØ 140 bpm", 5000.000m, Trainer: true);

        long id = await Client(handler).CreateActivityAsync("token", activity, TestContext.CancellationToken);

        Assert.AreEqual(7001, id);
        RecordedRequest request = handler.Requests.Single();
        Assert.AreEqual("POST https://strava.test/api/v3/activities", $"{request.Method} {request.Uri}");
        Assert.AreEqual("Bearer token", request.Authorization);
        Dictionary<string, string> form = request.Body.Split('&')
            .Select(pair => pair.Split('='))
            .ToDictionary(pair => Uri.UnescapeDataString(pair[0]), pair => Uri.UnescapeDataString(pair[1].Replace('+', ' ')));
        Assert.AreEqual("Laufen", form["name"]);
        Assert.AreEqual("Run", form["sport_type"]);
        Assert.AreEqual("2026-12-09T18:00:00", form["start_date_local"]);
        Assert.AreEqual("1800", form["elapsed_time"]);
        Assert.AreEqual("Locker\nØ 140 bpm", form["description"]);
        Assert.AreEqual("5000", form["distance"]);
        Assert.AreEqual("1", form["trainer"]);
    }

    [TestMethod]
    public async Task ManualActivityWithoutOptionalFieldsOrReadableIdIsNotRetried()
    {
        var handler = new RecordingHandler(_ => Json(HttpStatusCode.Created, "{}"));
        var activity = new StravaManualActivity("Gehen", "Walk", "2026-12-09T18:00:00", 600, null, null, Trainer: false);

        StravaApiException error = await Assert.ThrowsExactlyAsync<StravaApiException>(() =>
            Client(handler).CreateActivityAsync("token", activity, TestContext.CancellationToken));

        // Strava created the activity; a retry would create a second one. Without a status code the worker treats it
        // as unconfirmed, never as a refusal.
        Assert.AreEqual((StravaFailure.Rejected, (int?)null), (error.Failure, error.StatusCode));
        Assert.AreEqual("name=Gehen&sport_type=Walk&start_date_local=2026-12-09T18%3A00%3A00&elapsed_time=600", handler.Requests.Single().Body);

        StravaApiException rejected = await Assert.ThrowsExactlyAsync<StravaApiException>(() =>
            Client(new RecordingHandler(_ => Json(HttpStatusCode.BadRequest, "{}")))
                .CreateActivityAsync("token", activity, TestContext.CancellationToken));
        Assert.AreEqual((StravaFailure.Rejected, (int?)400), (rejected.Failure, rejected.StatusCode));

        // A gateway error keeps its status but stays transient, so the worker ends it unconfirmed too.
        StravaApiException gateway = await Assert.ThrowsExactlyAsync<StravaApiException>(() =>
            Client(new RecordingHandler(_ => Json(HttpStatusCode.BadGateway, "{}")))
                .CreateActivityAsync("token", activity, TestContext.CancellationToken));
        Assert.AreEqual((StravaFailure.Transient, (int?)502), (gateway.Failure, gateway.StatusCode));
    }

    [TestMethod]
    public async Task PollingSportTypeAndDeauthorizationUseTheirEndpoints()
    {
        var handler = new RecordingHandler(request => request.RequestUri!.AbsolutePath.EndsWith("/uploads/9", StringComparison.Ordinal)
            ? Json(HttpStatusCode.OK, """{"id":9,"error":null,"activity_id":77}""")
            : Json(HttpStatusCode.OK, "{}"));
        StravaApiClient client = Client(handler);

        StravaUploadState state = await client.GetUploadAsync("token", 9, TestContext.CancellationToken);
        await client.SetSportTypeAsync("token", 77, "WeightTraining", TestContext.CancellationToken);
        await client.DeauthorizeAsync("token", TestContext.CancellationToken);

        Assert.AreEqual(77, state.ActivityId);
        Assert.AreEqual("PUT https://strava.test/api/v3/activities/77", $"{handler.Requests[1].Method} {handler.Requests[1].Uri}");
        Assert.Contains("\"sport_type\":\"WeightTraining\"", handler.Requests[1].Body);
        Assert.AreEqual("https://strava.test/oauth/deauthorize", handler.Requests[2].Uri);
    }

    [TestMethod]
    [DataRow(HttpStatusCode.Unauthorized, StravaFailure.Unauthorized)]
    [DataRow(HttpStatusCode.Forbidden, StravaFailure.Rejected)]
    [DataRow(HttpStatusCode.TooManyRequests, StravaFailure.RateLimited)]
    [DataRow(HttpStatusCode.ServiceUnavailable, StravaFailure.Transient)]
    [DataRow(HttpStatusCode.NotFound, StravaFailure.Rejected)]
    public async Task StatusCodesMapToFailures(HttpStatusCode status, StravaFailure expected)
    {
        StravaApiException exception = await Assert.ThrowsExactlyAsync<StravaApiException>(() =>
            Client(new RecordingHandler(_ => Json(status, "{}"))).GetUploadAsync("token", 1, TestContext.CancellationToken));
        Assert.AreEqual(expected, exception.Failure);
        Assert.AreEqual((int)status, exception.StatusCode);
    }

    [TestMethod]
    public async Task NetworkErrorsAndUnreadableBodiesAreTransient()
    {
        StravaApiException network = await Assert.ThrowsExactlyAsync<StravaApiException>(() =>
            Client(new RecordingHandler(_ => throw new HttpRequestException("down"))).GetUploadAsync("token", 1, TestContext.CancellationToken));
        Assert.AreEqual(StravaFailure.Transient, network.Failure);

        StravaApiException unreadable = await Assert.ThrowsExactlyAsync<StravaApiException>(() =>
            Client(new RecordingHandler(_ => Json(HttpStatusCode.OK, "not json"))).GetUploadAsync("token", 1, TestContext.CancellationToken));
        Assert.AreEqual(StravaFailure.Transient, unreadable.Failure);
    }

    [TestMethod]
    public void OptionsReadTheSecretFileAndDuplicateParserIgnoresOtherErrors()
    {
        string path = Path.GetTempFileName();
        try
        {
            File.WriteAllText(path, " from-file \n");
            var options = new StravaOptions { ClientId = "1", ClientSecretFile = path };
            Assert.IsTrue(options.IsConfigured);
            Assert.AreEqual("from-file", options.ResolveClientSecret());
            File.WriteAllText(path, string.Empty);
            Assert.IsFalse(options.IsConfigured);
            Assert.IsFalse(new StravaOptions { ClientId = "1", ClientSecretFile = path + ".missing" }.IsConfigured);
        }
        finally
        {
            File.Delete(path);
        }
        Assert.IsNull(StravaApiClient.ParseDuplicateActivityId("Improperly formatted data."));
        Assert.IsNull(StravaApiClient.ParseDuplicateActivityId(null));
    }

    private static StravaApiClient Client(RecordingHandler handler) => new(
        new HttpClient(handler),
        Options.Create(new StravaOptions
        {
            ClientId = "123",
            ClientSecret = "secret",
            OAuthBaseUrl = "https://strava.test/",
            ApiBaseUrl = "https://strava.test/api/v3/",
        }));

    private static HttpResponseMessage Json(HttpStatusCode status, string body) => new(status)
    {
        Content = new StringContent(body, Encoding.UTF8, "application/json"),
    };

    private sealed record RecordedRequest(string Method, string Uri, string? Authorization, string Body);

    private sealed class RecordingHandler(Func<HttpRequestMessage, HttpResponseMessage> respond) : HttpMessageHandler
    {
        public List<RecordedRequest> Requests { get; } = [];

        protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            string body = request.Content is null ? string.Empty : await request.Content.ReadAsStringAsync(cancellationToken);
            Requests.Add(new RecordedRequest(
                request.Method.Method,
                request.RequestUri!.AbsoluteUri,
                request.Headers.Authorization?.ToString(),
                body));
            return respond(request);
        }
    }

    public TestContext TestContext { get; set; } = null!;
}
