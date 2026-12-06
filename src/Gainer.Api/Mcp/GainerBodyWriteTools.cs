using System.ComponentModel;
using System.Globalization;
using Gainer.Core.BodyTracking;
using Gainer.Core.Connectors;
using Gainer.Core.Integrations;
using Gainer.Core.Nutrition;
using Gainer.Core.Profile;
using Gainer.Core.Security;
using Gainer.Core.Sync;
using Microsoft.Extensions.Logging;
using ModelContextProtocol;
using ModelContextProtocol.Protocol;
using ModelContextProtocol.Server;

namespace Gainer.Api.Mcp;

/// <summary>
/// Water, check-ins, the body goal, the personal data and the Strava export settings for assistants with write
/// permission.
/// </summary>
[McpServerToolType]
public sealed class GainerBodyWriteTools(
    IConnectorWriter writer,
    IWaterIntakeQueries water,
    IBodyTrackingQueries body,
    BodyGoalProgressReader goalProgress,
    IUserProfileQueries profiles,
    IStravaIntegrationService strava,
    ConnectorConfirmations confirmations,
    ConnectorWriteDeduplicator deduplicator,
    IUserContext userContext,
    TimeProvider timeProvider,
    ILogger<GainerBodyWriteTools> logger)
{
    private const string ConfirmHint = " Changing existing values needs the user's confirmation: the first call " +
        "changes nothing and returns a summary and a confirmationToken (unless the client asks the user itself); show " +
        "the summary, and only after the user agrees call again with the same arguments and the token. Only on the " +
        "user's explicit request.";

    private const int MaximumAddedMilliliters = 3_000;

    [McpServerTool(Name = "log_water", Title = "Wasser eintragen", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Adds water to a local day (addMl, 1 to 3000 ml; a repeated identical call within 2 minutes counts " +
        "once and returns AlreadyDone, again=true adds it anyway) or sets the day's total (totalMl, 0 to 10000 ml), " +
        "like the water card in the app." + ConfirmHint +
        " Adding needs no confirmation; setting a total over a stored value does.")]
    public async Task<WriteResult<WaterDayResult>> LogWater(
        RequestContext<CallToolRequestParams> request,
        [Description("Milliliters to add.")] int? addMl = null,
        [Description("New total of the day in milliliters.")] int? totalMl = null,
        [Description("Local day (YYYY-MM-DD), default today.")] DateOnly? date = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        [Description("True to log the same again although an identical call was saved less than 2 minutes ago (the user really wants it twice).")] bool again = false,
        CancellationToken cancellationToken = default)
    {
        DateOnly day = McpWrites.Day(timeProvider, date);
        if ((addMl is null) == (totalMl is null))
        {
            throw new McpException("Give either addMl or totalMl.");
        }

        if (addMl is < 1 or > MaximumAddedMilliliters)
        {
            throw new McpException($"addMl must be between 1 and {MaximumAddedMilliliters}.");
        }

        if (addMl is { } added)
        {
            return await deduplicator.RunOnceAsync(request.User, "log_water", $"{Iso(day)}|{added}", again, () =>
                SetWaterAsync(day, null, current => current + added,
                    $"{McpWrites.Number(added)} ml Wasser am {McpWrites.Date(day)} hinzugefügt.", cancellationToken),
                cancellationToken);
        }

        int total = totalMl!.Value;
        WaterIntakeDaySnapshot? stored = await WaterDayAsync(day, cancellationToken);
        if (stored?.AmountMl == total)
        {
            return new WriteResult<WaterDayResult>(WriteStatus.Unchanged, "Die Menge war schon gespeichert.",
                Result: new WaterDayResult(day, total));
        }

        if (stored is not null &&
            confirmations.Check<WaterDayResult>(request, UserId(), $"{Iso(day)}|{stored.Version}|{total}",
                $"Wasser am {McpWrites.Date(day)} von {McpWrites.Number(stored.AmountMl)} ml auf {McpWrites.Number(total)} ml setzen?",
                confirmationToken) is { } pending)
        {
            return pending;
        }

        return await SetWaterAsync(day, stored?.Version ?? 0, _ => total,
            $"Wasser am {McpWrites.Date(day)}: {McpWrites.Number(total)} ml.", cancellationToken);
    }

    [McpServerTool(Name = "save_check_in", Title = "Check-in speichern", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Logs the daily check-in of a local day (default today): body weight in kg, and optionally sleep " +
        "minutes, steps, resting heart rate, resting HRV, body fat in percent and lean body mass in kg (everything but " +
        "fat, not muscle mass). A new check-in needs the weight. For a day that already " +
        "has a check-in, only the given values change; values the phone imported from Apple Health stay unless given." +
        ConfirmHint + " A new check-in needs no confirmation.")]
    public async Task<WriteResult<CheckInWriteResult>> SaveCheckIn(
        RequestContext<CallToolRequestParams> request,
        [Description("Body weight in kg.")] decimal? weightKg = null,
        [Description("Local day (YYYY-MM-DD), default today.")] DateOnly? date = null,
        [Description("Sleep in minutes.")] int? sleepMinutes = null,
        [Description("Steps.")] int? steps = null,
        [Description("Resting heart rate in bpm.")] int? restingHeartRateBpm = null,
        [Description("Resting HRV in ms.")] int? restingHrvMs = null,
        [Description("Body fat in percent (2 to 70).")] decimal? bodyFatPercent = null,
        [Description("Lean body mass in kg (not muscle mass), below the body weight.")] decimal? leanBodyMassKg = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        DateOnly day = McpWrites.Day(timeProvider, date);
        DailyCheckInSnapshot? stored = await CheckInAsync(day, cancellationToken);
        if (stored is null)
        {
            decimal weight = weightKg ?? throw new McpException("weightKg is required for a new check-in.");
            var values = new DailyCheckInValues(weight, Steps: steps, SleepMinutes: sleepMinutes,
                RestingHeartRateBpm: restingHeartRateBpm, RestingHrvMs: restingHrvMs,
                BodyFatPercent: bodyFatPercent, LeanBodyMassKg: leanBodyMassKg);
            return await McpWrites.RunAsync(() => writer.WriteAsync(async (session, token) =>
            {
                DailyCheckInSnapshot saved = await session.CreateCheckInAsync(Guid.NewGuid(), day, values, token);
                return Done($"Check-in am {McpWrites.Date(day)} mit {McpWrites.Number(weight)} kg gespeichert.", saved);
            }, cancellationToken));
        }

        DailyCheckInValues changed = stored.Values with
        {
            WeightKg = weightKg ?? stored.Values.WeightKg,
            SleepMinutes = sleepMinutes ?? stored.Values.SleepMinutes,
            Steps = steps ?? stored.Values.Steps,
            RestingHeartRateBpm = restingHeartRateBpm ?? stored.Values.RestingHeartRateBpm,
            RestingHrvMs = restingHrvMs ?? stored.Values.RestingHrvMs,
            BodyFatPercent = bodyFatPercent ?? stored.Values.BodyFatPercent,
            LeanBodyMassKg = leanBodyMassKg ?? stored.Values.LeanBodyMassKg,
        };
        if (changed == stored.Values)
        {
            return new WriteResult<CheckInWriteResult>(WriteStatus.Unchanged, "Der Check-in hatte schon diese Werte.",
                Result: Result(stored));
        }

        string question = $"Check-in vom {McpWrites.Date(day)} korrigieren" +
            (changed.WeightKg != stored.Values.WeightKg
                ? $" (Gewicht {McpWrites.Number(stored.Values.WeightKg)} kg → {McpWrites.Number(changed.WeightKg)} kg)"
                : string.Empty) + "?";
        string operation = string.Join('|', Iso(day), stored.Version, changed);
        if (confirmations.Check<CheckInWriteResult>(request, UserId(), operation, question, confirmationToken) is { } pending)
        {
            return pending;
        }

        return await McpWrites.RunAsync(() => writer.WriteAsync(async (session, token) =>
        {
            DailyCheckInSnapshot saved = await session.CorrectCheckInAsync(stored.CheckInId, stored.Version, changed, token);
            return Done($"Check-in vom {McpWrites.Date(day)} korrigiert.", saved);
        }, cancellationToken));
    }

    [McpServerTool(Name = "set_body_goal", Title = "Gewichtsziel setzen", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Starts a new body weight goal (Bulk, Maintain or Cut) with target weight and optional target date; " +
        "the start weight defaults to the latest check-in and the start date to today. It replaces the active goal." +
        ConfirmHint + " Without an active goal no confirmation is needed. Once Done, result.progress shows how far the " +
        "new goal is as of today, the same as progress in get_body_goals; null if it could not be read, the goal is " +
        "saved all the same. Its verdict is InsufficientData while fewer than 3 days since the goal start have a " +
        "weigh-in (a goal starting today has at most one), unless the target is already Reached: too little data, " +
        "not a lack of progress.")]
    public async Task<WriteResult<GoalResult>> SetBodyGoal(
        RequestContext<CallToolRequestParams> request,
        [Description("Bulk, Maintain or Cut.")] BodyGoalKind kind,
        [Description("Target weight in kg.")] decimal targetWeightKg,
        [Description("Start weight in kg; default the latest check-in.")] decimal? startWeightKg = null,
        [Description("Start day (YYYY-MM-DD), default today.")] DateOnly? startDate = null,
        [Description("Target day (YYYY-MM-DD).")] DateOnly? targetDate = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        DateOnly start = McpWrites.Day(timeProvider, startDate);
        decimal startWeight = startWeightKg
            ?? (await LatestCheckInAsync(cancellationToken))?.Values.WeightKg
            ?? throw new McpException("startWeightKg is required while no check-in of the last year exists.");
        BodyGoalSnapshot? active = await body.GetActiveGoalAsync(cancellationToken);
        var plan = new BodyGoalPlan(kind, startWeight, targetWeightKg, start, targetDate);
        if (active is not null)
        {
            string question = $"Neues Ziel {Kind(kind)}: {McpWrites.Number(startWeight)} kg → {McpWrites.Number(targetWeightKg)} kg " +
                $"ab {McpWrites.Date(start)}" + (targetDate is { } end ? $" bis {McpWrites.Date(end)}" : string.Empty) +
                $". Das aktive Ziel ({Kind(active.Kind)}, {McpWrites.Number(active.TargetWeightKg)} kg) endet. Übernehmen?";
            string operation = string.Join('|', active.GoalId, active.Version, plan);
            if (confirmations.Check<GoalResult>(request, UserId(), operation, question, confirmationToken) is { } pending)
            {
                return pending;
            }
        }

        ActiveBodyGoalExpectation? expected = active is null ? null : new ActiveBodyGoalExpectation(active.GoalId, active.Version);
        BodyGoalSnapshot saved = await McpWrites.RunAsync(() => writer.WriteAsync(
            (session, token) => session.ActivateBodyGoalAsync(Guid.NewGuid(), plan, expected, token), cancellationToken));
        BodyGoalProgressResult? savedProgress = await SavedGoalProgressAsync(saved, cancellationToken);
        return new WriteResult<GoalResult>(WriteStatus.Done, $"Ziel {Kind(saved.Kind)} gesetzt.",
            Result: new GoalResult(saved.Kind.ToString(), saved.StartWeightKg, saved.TargetWeightKg, saved.TargetDate,
                savedProgress));
    }

    [McpServerTool(Name = "set_profile", Title = "Persönliche Daten speichern", ReadOnly = false, Destructive = true,
        Idempotent = false, OpenWorld = false, UseStructuredContent = true)]
    [Description("Saves the user's personal data: birth date, height in cm (100 to 250, one decimal), sex for the " +
        "calorie formulas (Male or Female), maximum heart rate (100 to 250 bpm), resting heart rate (30 to 120 bpm) " +
        "and the weight unit the app shows (Kg or Lb), and the caffeine settings of the caffeine curve: half-life " +
        "(1.5 to 10 h in steps of 0.5), usual bedtime (HH:mm; before 12:00 counts as after midnight) and the caffeine " +
        "still acceptable at bedtime (0 to 200 mg in steps of 5); empty caffeine settings mean 5 h, 23:00 and 30 mg. " +
        "Only the given values change; clear lists fields to empty (birthDate, heightCm, sex, maxHeartRateBpm, " +
        "restingHeartRateBpm, weightUnit, caffeineHalfLifeHours, caffeineBedtime, caffeineToleranceMilligrams)." +
        ConfirmHint +
        " Filling an empty field needs no confirmation; changing or clearing a stored value does.")]
    public async Task<WriteResult<ProfileResult>> SetProfile(
        RequestContext<CallToolRequestParams> request,
        [Description("Birth date (YYYY-MM-DD).")] DateOnly? birthDate = null,
        [Description("Height in cm.")] decimal? heightCm = null,
        [Description("Male or Female, for the calorie formulas.")] ProfileSex? sex = null,
        [Description("Maximum heart rate in bpm.")] int? maxHeartRateBpm = null,
        [Description("Resting heart rate in bpm.")] int? restingHeartRateBpm = null,
        [Description("Kg or Lb.")] ProfileWeightUnit? weightUnit = null,
        [Description("Caffeine half-life in hours, 1.5 to 10 in steps of 0.5.")] decimal? caffeineHalfLifeHours = null,
        [Description("Usual bedtime (HH:mm).")] string? caffeineBedtime = null,
        [Description("Caffeine still acceptable at bedtime in mg, 0 to 200 in steps of 5.")] int? caffeineToleranceMilligrams = null,
        [Description("Fields to clear.")] IReadOnlyList<string>? clear = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        var requested = new UserProfileValues(birthDate, heightCm, sex, maxHeartRateBpm, restingHeartRateBpm, weightUnit,
            ProfileWrites.Caffeine(caffeineHalfLifeHours, caffeineBedtime, caffeineToleranceMilligrams));
        UserProfileFields named = UserProfileFieldRules.Present(requested) | ProfileWrites.Cleared(requested, clear);
        ProfileWrites.RequireValid(requested, timeProvider.GetUtcNow().UtcDateTime);
        UserProfileSnapshot? stored = await profiles.GetAsync(cancellationToken);
        UserProfileValues current = stored?.Values ?? new UserProfileValues();
        UserProfileFields changed = ProfileWrites.Changed(named, stored, requested);
        if (changed == UserProfileFields.None)
        {
            return new WriteResult<ProfileResult>(WriteStatus.Unchanged, "Die persönlichen Daten waren schon so.",
                Result: ProfileResult.From(stored, McpDates.Today(timeProvider)));
        }

        // Only a stored value that changes or is cleared needs the user's agreement; marking a field alone does not.
        UserProfileFields differing = changed & UserProfileFieldRules.Differing(current, requested);
        UserProfileFields overwritten = differing & UserProfileFieldRules.Present(current);
        long version = stored?.Version ?? 0;
        if (overwritten != UserProfileFields.None &&
            confirmations.Check<ProfileResult>(request, UserId(), ProfileWrites.Operation(version, changed, requested),
                ProfileWrites.Question(differing, current, requested), confirmationToken) is { } pending)
        {
            return pending;
        }

        return await McpWrites.RunAsync(() => writer.WriteAsync(SyncResourceProtocol.ProtocolEight, async (session, token) =>
        {
            UserProfileSnapshot? latest = await profiles.GetAsync(token);
            if ((latest?.Version ?? 0) != version)
            {
                throw new McpException("The personal data changed in the meantime, for example on the phone; read them again and call again without a token.");
            }

            UserProfileSnapshot saved = await session.SaveUserProfileAsync(new UserProfileChange(
                latest?.UserProfileId ?? UserProfileIdentity.For(UserId()), version, requested, changed), token);
            return new WriteResult<ProfileResult>(WriteStatus.Done, "Persönliche Daten gespeichert.",
                Result: ProfileResult.From(saved, McpDates.Today(timeProvider)));
        }, cancellationToken));
    }

    [McpServerTool(Name = "update_strava_settings", Title = "Strava-Export einstellen", ReadOnly = false, Destructive = true,
        Idempotent = true, OpenWorld = true, UseStructuredContent = true)]
    [Description("Turns the automatic export of cardio sessions and strength workouts to Strava on or off. Strava must " +
        "be connected in the app. Exports send the user's workouts to Strava, a third party." + ConfirmHint)]
    public async Task<WriteResult<StravaStatus>> UpdateStravaSettings(
        RequestContext<CallToolRequestParams> request,
        [Description("Export cardio sessions.")] bool? exportCardio = null,
        [Description("Export strength workouts.")] bool? exportStrength = null,
        [Description("Token from the first call, once the user agreed.")] string? confirmationToken = null,
        CancellationToken cancellationToken = default)
    {
        StravaStatus status = await strava.GetStatusAsync(cancellationToken);
        if (!status.Connected)
        {
            throw new McpException("Strava is not connected; the user connects it in the Gainer app.");
        }

        bool cardio = exportCardio ?? status.ExportCardio;
        bool strength = exportStrength ?? status.ExportStrength;
        if (cardio == status.ExportCardio && strength == status.ExportStrength)
        {
            return new WriteResult<StravaStatus>(WriteStatus.Unchanged, "Die Einstellungen waren schon so.", Result: status);
        }

        string question = $"Strava-Export ändern: Cardio {OnOff(cardio)}, Krafttraining {OnOff(strength)}?";
        if (confirmations.Check<StravaStatus>(request, UserId(), $"{cardio}|{strength}", question, confirmationToken) is { } pending)
        {
            return pending;
        }

        StravaStatus saved = await McpWrites.RunAsync(() => strava.UpdateSettingsAsync(cardio, strength, cancellationToken));
        return new WriteResult<StravaStatus>(WriteStatus.Done,
            $"Strava-Export: Cardio {OnOff(saved.ExportCardio)}, Krafttraining {OnOff(saved.ExportStrength)}.", Result: saved);
    }

    /// <summary>
    /// After the commit, for the goal just saved: the same figures get_body_goals reports from now on. Null when they
    /// cannot be read, since the goal is saved; only the caller's cancellation ends the call.
    /// </summary>
    private async Task<BodyGoalProgressResult?> SavedGoalProgressAsync(
        BodyGoalSnapshot saved,
        CancellationToken cancellationToken)
    {
        try
        {
            return await goalProgress.ReadAsync(saved, cancellationToken);
        }
        catch (Exception exception) when (exception is not OperationCanceledException ||
            !cancellationToken.IsCancellationRequested)
        {
            logger.SavedGoalProgressUnavailable(exception.GetType().Name);
            return null;
        }
    }

    private Task<WriteResult<WaterDayResult>> SetWaterAsync(
        DateOnly day,
        long? confirmedVersion,
        Func<int, int> amount,
        string summary,
        CancellationToken cancellationToken) =>
        McpWrites.RunAsync(() => writer.WriteAsync(async (session, token) =>
        {
            WaterIntakeDaySnapshot? current = await WaterDayAsync(day, token);
            if (confirmedVersion is { } version && (current?.Version ?? 0) != version)
            {
                throw new McpException("The water of this day changed in the meantime, for example on the phone; read it again and call again without a token.");
            }

            WaterIntakeDaySnapshot saved = await session.SetWaterIntakeAsync(
                current?.WaterIntakeDayId ?? Guid.NewGuid(), day, current?.Version ?? 0, amount(current?.AmountMl ?? 0), token);
            return new WriteResult<WaterDayResult>(WriteStatus.Done, summary, Result: new WaterDayResult(saved.LocalDate, saved.AmountMl));
        }, cancellationToken));

    private async Task<WaterIntakeDaySnapshot?> WaterDayAsync(DateOnly day, CancellationToken cancellationToken) =>
        FirstOrNull(await water.GetDaysAsync(day, day, cancellationToken));

    /// <summary>The newest check-in of the last year; the query lists them oldest first.</summary>
    private async Task<DailyCheckInSnapshot?> LatestCheckInAsync(CancellationToken cancellationToken)
    {
        DateOnly today = McpDates.Today(timeProvider);
        return (await body.GetCheckInsBetweenAsync(today.AddDays(-365), today, cancellationToken))
            .MaxBy(item => item.LocalDate);
    }

    private async Task<DailyCheckInSnapshot?> CheckInAsync(DateOnly day, CancellationToken cancellationToken) =>
        FirstOrNull(await body.GetCheckInsBetweenAsync(day, day, cancellationToken));

    private static T? FirstOrNull<T>(IReadOnlyList<T> items)
        where T : class => items.Count > 0 ? items[0] : null;

    private static WriteResult<CheckInWriteResult> Done(string summary, DailyCheckInSnapshot saved) =>
        new(WriteStatus.Done, summary, Result: Result(saved));

    private static CheckInWriteResult Result(DailyCheckInSnapshot checkIn) => new(
        checkIn.LocalDate,
        checkIn.Values.WeightKg,
        checkIn.Values.SleepMinutes,
        checkIn.Values.Steps,
        checkIn.Values.RestingHeartRateBpm,
        checkIn.Values.RestingHrvMs,
        checkIn.Values.BodyFatPercent,
        checkIn.Values.LeanBodyMassKg);

    private Guid UserId() => userContext.UserId ?? throw new McpException("No user.");

    private static string Iso(DateOnly day) => day.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);

    private static string OnOff(bool value) => value ? "an" : "aus";

    private static string Kind(BodyGoalKind kind) => kind switch
    {
        BodyGoalKind.Bulk => "Aufbau",
        BodyGoalKind.Cut => "Diät",
        _ => "Gewicht halten",
    };
}

internal static partial class GainerBodyWriteToolsLog
{
    /// <summary>Only the type: the message of a database error can name values of the user.</summary>
    [LoggerMessage(
        EventId = 3202,
        Level = LogLevel.Warning,
        Message = "The progress of the body goal just saved could not be read ({ExceptionType}); set_body_goal reports it as null")]
    public static partial void SavedGoalProgressUnavailable(this ILogger logger, string exceptionType);
}

/// <summary>A check-in after a write.</summary>
public sealed record CheckInWriteResult(
    DateOnly Date,
    decimal WeightKg,
    int? SleepMinutes,
    int? Steps,
    int? RestingHeartRateBpm,
    int? RestingHrvMs,
    decimal? BodyFatPercent,
    decimal? LeanBodyMassKg);
