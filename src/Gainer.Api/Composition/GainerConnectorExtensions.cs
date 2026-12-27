using System.Diagnostics;
using System.Security.Claims;
using System.Threading.RateLimiting;
using Gainer.Api.Connectors;
using Gainer.Api.Mcp;
using Gainer.Api.Security;
using Gainer.Core.Usage;
using Microsoft.AspNetCore.RateLimiting;
using System.Text.Json;
using System.Text.Json.Serialization;
using ModelContextProtocol;
using ModelContextProtocol.Extensions.Skills;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Composition;

/// <summary>Registers the MCP endpoint and the OAuth pieces for connected assistants.</summary>
public static class GainerConnectorExtensions
{
    /// <summary>
    /// Tool results with enum names instead of numbers, so assistants read them without a key. Empty values are sent as
    /// <c>null</c> instead of being left out: the output schema lists every property as required, and clients that
    /// validate structured results (claude.ai) reject a result with a missing property.
    /// </summary>
    private static readonly JsonSerializerOptions ToolJson = new(McpJsonUtilities.DefaultOptions)
    {
        Converters = { new JsonStringEnumConverter() },
        DefaultIgnoreCondition = JsonIgnoreCondition.Never,
    };

    /// <summary>Rate limit of the MCP endpoint, per account.</summary>
    public const string McpRateLimitPolicy = "mcp";

    /// <summary>
    /// Rate limit of the OAuth token endpoint. Assistants call it from a few shared egress
    /// addresses for all their users, so the per-address window is wider than for app logins.
    /// </summary>
    public const string ConnectorTokenRateLimitPolicy = "connector-token";

    /// <summary>Adds OAuth helpers and the MCP server with its read tools and, for connections allowed to write, its write tools.</summary>
    public static IServiceCollection AddGainerConnectors(this IServiceCollection services)
    {
        services.AddOptions<ConnectorOptions>().BindConfiguration(ConnectorOptions.SectionName);
        services.AddMemoryCache();
        services.AddSingleton<ConnectorEndpoints>();
        services.AddSingleton<ConnectorClientRegistry>();
        services.AddSingleton<ConnectorAuthorizationRequests>();
        services.AddSingleton<ConnectorAuthorizationCodes>();
        services.AddSingleton<ConnectorConfirmations>();
        services.AddSingleton<ConnectorWriteDeduplicator>();
        services.AddScoped<FoodSources>();
        services.AddScoped<CalculatedTargetPlanner>();
        services.AddScoped<WorkoutEnergy>();
        services.AddScoped<RecalculationHintReader>();
        services.AddScoped<BodyGoalProgressReader>();
        // Stateless: every tool call runs in the HTTP request that carries its own connector token,
        // never in the context of an earlier request.
        IMcpServerBuilder mcp = services
            .AddMcpServer(options =>
            {
                options.ServerInfo = new Implementation { Name = "gainer", Version = "1.0.0" };
                options.ServerInstructions = GainerMcpGuidance.Instructions;
            })
            .WithHttpTransport(options => options.Stateless = true);
#pragma warning disable MCPEXP005 // The Skills extension (SEP-2640) is final but still experimental in the SDK.
        mcp.WithSkillsFromSubdirectories(GainerMcpGuidance.SkillsDirectory);
#pragma warning restore MCPEXP005
        mcp
            .WithTools<GainerMcpTools>(ToolJson)
            .WithTools<GainerTrainingTools>(ToolJson)
            .WithTools<GainerStatisticsTools>(ToolJson)
            .WithTools<GainerAnalysisTools>(ToolJson)
            .WithTools<GainerExerciseTools>(ToolJson)
            .WithTools<GainerScheduleTools>(ToolJson)
            .WithTools<GainerTrainingRestTools>(ToolJson)
            .WithTools<GainerCardioTools>(ToolJson)
            .WithTools<GainerCardioTemplateTools>(ToolJson)
            .WithTools<GainerBodyTools>(ToolJson)
            .WithTools<GainerRecoveryTools>(ToolJson)
            .WithTools<GainerBodyMeasurementTools>(ToolJson)
            .WithTools<GainerNutritionTools>(ToolJson)
            .WithTools<GainerCaffeineTools>(ToolJson)
            .WithTools<GainerAccountTools>(ToolJson)
            .WithTools<GainerFoodTools>(ToolJson)
            .WithTools<GainerNutritionWriteTools>(ToolJson)
            .WithTools<GainerNutritionLibraryWriteTools>(ToolJson)
            .WithTools<GainerSavedFoodWriteTools>(ToolJson)
            .WithTools<GainerBodyWriteTools>(ToolJson)
            .WithTools<GainerBodyMeasurementWriteTools>(ToolJson)
            .WithTools<GainerStravaWriteTools>(ToolJson)
            .WithTools<GainerTrainingPlanWriteTools>(ToolJson)
            .WithTools<GainerScheduleWriteTools>(ToolJson)
            .WithTools<GainerScheduleBreakTools>(ToolJson)
            .WithTools<GainerTrainingRestWriteTools>(ToolJson)
            .WithTools<GainerWorkoutWriteTools>(ToolJson)
            .WithTools<GainerCardioWriteTools>(ToolJson)
            .WithTools<GainerCardioLogTools>(ToolJson)
            .WithTools<GainerCardioTemplateWriteTools>(ToolJson)
            .WithTools<GainerExerciseWriteTools>(ToolJson)
            .WithTools<GainerMemoryTools>(ToolJson)
            .WithTools<GainerFeedbackTools>(ToolJson)
            .WithTools<GainerShareTools>(ToolJson)
            .WithRequestFilters(filters =>
            {
                // Tokens without the owner's write permission neither see nor call tools that write, except feedback.
                filters.AddListToolsFilter(next => async (context, cancellationToken) =>
                {
                    ListToolsResult result = await next(context, cancellationToken);
                    if (context.User is not { } user || !ConnectorAuthorization.CanWrite(user))
                    {
                        result.Tools = result.Tools.Where(AllowedWithoutWritePermission).ToList();
                    }

                    return result;
                });
                // First, so it also counts calls the next filter refuses.
                filters.AddCallToolFilter(next => (context, cancellationToken) => CountAsync(next, context, cancellationToken));
                filters.AddCallToolFilter(next => async (context, cancellationToken) =>
                    context.MatchedPrimitive is McpServerTool tool && !AllowedWithoutWritePermission(tool.ProtocolTool) &&
                    (context.User is not { } user || !ConnectorAuthorization.CanWrite(user))
                        ? new CallToolResult
                        {
                            IsError = true,
                            Content =
                            [
                                new TextContentBlock
                                {
                                    Text = "This connection may only read. To log or change data, the user reconnects " +
                                        "Gainer and ticks the permission to write on the consent page.",
                                },
                            ],
                        }
                        : await next(context, cancellationToken));
            });
        return services;
    }

    /// <summary>
    /// Counts the call by tool, without the account. A call that asks the user first is counted when the client repeats
    /// it with the answer. Logs an unexpected failure of a registered tool; a refusal (<see cref="McpException"/>) can
    /// name values of the user and only goes to the client.
    /// </summary>
    private static async ValueTask<CallToolResult> CountAsync(
        McpRequestHandler<CallToolRequestParams, CallToolResult> next,
        RequestContext<CallToolRequestParams> context,
        CancellationToken cancellationToken)
    {
        long startedAt = Stopwatch.GetTimestamp();
        string? outcome = UsageCounters.Error;
        try
        {
            CallToolResult result = await next(context, cancellationToken);
            if (result.IsError != true) outcome = UsageCounters.Ok;
            return result;
        }
        catch (Exception exception) when (exception is InputRequiredException or OperationCanceledException)
        {
            outcome = null;
            throw;
        }
        catch (Exception exception) when (exception is not McpException && context.MatchedPrimitive is McpServerTool)
        {
            context.Services!.GetRequiredService<ILoggerFactory>()
                .CreateLogger(typeof(GainerConnectorExtensions))
                .ToolFailed(((McpServerTool)context.MatchedPrimitive).ProtocolTool.Name, exception);
            throw;
        }
        finally
        {
            if (outcome is not null)
            {
                string name = context.MatchedPrimitive is McpServerTool tool ? tool.ProtocolTool.Name : UsageCounters.UnknownName;
                context.Services!.GetRequiredService<UsageCounters>()
                    .Add(UsageCounters.AssistantArea, name, outcome, Stopwatch.GetElapsedTime(startedAt));
            }
        }
    }

    /// <summary>
    /// Tools that write but that every connection may see and call: feedback is a message to the operators, not a
    /// change of the user's data, and it is always confirmed.
    /// </summary>
    private static readonly HashSet<string> WithoutWritePermission = new(StringComparer.Ordinal)
    {
        GainerFeedbackTools.SubmitFeedbackTool,
    };

    private static bool AllowedWithoutWritePermission(Tool tool) =>
        tool.Annotations?.ReadOnlyHint == true || WithoutWritePermission.Contains(tool.Name);

    /// <summary>Limits MCP calls per account and token exchanges per address.</summary>
    public static void AddMcpRateLimit(RateLimiterOptions options)
    {
        options.AddPolicy(ConnectorTokenRateLimitPolicy, context => RateLimitPartition.GetFixedWindowLimiter(
            $"{ConnectorTokenRateLimitPolicy}:{context.Connection.RemoteIpAddress?.ToString() ?? "unknown"}",
            _ => new FixedWindowRateLimiterOptions
            {
                PermitLimit = 600,
                Window = TimeSpan.FromMinutes(1),
                QueueLimit = 0,
                AutoReplenishment = true,
            }));
        options.AddPolicy(McpRateLimitPolicy, context => RateLimitPartition.GetFixedWindowLimiter(
            $"{McpRateLimitPolicy}:{context.User.FindFirstValue(ClaimTypes.NameIdentifier) ?? context.Connection.RemoteIpAddress?.ToString() ?? "unknown"}",
            _ => new FixedWindowRateLimiterOptions
            {
                PermitLimit = 120,
                Window = TimeSpan.FromMinutes(1),
                QueueLimit = 0,
                AutoReplenishment = true,
            }));
    }

    /// <summary>Maps the MCP endpoint; only connector tokens reach it.</summary>
    public static void MapGainerMcp(this WebApplication app) =>
        app.MapMcp(ConnectorEndpoints.McpPath)
            .RequireAuthorization(ConnectorAuthorization.PolicyName)
            .RequireRateLimiting(McpRateLimitPolicy);

    /// <summary>
    /// Points a rejected MCP client to the protected-resource metadata (RFC 9728), so it can start
    /// the OAuth flow, and marks app tokens as lacking the connector scope.
    /// </summary>
    public static IApplicationBuilder UseMcpChallenge(this IApplicationBuilder app) =>
        app.Use(async (context, next) =>
        {
            if (context.Request.Path.StartsWithSegments(ConnectorEndpoints.McpPath))
            {
                ConnectorEndpoints endpoints = context.RequestServices.GetRequiredService<ConnectorEndpoints>();
                context.Response.OnStarting(() =>
                {
                    string scope = ConnectorAuthorization.SupportedScopes;
                    string metadata = endpoints.ResourceMetadata;
                    switch (context.Response.StatusCode)
                    {
                        case StatusCodes.Status401Unauthorized:
                            context.Response.Headers.WWWAuthenticate =
                                $"Bearer resource_metadata=\"{metadata}\", scope=\"{scope}\"";
                            break;
                        // Missing health-data consent is no scope problem; a new authorization would not help.
                        case StatusCodes.Status403Forbidden
                            when !context.Items.ContainsKey(HealthConsentEndpointRules.RefusedItem):
                            context.Response.Headers.WWWAuthenticate =
                                $"Bearer error=\"insufficient_scope\", scope=\"{scope}\", resource_metadata=\"{metadata}\"";
                            break;
                    }

                    return Task.CompletedTask;
                });
            }

            await next(context);
        });
}

internal static partial class GainerConnectorLog
{
    /// <summary>The tool is the registered one, never the name a client sent.</summary>
    [LoggerMessage(EventId = 3203, Level = LogLevel.Error, Message = "MCP tool {Tool} failed")]
    public static partial void ToolFailed(this ILogger logger, string tool, Exception exception);
}
