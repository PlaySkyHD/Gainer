using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Gainer.Api.Security;
using Gainer.Core.BodyTracking;
using Gainer.Core.Connectors;
using Gainer.Core.Integrations;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using Microsoft.AspNetCore.DataProtection;
using Microsoft.Extensions.Caching.Memory;
using ModelContextProtocol;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>Outcome of a write tool call.</summary>
public enum WriteStatus
{
    /// <summary>The change was saved.</summary>
    Done,

    /// <summary>Nothing changed yet: show the summary to the user and call again with the confirmation token once they agree.</summary>
    ConfirmationRequired,

    /// <summary>The user declined; nothing changed.</summary>
    Declined,

    /// <summary>The data already had the requested values; nothing changed.</summary>
    Unchanged,

    /// <summary>The same call was saved less than two minutes ago and was not saved again.</summary>
    AlreadyDone,
}

/// <summary>Result of a write tool: status, a German summary for the user, the token to confirm and the saved data.</summary>
public sealed record WriteResult<T>(WriteStatus Status, string Summary, string? ConfirmationToken = null, T? Result = default)
    where T : class;

/// <summary>
/// Confirmation of tools that change or delete existing data. With a client that supports multi round-trip requests
/// (MRTR) and elicitation the server asks the user directly; otherwise the first call returns a preview and a token
/// that only a second call with the same operation may redeem. The token binds user, tool and the operation including
/// the version shown, so a changed resource needs a new confirmation.
/// </summary>
public sealed class ConnectorConfirmations(IDataProtectionProvider dataProtection, TimeProvider timeProvider)
{
    /// <summary>How long a confirmation token is valid.</summary>
    public static readonly TimeSpan Lifetime = TimeSpan.FromMinutes(5);

    /// <summary>Key of the elicitation request in an MRTR round trip.</summary>
    public const string InputKey = "confirm";

    private const string MrtrPrefix = "mrtr:";

    private readonly ITimeLimitedDataProtector protector = dataProtection
        .CreateProtector("Gainer.Connectors.Confirmation.v1")
        .ToTimeLimitedDataProtector();

    /// <summary>
    /// Decides whether <paramref name="operation"/> may run now. Returns null when it is confirmed; otherwise the result
    /// to return (preview with token, or declined). Throws <see cref="InputRequiredException"/> to ask through MRTR.
    /// </summary>
    public WriteResult<T>? Check<T>(
        RequestContext<CallToolRequestParams> request,
        Guid userId,
        string operation,
        string question,
        string? confirmationToken)
        where T : class
    {
        ArgumentNullException.ThrowIfNull(request);
        string tool = request.Params?.Name ?? string.Empty;
        if (request.Params?.RequestState is { } state)
        {
            // The client retried an MRTR round trip: the state must be ours and the user must have agreed.
            return Matches(state, userId, tool, MrtrPrefix + operation) && Accepted(request.Params.InputResponses)
                ? null
                : new WriteResult<T>(WriteStatus.Declined, "Nicht geändert: Die Bestätigung fehlt oder wurde abgelehnt.");
        }

        if (confirmationToken is not null && Matches(confirmationToken, userId, tool, operation))
        {
            return null;
        }

        McpServer server = request.Server;
        if (server.IsMrtrSupported && server.ClientCapabilities?.Elicitation is not null)
        {
            // Its own binding: the state of a round trip cannot serve as a confirmation token without the user's answer.
            throw new InputRequiredException(
                new Dictionary<string, InputRequest>
                {
                    [InputKey] = InputRequest.ForElicitation(new ElicitRequestParams
                    {
                        Message = question,
                        RequestedSchema = new ElicitRequestParams.RequestSchema
                        {
                            Properties = new Dictionary<string, ElicitRequestParams.PrimitiveSchemaDefinition>
                            {
                                [InputKey] = new ElicitRequestParams.BooleanSchema
                                {
                                    Title = "Bestätigen",
                                    Description = question,
                                    Default = false,
                                },
                            },
                            Required = [InputKey],
                        },
                    }),
                },
                Issue(userId, tool, MrtrPrefix + operation));
        }

        string token = Issue(userId, tool, operation);
        string summary = confirmationToken is null
            ? question
            : $"{question} (Die vorige Bestätigung ist abgelaufen oder passt nicht mehr zum aktuellen Stand.)";
        return new WriteResult<T>(WriteStatus.ConfirmationRequired, summary, token);
    }

    private static bool Accepted(IDictionary<string, InputResponse>? responses)
    {
        if (responses is null || !responses.TryGetValue(InputKey, out InputResponse? response))
        {
            return false;
        }

        ElicitResult? result = response.Deserialize(InputResponse.ElicitResultJsonTypeInfo);
        return result is { IsAccepted: true, Content: { } content } &&
            content.TryGetValue(InputKey, out JsonElement value) &&
            value.ValueKind == JsonValueKind.True;
    }

    private string Issue(Guid userId, string tool, string operation) =>
        protector.Protect(Binding(userId, tool, operation), timeProvider.GetUtcNow() + Lifetime);

    private bool Matches(string token, Guid userId, string tool, string operation)
    {
        try
        {
            string bound = protector.Unprotect(token, out DateTimeOffset expiration);
            return expiration > timeProvider.GetUtcNow() &&
                CryptographicOperations.FixedTimeEquals(
                    Encoding.UTF8.GetBytes(bound),
                    Encoding.UTF8.GetBytes(Binding(userId, tool, operation)));
        }
        catch (CryptographicException)
        {
            return false;
        }
        catch (FormatException)
        {
            return false;
        }
    }

    private static string Binding(Guid userId, string tool, string operation) =>
        $"{userId:N}|{tool}|{Convert.ToHexString(SHA256.HashData(Encoding.UTF8.GetBytes(operation)))}";
}

/// <summary>
/// Remembers the result of an appending write for two minutes per connector session, tool and normalized arguments, so
/// a call the assistant repeats after a timeout does not log twice. A repeat gets the first result marked
/// <see cref="WriteStatus.AlreadyDone" />; a deliberate second entry passes <c>again</c> and skips the check. It lives in
/// memory like the authorization codes: the API runs as one instance, and a restart only loses this protection.
/// </summary>
public sealed class ConnectorWriteDeduplicator(IMemoryCache cache)
{
    /// <summary>How long a repeated call returns the first result.</summary>
    public static readonly TimeSpan Window = TimeSpan.FromMinutes(2);

    private const string RepeatSummary = "Schon eingetragen: Derselbe Aufruf kam vor weniger als 2 Minuten an und wurde " +
        "nicht erneut gespeichert. Wollte der Nutzer ihn wirklich ein zweites Mal, rufe das Tool mit again=true auf.";

    private readonly Dictionary<string, Gate> gates = new(StringComparer.Ordinal);
    private readonly Lock gatesLock = new();

    public async Task<WriteResult<T>> RunOnceAsync<T>(
        ClaimsPrincipal? user,
        string tool,
        string arguments,
        bool again,
        Func<Task<WriteResult<T>>> write,
        CancellationToken cancellationToken)
        where T : class
    {
        ArgumentNullException.ThrowIfNull(write);
        string session = user?.FindFirstValue(GainerIdentityOptions.DeviceSessionClaimType) ?? string.Empty;
        string key = "connector-write:" + Convert.ToHexString(
            SHA256.HashData(Encoding.UTF8.GetBytes($"{session}|{tool}|{arguments}")));
        Gate gate = Enter(key);
        try
        {
            await gate.Semaphore.WaitAsync(cancellationToken);
            try
            {
                if (!again && cache.TryGetValue(key, out WriteResult<T>? earlier) && earlier is not null)
                {
                    return earlier with { Status = WriteStatus.AlreadyDone, Summary = RepeatSummary };
                }

                WriteResult<T> result = await write();
                if (result.Status == WriteStatus.Done)
                {
                    cache.Set(key, result, Window);
                }

                return result;
            }
            finally
            {
                gate.Semaphore.Release();
            }
        }
        finally
        {
            Leave(key, gate);
        }
    }

    /// <summary>Takes the gate of the key and counts the caller, so it stays shared until the last caller left.</summary>
    private Gate Enter(string key)
    {
        lock (gatesLock)
        {
            if (!gates.TryGetValue(key, out Gate? gate))
            {
                gate = new Gate();
                gates[key] = gate;
            }

            gate.Users++;
            return gate;
        }
    }

    private void Leave(string key, Gate gate)
    {
        lock (gatesLock)
        {
            if (--gate.Users == 0)
            {
                gates.Remove(key);
                gate.Semaphore.Dispose();
            }
        }
    }

    private sealed class Gate
    {
        public SemaphoreSlim Semaphore { get; } = new(1, 1);

        public int Users { get; set; }
    }
}

/// <summary>Shared rules of the write tools: allowed dates and the translation of domain failures into tool errors.</summary>
internal static class McpWrites
{
    /// <summary>Days before today a write may concern.</summary>
    public const int MaximumDaysBack = 30;

    /// <summary>Days after today a write may concern (planned meals, targets from next week).</summary>
    public const int MaximumDaysAhead = 7;

    /// <summary>The local day of a write; default today, between 30 days ago and 7 days ahead.</summary>
    public static DateOnly Day(TimeProvider timeProvider, DateOnly? date)
    {
        DateOnly today = McpDates.Today(timeProvider);
        DateOnly day = date ?? today;
        if (day < today.AddDays(-MaximumDaysBack) || day > today.AddDays(MaximumDaysAhead))
        {
            throw new McpException(
                $"date must lie between {MaximumDaysBack} days ago and {MaximumDaysAhead} days ahead (Europe/Berlin).");
        }

        return day;
    }

    /// <summary>Runs a write and turns rejections into tool errors without echoing stored values.</summary>
    public static async Task<T> RunAsync<T>(Func<Task<T>> write)
    {
        try
        {
            return await write();
        }
        catch (ConnectorWriteException exception)
        {
            throw new McpException(exception.Message);
        }
        catch (NutritionValidationException exception)
        {
            throw Invalid(exception.Errors);
        }
        catch (DailyCheckInValidationException exception)
        {
            throw Invalid(exception.Errors);
        }
        catch (BodyGoalValidationException exception)
        {
            throw Invalid(exception.Errors);
        }
        catch (UserProfileValidationException exception)
        {
            throw Invalid(exception.Errors);
        }
        catch (Exception exception) when (exception is NutritionDayConflictException or NutritionDayTemplateConflictException
            or ReusableMealConflictException or NutritionTargetScheduleConflictException or WaterIntakeConflictException
            or WaterIntakeDayExistsException or DailyCheckInConflictException or BodyGoalConflictException
            or UserProfileConflictException)
        {
            throw new McpException("The data changed at the same moment, for example on the phone. Read it again and retry.");
        }
        catch (Exception exception) when (exception is NutritionDayNotFoundException or NutritionDayTemplateNotFoundException
            or ReusableMealNotFoundException or NutritionTargetScheduleNotFoundException or WaterIntakeNotFoundException
            or DailyCheckInNotFoundException or UserProfileNotFoundException)
        {
            throw new McpException("Not found.");
        }
        catch (StravaIntegrationException)
        {
            throw new McpException("Strava is not connected or not reachable; the user can check it in the Gainer app.");
        }
    }

    private static McpException Invalid(IReadOnlyDictionary<string, string> errors) =>
        new("The values are invalid: " + string.Join("; ", errors.Select(error => $"{error.Key}: {error.Value}")));

    /// <summary>German number with up to two decimals, as the app shows it.</summary>
    public static string Number(decimal value) =>
        value.ToString("#,##0.##", System.Globalization.CultureInfo.GetCultureInfo("de-DE"));

    /// <summary>German date as the app shows it, e.g. „30.11.2026“.</summary>
    public static string Date(DateOnly date) =>
        date.ToString("dd.MM.yyyy", System.Globalization.CultureInfo.InvariantCulture);
}
