using System.Text.Json;
using Gainer.Core.BodyTracking;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Builder;
using ModelContextProtocol.Client;
using ModelContextProtocol.Protocol;
using static Gainer.IntegrationTests.ConnectorOAuthEndpointTests;

namespace Gainer.IntegrationTests;

/// <summary>
/// Structured tool results must match the output schema the tools advertise. Clients such as claude.ai validate them
/// and abort the call when a required field is missing or a value has a type the schema does not allow.
/// </summary>
public sealed partial class ConnectorFlowTests
{
    [TestMethod]
    public async Task ReadToolsMatchTheirOutputSchemaForAnAccountWithoutWeightOrTargetDate()
    {
        await using WebApplication app = await CreateApplicationAsync();
        Guid owner = await CreateUserAsync(app, "owner@example.test");
        Guid other = await CreateUserAsync(app, "other@example.test");
        // An active goal without a target date, and no check-in, so no weight at all.
        await SeedGoalWithoutTargetDateAsync(owner);
        // Plans and a rhythm, so today has a planned day whose optional fields (slot, archived plan) stay empty.
        await SeedStageFourAsync(owner, "Eigen");
        await SeedCheckInAsync(other, Today.AddDays(-1), 90m);
        // Apple Health activity without a check-in: list_check_ins returns a day without weight.
        await SeedActivityAsync(owner, Today.AddDays(-1), 6_000, null);
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        (_, OAuthTokens tokens) = await ConnectAsync(app, authenticator);

        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);
        IList<McpClientTool> tools = await mcp.ListToolsAsync(cancellationToken: TestContext.CancellationToken);
        var checkedTools = new List<string>();
        var needArguments = new List<string>();
        var errors = new List<string>();
        foreach (McpClientTool tool in tools)
        {
            if (tool.ProtocolTool.OutputSchema is not { } schema || HasRequiredArguments(tool.ProtocolTool.InputSchema))
            {
                continue;
            }

            CallToolResult result = await CallAsync(mcp, tool.Name, []);
            if (result.IsError ?? false)
            {
                // Tools that need one of several optional arguments, or data this account lacks (the calorie calculator needs
                // the personal data), have no result here; any other error fails below.
                needArguments.Add(tool.Name);
                continue;
            }

            Assert.IsNotNull(result.StructuredContent, tool.Name);
            using JsonDocument content = JsonDocument.Parse(result.StructuredContent.Value.GetRawText());
            OutputSchemaChecker.Check(schema, schema, content.RootElement, tool.Name, errors);
            checkedTools.Add(tool.Name);
        }

        Assert.IsEmpty(errors, string.Join("\n", errors));
        Assert.AreSequenceEqual(ToolsWithAlternativeArguments, needArguments.Order(StringComparer.Ordinal).ToArray());

        CollectionAssert.IsSubsetOf(ToolsWithEmptyFields, checkedTools);
    }

    private static readonly string[] ToolsWithEmptyFields =
        ["get_training_today", "get_body_goals", "get_overview", "get_nutrition_targets", "get_training_schedule"];

    private static readonly string[] ToolsWithAlternativeArguments = ["get_exercise_context", "preview_nutrition_targets"];

    private static bool HasRequiredArguments(JsonElement inputSchema) =>
        inputSchema.TryGetProperty("required", out JsonElement required) && required.GetArrayLength() > 0;

    private async Task SeedGoalWithoutTargetDateAsync(Guid userId)
    {
        await using AppDbContext context = PostgreSqlTestFixture.CreateContext(connectionString, userId);
        context.BodyGoals.Add(new BodyGoal
        {
            Id = Guid.NewGuid(),
            Kind = BodyGoalKind.Cut,
            StartWeightKg = 85m,
            TargetWeightKg = 80m,
            StartDate = Today.AddDays(-30),
            CreatedAtUtc = DateTime.UtcNow,
            Version = 1,
        });
        await context.SaveChangesAsync(TestContext.CancellationToken);
    }

    /// <summary>The part of JSON Schema the tool schemas use: type, properties, required, items, anyOf and local $ref.</summary>
    private static class OutputSchemaChecker
    {
        public static void Check(JsonElement root, JsonElement schema, JsonElement value, string path, List<string> errors)
        {
            schema = Resolve(root, schema);
            if (schema.ValueKind != JsonValueKind.Object)
            {
                return;
            }

            if (schema.TryGetProperty("anyOf", out JsonElement anyOf))
            {
                bool matched = anyOf.EnumerateArray().Any(option =>
                {
                    var optionErrors = new List<string>();
                    Check(root, option, value, path, optionErrors);
                    return optionErrors.Count == 0;
                });
                if (!matched)
                {
                    errors.Add($"{path}: no anyOf option matches {value.ValueKind}");
                }

                return;
            }

            if (schema.TryGetProperty("type", out JsonElement type) && !Allows(type, value))
            {
                errors.Add($"{path}: {value.ValueKind} is not allowed by type {type.GetRawText()}");
                return;
            }

            if (value.ValueKind == JsonValueKind.Object)
            {
                CheckObject(root, schema, value, path, errors);
            }
            else if (value.ValueKind == JsonValueKind.Array && schema.TryGetProperty("items", out JsonElement items))
            {
                int index = 0;
                foreach (JsonElement item in value.EnumerateArray())
                {
                    Check(root, items, item, $"{path}[{index++}]", errors);
                }
            }
        }

        private static void CheckObject(JsonElement root, JsonElement schema, JsonElement value, string path, List<string> errors)
        {
            if (schema.TryGetProperty("required", out JsonElement required))
            {
                foreach (string name in required.EnumerateArray().Select(item => item.GetString()!))
                {
                    if (!value.TryGetProperty(name, out _))
                    {
                        errors.Add($"{path}.{name}: required but missing");
                    }
                }
            }

            if (!schema.TryGetProperty("properties", out JsonElement properties))
            {
                return;
            }

            foreach (JsonProperty property in value.EnumerateObject())
            {
                if (properties.TryGetProperty(property.Name, out JsonElement propertySchema))
                {
                    Check(root, propertySchema, property.Value, $"{path}.{property.Name}", errors);
                }
            }
        }

        private static JsonElement Resolve(JsonElement root, JsonElement schema)
        {
            while (schema.ValueKind == JsonValueKind.Object && schema.TryGetProperty("$ref", out JsonElement reference))
            {
                JsonElement target = root;
                foreach (string segment in reference.GetString()!.TrimStart('#').Split('/', StringSplitOptions.RemoveEmptyEntries))
                {
                    string name = segment.Replace("~1", "/", StringComparison.Ordinal).Replace("~0", "~", StringComparison.Ordinal);
                    target = target.ValueKind == JsonValueKind.Array ? target[int.Parse(name, System.Globalization.CultureInfo.InvariantCulture)] : target.GetProperty(name);
                }

                schema = target;
            }

            return schema;
        }

        private static bool Allows(JsonElement type, JsonElement value)
        {
            IEnumerable<string> names = type.ValueKind == JsonValueKind.Array
                ? type.EnumerateArray().Select(item => item.GetString()!)
                : [type.GetString()!];
            return names.Any(name => name switch
            {
                "null" => value.ValueKind == JsonValueKind.Null,
                "object" => value.ValueKind == JsonValueKind.Object,
                "array" => value.ValueKind == JsonValueKind.Array,
                "string" => value.ValueKind == JsonValueKind.String,
                "boolean" => value.ValueKind is JsonValueKind.True or JsonValueKind.False,
                "number" => value.ValueKind == JsonValueKind.Number,
                "integer" => value.ValueKind == JsonValueKind.Number && value.TryGetInt64(out _),
                _ => true,
            });
        }
    }
}
