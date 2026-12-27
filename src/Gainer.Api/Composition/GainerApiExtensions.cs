using Gainer.Api.Errors;
using Gainer.Api.Middleware;
using Gainer.Api.Controllers;
using Gainer.Api.Operations;
using Gainer.Api.Security;
using Gainer.Api.Sharing;
using Gainer.Core.Security;
using Gainer.Core.Usage;
using Gainer.Infrastructure.Integrations;
using Gainer.Infrastructure.Feedback;
using Gainer.Infrastructure.Sharing;
using Gainer.Infrastructure.Usage;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Http.Features;
using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.DependencyInjection.Extensions;
using System.Threading.RateLimiting;
using System.Security.Claims;

namespace Gainer.Api.Composition;

/// <summary>Registers and maps the versioned Gainer HTTP API.</summary>
public static class GainerApiExtensions
{
    private const string ReadinessPath = "/health/ready";

    private static readonly string[] TrustedProxyNetworks =
        ["127.0.0.0/8", "::1/128", "10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "fc00::/7"];

    /// <summary>Adds the API composition-root services.</summary>
    public static WebApplicationBuilder AddGainerApi(this WebApplicationBuilder builder)
    {
        // The hosting diagnostics open a log scope with RequestPath for every request, and its
        // "Request starting" and "Request finished" messages carry path and query. Paths hold barcodes
        // and dates that belong to the user. CorrelationIdMiddleware logs the route template instead,
        // so this category is switched off rather than rewritten.
        builder.Logging.AddFilter("Microsoft.AspNetCore.Hosting.Diagnostics", LogLevel.None);
        // The MCP server of the SDK logs names, addresses and methods exactly as a client sent them.
        // GainerConnectorExtensions logs unexpected failures of registered tools instead.
        builder.Logging.AddFilter("ModelContextProtocol.Server.McpServer", LogLevel.None);
        builder.WebHost.ConfigureKestrel(options =>
            options.Limits.MaxRequestBodySize = ApiConstants.MaximumRequestBodyBytes);
        builder.Services.Configure<FormOptions>(options =>
            options.MultipartBodyLengthLimit = ApiConstants.MaximumRequestBodyBytes);
        builder.Services.Configure<ForwardedHeadersOptions>(options =>
        {
            options.ForwardedHeaders = ForwardedHeaders.XForwardedFor |
                ForwardedHeaders.XForwardedHost |
                ForwardedHeaders.XForwardedProto;
            options.ForwardLimit = 2;
            // Only the private Compose networks and loopback may forward. The first public
            // address in X-Forwarded-For is the client that host Caddy saw.
            options.KnownIPNetworks.Clear();
            options.KnownProxies.Clear();
            foreach (string network in TrustedProxyNetworks)
            {
                options.KnownIPNetworks.Add(System.Net.IPNetwork.Parse(network));
            }
            options.AllowedHosts.Add("gainer.markfort.xyz");
        });
        builder.Services.AddExceptionHandler<UnexpectedExceptionHandler>();
        builder.Services.AddProblemDetails(options =>
            options.CustomizeProblemDetails = ProblemDetailsConfiguration.Customize);
        builder.Services.AddOpenApi("v1", options => options.AddGainerTransformers());
        builder.Services.AddHttpContextAccessor();
        builder.Services.AddRateLimiter(options =>
        {
            options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
            // Share pages are HTML for anyone with the link: the fixed 429 page instead of ProblemDetails.
            options.OnRejected = (context, cancellationToken) => SharePageResponses.IsSharePath(context.HttpContext)
                ? SharePageResponses.WriteTooManyAsync(context.HttpContext, cancellationToken)
                : ValueTask.CompletedTask;
            options.GlobalLimiter = PartitionedRateLimiter.Create<HttpContext, string>(context =>
                context.Request.Path.StartsWithSegments(ReadinessPath)
                    ? PerClientWindow(context, "readiness", permitLimit: 30)
                    : RateLimitPartition.GetNoLimiter(string.Empty));
            options.AddPolicy(
                ApiConstants.AuthenticationRateLimitPolicy,
                context => PerClientWindow(context, ApiConstants.AuthenticationRateLimitPolicy, permitLimit: 30));
            options.AddPolicy(
                ApiConstants.SystemStatusRateLimitPolicy,
                context => PerClientWindow(context, ApiConstants.SystemStatusRateLimitPolicy, permitLimit: 60));
            options.AddPolicy(
                ApiConstants.InvitationAcceptRateLimitPolicy,
                context => PerClientWindow(context, ApiConstants.InvitationAcceptRateLimitPolicy, permitLimit: 30));
            options.AddPolicy(ApiConstants.AccountExportRateLimitPolicy, context => RateLimitPartition.GetFixedWindowLimiter(
                $"{ApiConstants.AccountExportRateLimitPolicy}:{context.User.FindFirstValue(ClaimTypes.NameIdentifier) ?? context.Connection.RemoteIpAddress?.ToString() ?? "unknown"}",
                _ => new FixedWindowRateLimiterOptions
                {
                    PermitLimit = 5,
                    Window = TimeSpan.FromMinutes(15),
                    QueueLimit = 0,
                    AutoReplenishment = true,
                }));
            options.AddPolicy(
                ApiConstants.SharePageRateLimitPolicy,
                context => PerClientWindow(context, ApiConstants.SharePageRateLimitPolicy, Gainer.Core.Sharing.ShareLinkRules.PagePermitsPerMinute));
            options.AddPolicy(ApiConstants.ShareLinkCreateRateLimitPolicy, context => RateLimitPartition.GetFixedWindowLimiter(
                $"{ApiConstants.ShareLinkCreateRateLimitPolicy}:{context.User.FindFirstValue(ClaimTypes.NameIdentifier) ?? context.Connection.RemoteIpAddress?.ToString() ?? "unknown"}",
                _ => new FixedWindowRateLimiterOptions
                {
                    PermitLimit = Gainer.Core.Sharing.ShareLinkRules.CreatePermitsPerHour,
                    Window = TimeSpan.FromHours(1),
                    QueueLimit = 0,
                    AutoReplenishment = true,
                }));
            options.AddPolicy(
                ApiConstants.TokenRefreshRateLimitPolicy,
                context => PerClientWindow(context, ApiConstants.TokenRefreshRateLimitPolicy, permitLimit: 60));
            GainerConnectorExtensions.AddMcpRateLimit(options);
        });
        builder.Services.AddGainerConnectors();
        builder.Services.AddScoped<IUserContext, HttpUserContext>();
        // Also registered by the persistence module; the API needs them for the user context and the worker.
        builder.Services.TryAddScoped<BackgroundUserScope>();
        builder.Services.AddScoped<ExerciseMuscleCorrectionRunner>();
        builder.Services.TryAddSingleton<StravaExportSignal>();
        builder.Services.AddOptions<StravaOptions>();
        builder.Services.TryAddSingleton<UsageCounters>();
        // Hosted services stop in reverse order: registered first, it reports what the export worker still counted.
        builder.Services.AddHostedService<UsageReportWorker>();
        builder.Services.AddHostedService<StravaExportWorker>();
        builder.Services.AddHostedService<AccountSignalCleanupWorker>();
        builder.Services.AddHostedService<FeedbackCleanupWorker>();
        builder.Services.AddHostedService<ShareLinkCleanupWorker>();
        builder.Services.AddSingleton<ShareLinkCreateLimiter>();
        // The day part of a snapshot reads through the assistant's tools; the MCP server creates them per call.
        builder.Services.TryAddScoped<Gainer.Api.Mcp.GainerNutritionTools>();
        builder.Services.TryAddScoped<Gainer.Api.Mcp.GainerCaffeineTools>();
        builder.Services.TryAddScoped<Gainer.Api.Mcp.GainerBodyTools>();
        builder.Services.TryAddScoped<Gainer.Api.Mcp.GainerCardioTools>();
        builder.Services.AddScoped<ShareDaySources>();
        builder.Services.AddScoped<SharePeriodSources>();
        builder.Services.AddScoped<ShareCardioSource>();
        builder.Services.AddScoped<ShareSnapshotBuilder>();
        builder.Services.AddScoped<ShareLinkService>();
        builder.Services.TryAddSingleton(TimeProvider.System);
        builder.Services
            .AddControllers()
            .AddApplicationPart(typeof(SystemController).Assembly)
            .ConfigureApiBehaviorOptions(ConfigureApiBehavior);

        return builder;
    }

    /// <summary>Maps middleware and controllers for the versioned API.</summary>
    public static WebApplication MapGainerApi(this WebApplication app)
    {
        // The API is reachable only from the private Compose network. The two trusted hops are
        // the loopback-bound Gainer edge and the VPS host Caddy that owns public HTTPS; the edge
        // keeps the client address host Caddy appended (trusted_proxies in deploy/Caddyfile).
        app.UseForwardedHeaders();
        app.UseMiddleware<CorrelationIdMiddleware>();
        app.UseExceptionHandler();
        // Before authentication, the rate limiter and authorization: they end the request with a bare
        // 401, 403 or 429, and only status code pages wrap them into ProblemDetails with a stable code.
        app.UseStatusCodePages(async statusCodeContext =>
        {
            HttpContext httpContext = statusCodeContext.HttpContext;
            await Results.Problem(
                    statusCode: httpContext.Response.StatusCode,
                    title: ProblemDetailsConfiguration.GetTitle(httpContext.Response.StatusCode))
                .ExecuteAsync(httpContext);
        });
        app.UseMcpChallenge();
        app.UseMiddleware<RequestSizeLimitMiddleware>();
        app.UseAuthentication();
        app.UseMiddleware<DeviceSessionValidationMiddleware>();
        app.UseRateLimiter();
        app.UseAuthorization();
        app.UseMiddleware<HealthConsentEnforcementMiddleware>();
        app.MapControllers();
        app.MapGainerMcp();

        return app;
    }

    private static RateLimitPartition<string> PerClientWindow(HttpContext context, string scope, int permitLimit) =>
        RateLimitPartition.GetFixedWindowLimiter(
            $"{scope}:{context.Connection.RemoteIpAddress?.ToString() ?? "unknown"}",
            _ => new FixedWindowRateLimiterOptions
            {
                PermitLimit = permitLimit,
                Window = TimeSpan.FromMinutes(1),
                QueueLimit = 0,
                AutoReplenishment = true,
            });

    private static void ConfigureApiBehavior(ApiBehaviorOptions options)
    {
        options.InvalidModelStateResponseFactory = context =>
        {
            ValidationProblemDetails problemDetails = new(context.ModelState)
            {
                Status = StatusCodes.Status400BadRequest,
                Title = ProblemDetailsConfiguration.GetTitle(StatusCodes.Status400BadRequest),
                Type = ProblemDetailsConfiguration.GetTypeUri(StatusCodes.Status400BadRequest),
            };
            ProblemDetailsConfiguration.AddStableExtensions(context.HttpContext, problemDetails);

            return new BadRequestObjectResult(problemDetails)
            {
                ContentTypes = { "application/problem+json" },
            };
        };
    }
}
