using System.Globalization;
using Gainer.Core.Mutations;
using Microsoft.AspNetCore.Builder;
using ModelContextProtocol.Client;

namespace Gainer.IntegrationTests;

/// <summary>
/// MCP parity (backend.instructions.md, "MCP-Connector"): every synchronised data type has write tools, one of the
/// listed exceptions or a known gap with its follow-up issue.
/// </summary>
public sealed partial class ConnectorFlowTests
{
    private const string GainerIssues = "https://github.com/PlaySkyHD/Gainer/issues/";

    /// <summary>Number of exceptions in the list of backend.instructions.md ("MCP-Connector").</summary>
    private const int ParityExceptionCount = 7;

    /// <summary>Parity per synchronised data type; a type missing here makes the parity test fail.</summary>
    private static readonly Dictionary<ResourceKind, Parity> ParityByKind = new()
    {
        [ResourceKind.BodyGoal] = Parity.WriteTools("set_body_goal"),
        [ResourceKind.DailyCheckIn] = Parity.WriteTools("save_check_in"),
        [ResourceKind.CustomExercise] = Parity.WriteTools("save_exercise", "archive_exercise", "merge_exercises"),
        [ResourceKind.TrainingPlan] = Parity.WriteTools("save_training_plan", "archive_training_plan", "reorder_training_plans"),
        [ResourceKind.Workout] = Parity.WriteTools("log_workout", "update_workout", "delete_workout"),
        [ResourceKind.NutritionDay] = Parity.WriteTools(
            "log_food", "update_nutrition_entry", "delete_nutrition_entry", "set_day_kind", "apply_day_template"),
        [ResourceKind.ReusableMeal] = Parity.WriteTools("save_saved_meal", "archive_saved_meal"),
        [ResourceKind.NutritionTargetSchedule] = Parity.WriteTools("set_nutrition_targets", "apply_calculated_nutrition_targets"),
        [ResourceKind.CardioSession] = Parity.WriteTools("update_cardio_session", "delete_cardio_session", "log_cardio_session"),
        [ResourceKind.TrainingSchedule] = Parity.WriteTools(
            "save_training_schedule", "reschedule_workout", "shift_training_schedule", "delete_training_schedule",
            "save_training_break", "delete_training_break"),
        [ResourceKind.NutritionDayTemplate] = Parity.WriteTools("save_day_template", "delete_day_template"),
        [ResourceKind.WaterIntakeDay] = Parity.WriteTools("log_water"),
        [ResourceKind.UserProfile] = Parity.WriteTools("set_profile"),
        [ResourceKind.DailyActivityDay] = Parity.ListedException(3, "Import aus Apple Health und Health-Freigaben"),
        [ResourceKind.DailyRecoveryDay] = Parity.ListedException(3, "Import aus Apple Health und Health-Freigaben"),
        [ResourceKind.BodyMeasurementDay] = Parity.WriteTools("save_body_measurements"),
        [ResourceKind.TrainingRestSettings] = Parity.WriteTools("set_training_rest_settings"),
        [ResourceKind.SavedFood] = Parity.WriteTools("save_saved_food", "archive_saved_food"),
        [ResourceKind.CardioTemplate] = Parity.WriteTools("save_cardio_template", "delete_cardio_template"),
    };

    private static readonly string[] ExpectedParityProblems =
    [
        "BodyGoal: get_body_goals is no write tool (readOnlyHint must be false).",
        "CardioSession: a known gap needs the URL of its issue (https://github.com/PlaySkyHD/Gainer/issues/<n>).",
        "WaterIntakeDay: log_waterr is not in tools/list.",
        "UserProfile: no entry. Add its write tools, an exception from backend.instructions.md (\"MCP-Connector\") "
            + "or a known gap with its issue.",
        "DailyActivityDay: exception 8 is not in the list of backend.instructions.md (1-7).",
    ];

    private static readonly string[] ExpectedMissingReason = ["DailyActivityDay: exception 3 needs its reason."];

    [TestMethod]
    public async Task EverySynchronisedDataTypeHasWriteToolsOrAListedReason()
    {
        await using WebApplication app = await CreateApplicationAsync();
        await CreateUserAsync(app, "owner@example.test");
        using var authenticator = new SoftwarePasskeyAuthenticator();
        using HttpClient appClient = CreateClient(app);
        await appClient.AuthenticateAsync("owner@example.test", Password);
        await RegisterPasskeyAsync(appClient, authenticator);
        OAuthTokens tokens = await ConnectWithScopeAsync(app, authenticator, allowWrite: true);
        await using McpClient mcp = await ConnectMcpAsync(app, tokens.AccessToken);

        IList<McpClientTool> tools = await mcp.ListToolsAsync(cancellationToken: TestContext.CancellationToken);
        string[] problems = ParityProblems(
            ParityByKind, tools.ToDictionary(tool => tool.Name, tool => tool.ProtocolTool.Annotations?.ReadOnlyHint));

        Assert.IsEmpty(problems, string.Join(Environment.NewLine, problems));
    }

    [TestMethod]
    public void ParityCheckNamesEveryMissingTypeAndEveryToolThatIsNoWriteTool()
    {
        Dictionary<ResourceKind, Parity> table = new(ParityByKind);
        table.Remove(ResourceKind.UserProfile);
        table[ResourceKind.WaterIntakeDay] = Parity.WriteTools("log_waterr");
        table[ResourceKind.BodyGoal] = Parity.WriteTools("get_body_goals");
        table[ResourceKind.DailyActivityDay] = Parity.ListedException(ParityExceptionCount + 1, "Unbekannt");
        table[ResourceKind.CardioSession] = Parity.KnownGap(GainerIssues + "+833");
        Dictionary<string, bool?> listed = TableToolsAsWriteTools();
        listed["get_body_goals"] = true;

        string[] problems = ParityProblems(table, listed);

        Assert.AreSequenceEqual(ExpectedParityProblems, problems);
    }

    [TestMethod]
    public void KnownGapWithIssueUrlIsNoProblem()
    {
        // Since #833 no data type is a known gap; the rule for one with its follow-up issue stays checked here.
        Dictionary<ResourceKind, Parity> table = new(ParityByKind)
        {
            [ResourceKind.CardioSession] = Parity.KnownGap(GainerIssues + "833"),
        };

        Assert.IsEmpty(ParityProblems(table, TableToolsAsWriteTools()));
    }

    [TestMethod]
    public void ParityExceptionWithoutReasonIsAProblem()
    {
        Dictionary<ResourceKind, Parity> table = new(ParityByKind)
        {
            [ResourceKind.DailyActivityDay] = Parity.ListedException(3, " "),
        };

        Assert.AreSequenceEqual(ExpectedMissingReason, ParityProblems(table, TableToolsAsWriteTools()));
    }

    /// <summary>tools/list as if every tool of the table were listed as a write tool.</summary>
    private static Dictionary<string, bool?> TableToolsAsWriteTools() =>
        ParityByKind.Values.SelectMany(parity => parity.ToolNames).ToDictionary(name => name, bool? (_) => false);

    /// <summary>Every data type without a valid entry and every named tool that the connection does not list as writing.</summary>
    private static string[] ParityProblems(
        IReadOnlyDictionary<ResourceKind, Parity> table, IReadOnlyDictionary<string, bool?> readOnlyHints)
    {
        List<string> problems = [];
        foreach (ResourceKind kind in Enum.GetValues<ResourceKind>())
        {
            if (table.TryGetValue(kind, out Parity? parity))
            {
                problems.AddRange(parity.ProblemsOf(kind, readOnlyHints));
            }
            else
            {
                problems.Add($"{kind}: no entry. Add its write tools, an exception from backend.instructions.md "
                    + "(\"MCP-Connector\") or a known gap with its issue.");
            }
        }

        return [.. problems];
    }

    /// <summary>How the assistant reaches a synchronised data type: write tools, a listed exception or a known gap.</summary>
    private sealed class Parity
    {
        private Parity(string[] toolNames, int? exceptionNumber, string? reason, string? gapIssue)
        {
            ToolNames = toolNames;
            ExceptionNumber = exceptionNumber;
            Reason = reason;
            GapIssue = gapIssue;
        }

        public string[] ToolNames { get; }

        public int? ExceptionNumber { get; }

        public string? Reason { get; }

        public string? GapIssue { get; }

        /// <summary>The data type is written by these tools; each must be listed with readOnlyHint false.</summary>
        public static Parity WriteTools(params string[] names) => new(names, null, null, null);

        /// <summary>One of the numbered exceptions in backend.instructions.md, with its reason.</summary>
        public static Parity ListedException(int number, string reason) => new([], number, reason, null);

        /// <summary>A gap a follow-up issue closes; that issue replaces the entry with its tools.</summary>
        public static Parity KnownGap(string issueUrl) => new([], null, null, issueUrl);

        public IEnumerable<string> ProblemsOf(ResourceKind kind, IReadOnlyDictionary<string, bool?> readOnlyHints)
        {
            if (GapIssue is { } issue)
            {
                return issue.StartsWith(GainerIssues, StringComparison.Ordinal)
                    && int.TryParse(issue[GainerIssues.Length..], NumberStyles.None, CultureInfo.InvariantCulture, out int issueNumber)
                    && issueNumber > 0
                    ? []
                    : [$"{kind}: a known gap needs the URL of its issue ({GainerIssues}<n>)."];
            }

            if (ExceptionNumber is { } number)
            {
                if (number is < 1 or > ParityExceptionCount)
                {
                    return [$"{kind}: exception {number} is not in the list of backend.instructions.md (1-{ParityExceptionCount})."];
                }

                return string.IsNullOrWhiteSpace(Reason) ? [$"{kind}: exception {number} needs its reason."] : [];
            }

            if (ToolNames.Length == 0)
            {
                return [$"{kind}: no write tool named."];
            }

            return ToolNames
                .Where(name => !readOnlyHints.TryGetValue(name, out bool? readOnly) || readOnly != false)
                .Select(name => readOnlyHints.ContainsKey(name)
                    ? $"{kind}: {name} is no write tool (readOnlyHint must be false)."
                    : $"{kind}: {name} is not in tools/list.");
        }
    }
}
