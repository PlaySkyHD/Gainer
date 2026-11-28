using System.ComponentModel.DataAnnotations;
using System.Text.Json;
using System.Text.Json.Serialization;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using Gainer.Infrastructure.Integrations;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Identity;

namespace Gainer.Api.Operations;

/// <summary>Command constants for the one-shot correction of the muscles of a user's own exercises.</summary>
public static class ExerciseMuscleCorrection
{
    /// <summary>Explicit process argument that runs the correction instead of the API.</summary>
    public const string CommandArgument = "--apply-exercise-muscles";

    /// <summary>Environment variable holding the JSON payload; without it the payload is read from standard input.</summary>
    public const string PayloadEnvironmentVariable = "GAINER_EXERCISE_MUSCLE_FIX";

    /// <summary>Returns whether the process was explicitly started in correction mode.</summary>
    public static bool IsRequested(IEnumerable<string> arguments) =>
        arguments.Contains(CommandArgument, StringComparer.Ordinal);
}

/// <summary>
/// Reads the payload, binds the scope to the user with the given email and runs the correction. The output names the
/// exercises and muscle keys but never the email. Returns the process exit code: 0 on success, 1 when the payload is
/// invalid, the user is unknown, a change is invalid or ambiguous, or an applying run has unmatched names.
/// </summary>
public sealed class ExerciseMuscleCorrectionRunner(
    UserManager<AppUser> userManager,
    BackgroundUserScope userScope,
    IExerciseMuscleCorrector corrector)
{
    private const int Success = 0;
    private const int Failure = 1;
    private const int MaximumPayloadLength = 64 * 1024;

    private static readonly JsonSerializerOptions PayloadJsonOptions = new()
    {
        PropertyNameCaseInsensitive = true,
        UnmappedMemberHandling = JsonUnmappedMemberHandling.Disallow,
    };

    public async Task<int> RunAsync(string? payloadJson, TextWriter output, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(output);
        (Payload? payload, string? payloadError) = Parse(payloadJson);
        if (payload is null)
        {
            await output.WriteLineAsync($"Invalid payload: {payloadError}");
            return Failure;
        }

        AppUser? user = await userManager.FindByEmailAsync(payload.Email!.Trim());
        if (user is null)
        {
            await output.WriteLineAsync("No account has the given email.");
            return Failure;
        }
        userScope.Enter(user.Id);

        await output.WriteLineAsync(payload.Apply ? "Mode: apply" : "Mode: dry run");
        ExerciseMuscleCorrectionResult result;
        try
        {
            result = await corrector.CorrectAsync(payload.Changes!, payload.Apply, cancellationToken);
        }
        catch (Exception exception) when (exception is CustomExerciseValidationException
            or CustomExerciseConflictException or SyncMutationConflictException)
        {
            await output.WriteLineAsync($"Not applied: {Describe(exception)}");
            return Failure;
        }

        await ExerciseMuscleCorrectionReport.WriteAsync(result, output);
        return ExitCode(result, payload.Apply);
    }

    private static int ExitCode(ExerciseMuscleCorrectionResult result, bool apply) =>
        result.Plan.HasErrors || (apply && result.Plan.HasUnmatched) ? Failure : Success;

    private static string Describe(Exception exception) => exception switch
    {
        CustomExerciseValidationException validation =>
            $"the stored exercise is invalid ({string.Join(", ", validation.Errors.Keys)}).",
        SyncMutationConflictException conflict => $"sync conflict {conflict.Code}.",
        _ => "an exercise changed concurrently; run again.",
    };

    private static (Payload? Payload, string? Error) Parse(string? payloadJson)
    {
        if (string.IsNullOrWhiteSpace(payloadJson) || payloadJson.Length > MaximumPayloadLength)
        {
            return (null, $"pass the JSON payload in {ExerciseMuscleCorrection.PayloadEnvironmentVariable} or on standard input.");
        }
        Payload? payload;
        try
        {
            payload = JsonSerializer.Deserialize<Payload>(payloadJson, PayloadJsonOptions);
        }
        catch (JsonException exception)
        {
            // The path names the field only; the message could quote payload values such as the email.
            return (null, $"malformed JSON at {exception.Path ?? "$"}.");
        }
        string? error = Validate(payload);
        return error is null ? (payload, null) : (null, error);
    }

    private static string? Validate(Payload? payload)
    {
        if (payload is null || !new EmailAddressAttribute().IsValid(payload.Email?.Trim()))
        {
            return "a valid email is required.";
        }
        return payload.Changes is { Count: >= 1 and <= ExerciseMuscleCorrectionPlanner.MaximumChanges }
            ? null
            : $"between 1 and {ExerciseMuscleCorrectionPlanner.MaximumChanges} changes are required.";
    }

    private sealed record Payload(string? Email, bool Apply, IReadOnlyList<ExerciseMuscleChange>? Changes);
}

/// <summary>Writes one line per requested change and a summary.</summary>
internal static class ExerciseMuscleCorrectionReport
{
    internal static async Task WriteAsync(ExerciseMuscleCorrectionResult result, TextWriter output)
    {
        foreach (ExerciseMuscleCorrectionItem item in result.Plan.Items)
        {
            await output.WriteLineAsync(Line(item));
        }
        IEnumerable<string> counts = Enum.GetValues<ExerciseMuscleCorrectionStatus>()
            .Select(status => $"{result.Plan.Items.Count(item => item.Status == status)} {Label(status)}");
        await output.WriteLineAsync($"Summary: {string.Join(", ", counts)}.");
        await output.WriteLineAsync(Outcome(result));
    }

    internal static string Line(ExerciseMuscleCorrectionItem item)
    {
        string head = $"[{Label(item.Status)}] {item.Name}";
        if (item.Error is not null)
        {
            return $"{head}: {item.Error}";
        }
        if (item.Exercise is null || item.Requested is null)
        {
            return head;
        }
        MuscleAssignment current = item.Exercise.Muscles;
        return $"{head}: primary {Keys(current.Primary)} -> {Keys(item.Requested.Primary)}; "
            + $"secondary {Keys(current.Secondary)} -> {Keys(item.Requested.Secondary)}";
    }

    private static string Outcome(ExerciseMuscleCorrectionResult result)
    {
        if (result.Applied)
        {
            return $"Applied in change-feed revision {result.Revision}.";
        }
        if (!result.Plan.CanApply)
        {
            return "Nothing was written: fix the invalid, ambiguous or unmatched changes first.";
        }
        return result.Plan.Pending.Any()
            ? "Dry run: nothing was written."
            : "Nothing to change.";
    }

    private static string Keys(IReadOnlyList<string> keys) => $"[{string.Join(", ", keys)}]";

    private static string Label(ExerciseMuscleCorrectionStatus status) => status switch
    {
        ExerciseMuscleCorrectionStatus.Matched => "matched",
        ExerciseMuscleCorrectionStatus.Unchanged => "unchanged",
        ExerciseMuscleCorrectionStatus.Unmatched => "unmatched",
        ExerciseMuscleCorrectionStatus.Ambiguous => "ambiguous",
        _ => "invalid",
    };
}
