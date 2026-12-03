using System.ComponentModel.DataAnnotations;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using Gainer.Core.Access;
using Gainer.Core.Sync;
using Gainer.Core.Training;
using Gainer.Infrastructure.Integrations;
using Gainer.Infrastructure.Persistence;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

namespace Gainer.Api.Operations;

/// <summary>Command constants for the one-shot correction of the muscles of the operator's own exercises.</summary>
public static class ExerciseMuscleCorrection
{
    /// <summary>Explicit process argument that runs the correction instead of the API.</summary>
    public const string CommandArgument = "--apply-exercise-muscles";

    /// <summary>Environment variable holding the JSON payload; without it the payload is read from standard input.</summary>
    public const string PayloadEnvironmentVariable = "GAINER_EXERCISE_MUSCLE_FIX";

    /// <summary>Returns whether the process was explicitly started in correction mode.</summary>
    public static bool IsRequested(IEnumerable<string> arguments) =>
        arguments.Contains(CommandArgument, StringComparer.Ordinal);

    /// <summary>
    /// A non-blank environment variable wins; otherwise the payload comes on redirected standard input, so it can stay
    /// out of process environments and command lines.
    /// </summary>
    public static async Task<string?> ReadPayloadAsync(string? environmentValue, bool inputRedirected, TextReader input)
    {
        ArgumentNullException.ThrowIfNull(input);
        if (!string.IsNullOrWhiteSpace(environmentValue))
        {
            return environmentValue;
        }
        return inputRedirected ? await input.ReadToEndAsync() : null;
    }
}

/// <summary>
/// Reads the payload, binds the scope to the operator account with the given email and runs the correction. The output
/// names neither the email nor exercise names, only the 1-based index of each change, its status and muscle keys.
/// Returns the process exit code: 0 on success, 1 when the payload is invalid, the account is unknown or not the
/// operator, a change is invalid, ambiguous or rejected, an applying run has unmatched names, or the run failed.
/// </summary>
public sealed class ExerciseMuscleCorrectionRunner(
    UserManager<AppUser> userManager,
    BackgroundUserScope userScope,
    IExerciseMuscleCorrector corrector)
{
    private const int Success = 0;
    private const int Failure = 1;
    private const int MaximumPayloadBytes = 64 * 1024;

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
        // Security exception, see security.instructions.md: only the operator's own account. Admins promoted in the app
        // have AccountOperator only; the operator role AccountOwner comes from server-side provisioning alone.
        if (!await userManager.IsInRoleAsync(user, AccountRoles.Owner))
        {
            await output.WriteLineAsync("Not applied: the account is not the operator account; only the operator's own exercises can be corrected.");
            return Failure;
        }
        userScope.Enter(user.Id);

        await output.WriteLineAsync(payload.Apply ? "Mode: apply" : "Mode: dry run");
        ExerciseMuscleCorrectionResult result;
        try
        {
            result = await corrector.CorrectAsync(payload.Changes!, payload.Apply, cancellationToken);
        }
        catch (Exception exception) when (ExerciseMuscleCorrectionFailure.IsExpected(exception))
        {
            await output.WriteLineAsync($"Not applied: {ExerciseMuscleCorrectionFailure.Describe(exception)}");
            return Failure;
        }

        await ExerciseMuscleCorrectionReport.WriteAsync(result, output);
        return ExitCode(result, payload.Apply);
    }

    private static int ExitCode(ExerciseMuscleCorrectionResult result, bool apply) =>
        result.Plan.HasErrors || (apply && result.Plan.HasUnmatched) ? Failure : Success;

    private static (Payload? Payload, string? Error) Parse(string? payloadJson)
    {
        if (string.IsNullOrWhiteSpace(payloadJson))
        {
            return (null, $"pass the JSON payload in {ExerciseMuscleCorrection.PayloadEnvironmentVariable} or on standard input.");
        }
        if (Encoding.UTF8.GetByteCount(payloadJson) > MaximumPayloadBytes)
        {
            return (null, "the payload exceeds 64 KiB; split the changes into several runs.");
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

/// <summary>Expected failures of a correction run; each maps to one line with a hint and never to a stack trace.</summary>
internal static class ExerciseMuscleCorrectionFailure
{
    private const string RunAgain = "nothing was written; run again.";

    internal static bool IsExpected(Exception exception) => exception is CustomExerciseConflictException
        or CustomExerciseNotFoundException or CustomExerciseValidationException or SyncMutationConflictException
        or InvalidOperationException or DbUpdateException;

    internal static string Describe(Exception exception) => exception switch
    {
        CustomExerciseConflictException => $"concurrent change, {RunAgain}",
        CustomExerciseNotFoundException => "a matched exercise no longer exists; nothing was written. Run the dry run again.",
        CustomExerciseValidationException => "the update check rejected an exercise; nothing was written.",
        SyncMutationConflictException { Code: "handover_in_progress" } =>
            "a device handover is in progress; finish or cancel it on the device, then run again.",
        SyncMutationConflictException conflict => $"sync conflict {conflict.Code}, {RunAgain}",
        ExerciseMuscleCorrectionStateException state =>
            $"{state.Message} Sign in on a device once, then run again.",
        DbUpdateException => "the database rejected the change; nothing was written.",
        _ => "unexpected state; nothing was written.",
    };
}

/// <summary>Writes one line per requested change, by 1-based payload index, and a summary.</summary>
internal static class ExerciseMuscleCorrectionReport
{
    internal static async Task WriteAsync(ExerciseMuscleCorrectionResult result, TextWriter output)
    {
        for (int index = 0; index < result.Plan.Items.Count; index++)
        {
            await output.WriteLineAsync(Line(index + 1, result.Plan.Items[index]));
        }
        IEnumerable<string> counts = Enum.GetValues<ExerciseMuscleCorrectionStatus>()
            .Select(status => $"{result.Plan.Items.Count(item => item.Status == status)} {Label(status)}");
        await output.WriteLineAsync($"Summary: {string.Join(", ", counts)}.");
        await output.WriteLineAsync(Outcome(result));
    }

    /// <summary>Exercise names are user data and stay out of the (public) log; the index identifies the change.</summary>
    internal static string Line(int index, ExerciseMuscleCorrectionItem item)
    {
        string head = $"#{index} [{Label(item.Status)}]";
        if (item.Exercise is null || item.Requested is null)
        {
            return item.Error is null ? head : $"{head}: {item.Error}";
        }
        MuscleAssignment current = item.Exercise.Muscles;
        string keys = $"primary {Keys(current.Primary)} -> {Keys(item.Requested.Primary)}; "
            + $"secondary {Keys(current.Secondary)} -> {Keys(item.Requested.Secondary)}";
        return item.Error is null ? $"{head}: {keys}" : $"{head}: {keys}; {item.Error}";
    }

    private static string Outcome(ExerciseMuscleCorrectionResult result)
    {
        if (result.Applied)
        {
            return $"Applied in change-feed revision {result.Revision}.";
        }
        if (!result.Plan.CanApply)
        {
            return "Nothing was written: fix the invalid, ambiguous, rejected or unmatched changes first.";
        }
        return result.Plan.Pending.Any()
            ? "Dry run: the full update ran and was rolled back; nothing was written."
            : "Nothing to change.";
    }

    private static string Keys(IReadOnlyList<string> keys) => $"[{string.Join(", ", keys)}]";

    private static string Label(ExerciseMuscleCorrectionStatus status) => status switch
    {
        ExerciseMuscleCorrectionStatus.Matched => "matched",
        ExerciseMuscleCorrectionStatus.Unchanged => "unchanged",
        ExerciseMuscleCorrectionStatus.Unmatched => "unmatched",
        ExerciseMuscleCorrectionStatus.Ambiguous => "ambiguous",
        ExerciseMuscleCorrectionStatus.Rejected => "rejected",
        _ => "invalid",
    };
}
