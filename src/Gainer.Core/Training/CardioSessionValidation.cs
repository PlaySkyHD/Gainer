namespace Gainer.Core.Training;

/// <summary>Checks the shape and bounds of a cardio session against the sync contract and returns the normalized values.</summary>
public static class CardioSessionValidation
{
    public const int MaximumDurationHours = 24;
    public const int MaximumRrIntervals = 40_000;

    /// <summary>Upper bound of the average treadmill incline in percent.</summary>
    public const decimal MaximumInclinePercent = 30m;

    private const int MinimumZoneBpm = 40;
    private const int MaximumZoneBpm = 230;
    private const int MinimumSampleIntervalSeconds = 1;
    private const int MaximumSampleIntervalSeconds = 60;
    private const int MinimumHeartRateBpm = 25;
    private const int MaximumHeartRateBpm = 250;
    private const int MinimumRrMs = 200;
    private const int MaximumRrMs = 3_000;
    private const int MaximumSensorNameLength = 100;
    private const int MaximumNotesLength = 2_000;
    private const int MaximumTemplateNameLength = 100;
    private const int MaximumPhases = 30;
    private const int MinimumPhaseSeconds = 30;
    private const int MaximumPhaseSeconds = 3_600;
    private const int MaximumPlannedSeconds = 4 * 3_600;
    private const int MaximumPhaseNameLength = 60;

    public static CardioSessionValues Normalize(CardioSessionValues session)
    {
        ArgumentNullException.ThrowIfNull(session);
        var errors = new Dictionary<string, string>(StringComparer.Ordinal);
        if (!CardioActivityTypes.IsKnown(session.ActivityType))
        {
            errors[nameof(CardioSessionValues.ActivityType)] = "The activity type is unknown.";
        }

        DateTime startedAtUtc = WorkoutValidation.ToUtc(session.StartedAtUtc);
        DateTime endedAtUtc = WorkoutValidation.ToUtc(session.EndedAtUtc);
        TimeSpan duration = endedAtUtc - startedAtUtc;
        ValidateDuration(duration, errors);
        ValidateTargetZone(session.TargetZone, errors);

        bool intervalValid = session.SampleIntervalSeconds is >= MinimumSampleIntervalSeconds and <= MaximumSampleIntervalSeconds;
        if (!intervalValid)
        {
            errors[nameof(CardioSessionValues.SampleIntervalSeconds)] =
                $"The sample interval must be between {MinimumSampleIntervalSeconds} and {MaximumSampleIntervalSeconds} seconds.";
        }

        IReadOnlyList<int> heartRate = session.HeartRateBpm ?? [];
        ValidateHeartRate(session, heartRate, intervalValid, duration, errors);
        ValidateAverageHeartRate(session.AverageHeartRateBpm, errors);
        IReadOnlyList<int> rr = session.RrIntervalsMs ?? [];
        ValidateRrIntervals(rr, errors);

        string? sensorName = WorkoutValidation.NormalizeText(session.SensorName);
        ValidateMaximumLength(
            sensorName, MaximumSensorNameLength, nameof(CardioSessionValues.SensorName),
            $"The sensor name cannot exceed {MaximumSensorNameLength} characters.", errors);
        const decimal maximumDistanceKm = 1_000m;
        const decimal maximumPowerWatts = 3_000m;
        ValidateRange(session.DistanceKm, maximumDistanceKm, nameof(CardioSessionValues.DistanceKm), errors);
        ValidateRange(session.AveragePowerWatts, maximumPowerWatts, nameof(CardioSessionValues.AveragePowerWatts), errors);
        if (session.AveragePowerWatts is not null && CardioActivityTypes.IsKnown(session.ActivityType) &&
            !CardioActivityTypes.HasPower(session.ActivityType))
        {
            errors[nameof(CardioSessionValues.AveragePowerWatts)] = "This activity type has no power.";
        }
        ValidateIncline(session, errors);
        // Energy without method only comes from an outbox entry saved before the update: like the migration (#820).
        UnitEnergyValue energy = UnitEnergyValidation.Normalize(
            new UnitEnergyValue(session.EnergyKcal, session.EnergyMethod, session.EnergyAlgorithm),
            session.Source == CardioSessionSources.HealthKit ? UnitEnergyMethods.Imported : UnitEnergyMethods.Manual,
            errors);
        string? notes = WorkoutValidation.NormalizeText(session.Notes);
        ValidateMaximumLength(
            notes, MaximumNotesLength, nameof(CardioSessionValues.Notes),
            $"Notes cannot exceed {MaximumNotesLength} characters.", errors);
        ValidateRecovery(session, errors);

        string? templateName = WorkoutValidation.NormalizeText(session.TemplateName);
        ValidateMaximumLength(
            templateName, MaximumTemplateNameLength, nameof(CardioSessionValues.TemplateName),
            $"The template name cannot exceed {MaximumTemplateNameLength} characters.", errors);

        List<CardioPhaseValues>? phases = NormalizePhases(session.Phases, errors);
        ValidatePauses(session.Pauses, duration, errors);
        CardioSessionTrackValidation.Validate(
            session, CardioPauses.ActiveDuration(startedAtUtc, endedAtUtc, session.Pauses).TotalSeconds, errors);

        if (session.Source is not null && !CardioSessionSources.IsKnown(session.Source))
        {
            errors[nameof(CardioSessionValues.Source)] = "The source is unknown.";
        }
        string? sourceName = WorkoutValidation.NormalizeText(session.SourceName);
        ValidateMaximumLength(
            sourceName, CardioSessionSources.MaximumSourceNameLength, nameof(CardioSessionValues.SourceName),
            $"The source name cannot exceed {CardioSessionSources.MaximumSourceNameLength} characters.", errors);

        if (session.CardioBlockId == Guid.Empty)
        {
            errors[nameof(CardioSessionValues.CardioBlockId)] = "The cardio block identifier cannot be empty.";
        }
        if (session.CompletedPlanId == Guid.Empty)
        {
            errors[nameof(CardioSessionValues.CompletedPlanId)] = "The plan identifier cannot be empty.";
        }

        if (errors.Count > 0)
        {
            throw new CardioSessionValidationException(errors);
        }
        return new CardioSessionValues(
            session.SessionId,
            session.ActivityType,
            startedAtUtc,
            endedAtUtc,
            session.TargetZone,
            session.SampleIntervalSeconds,
            heartRate.ToArray(),
            rr.ToArray(),
            sensorName,
            session.DistanceKm,
            session.AveragePowerWatts,
            session.EnergyKcal,
            notes,
            session.RecoveryStartBpm,
            session.RecoveryEndBpm,
            templateName,
            phases,
            session.Source,
            sourceName,
            session.Pauses?.ToArray(),
            energy.Method,
            energy.Algorithm,
            session.AverageHeartRateBpm,
            session.TrackRecorded,
            session.ElevationGainM,
            session.ElevationLossM,
            CardioSessionTrackValidation.Normalized(session.Splits),
            CardioSessionTrackValidation.Normalized(session.BestEfforts),
            session.InclinePercent,
            session.CardioBlockId,
            session.CompletedPlanId);
    }

    /// <summary>
    /// Pauses must be ascending without overlap, satisfy 0 &lt; start &lt; end &lt;= end − start of the session, number at
    /// most <see cref="CardioPauses.MaxPauses"/>. Since no pause starts at 0, active time always remains. Null keeps the
    /// stored pauses and is not checked.
    /// </summary>
    private static void ValidatePauses(
        IReadOnlyList<CardioPauseValues>? pauses, TimeSpan duration, Dictionary<string, string> errors)
    {
        if (pauses is null || pauses.Count == 0 || duration <= TimeSpan.Zero)
        {
            return;
        }
        const string key = nameof(CardioSessionValues.Pauses);
        if (pauses.Count > CardioPauses.MaxPauses)
        {
            errors[key] = $"At most {CardioPauses.MaxPauses} pauses are allowed.";
            return;
        }
        long wallSeconds = (long)Math.Floor(duration.TotalSeconds);
        long previousEnd = 0;
        foreach (CardioPauseValues? pause in pauses)
        {
            if (pause is null || pause.StartOffsetSeconds <= 0 || pause.StartOffsetSeconds < previousEnd ||
                pause.EndOffsetSeconds <= pause.StartOffsetSeconds || pause.EndOffsetSeconds > wallSeconds)
            {
                errors[key] = "Pauses must be in order, must not overlap and must lie within the session.";
                return;
            }
            previousEnd = pause.EndOffsetSeconds;
        }
    }

    private static void ValidateDuration(TimeSpan duration, Dictionary<string, string> errors)
    {
        if (duration <= TimeSpan.Zero)
        {
            errors[nameof(CardioSessionValues.EndedAtUtc)] = "The end must be after the start.";
        }
        else if (duration > TimeSpan.FromHours(MaximumDurationHours))
        {
            errors[nameof(CardioSessionValues.EndedAtUtc)] = $"A session cannot last longer than {MaximumDurationHours} hours.";
        }
    }

    private static void ValidateTargetZone(CardioTargetZone? targetZone, Dictionary<string, string> errors)
    {
        if (targetZone is { } zone &&
            (zone.LowBpm < MinimumZoneBpm || zone.HighBpm > MaximumZoneBpm || zone.LowBpm >= zone.HighBpm))
        {
            errors[nameof(CardioSessionValues.TargetZone)] =
                $"The target zone must satisfy {MinimumZoneBpm} <= low < high <= {MaximumZoneBpm}.";
        }
    }

    private static void ValidateHeartRate(
        CardioSessionValues session,
        IReadOnlyList<int> heartRate,
        bool intervalValid,
        TimeSpan duration,
        Dictionary<string, string> errors)
    {
        if (heartRate.Any(value => value != 0 && (value < MinimumHeartRateBpm || value > MaximumHeartRateBpm)))
        {
            errors[nameof(CardioSessionValues.HeartRateBpm)] =
                $"Each heart rate must be 0 or between {MinimumHeartRateBpm} and {MaximumHeartRateBpm}.";
        }
        else if (intervalValid && duration > TimeSpan.Zero &&
                 heartRate.Count > Math.Ceiling(duration.TotalSeconds / session.SampleIntervalSeconds) + 1)
        {
            errors[nameof(CardioSessionValues.HeartRateBpm)] = "There are more heart rate values than the duration allows.";
        }
    }

    private static void ValidateAverageHeartRate(int? averageHeartRateBpm, Dictionary<string, string> errors)
    {
        if (averageHeartRateBpm is < MinimumHeartRateBpm or > MaximumHeartRateBpm)
        {
            errors[nameof(CardioSessionValues.AverageHeartRateBpm)] =
                $"The average heart rate must be between {MinimumHeartRateBpm} and {MaximumHeartRateBpm}.";
        }
    }

    private static void ValidateRrIntervals(IReadOnlyList<int> rr, Dictionary<string, string> errors)
    {
        if (rr.Count > MaximumRrIntervals)
        {
            errors[nameof(CardioSessionValues.RrIntervalsMs)] = $"At most {MaximumRrIntervals} RR intervals are allowed.";
        }
        else if (rr.Any(value => value < MinimumRrMs || value > MaximumRrMs))
        {
            errors[nameof(CardioSessionValues.RrIntervalsMs)] =
                $"Each RR interval must be between {MinimumRrMs} and {MaximumRrMs} ms.";
        }
    }

    private static void ValidateRecovery(CardioSessionValues session, Dictionary<string, string> errors)
    {
        if ((session.RecoveryStartBpm is null) != (session.RecoveryEndBpm is null))
        {
            errors[nameof(CardioSessionValues.RecoveryStartBpm)] = "Recovery start and end must be set together.";
        }
        else if (session.RecoveryStartBpm is { } recoveryStart && session.RecoveryEndBpm is { } recoveryEnd &&
                 (recoveryStart is < MinimumHeartRateBpm or > MaximumHeartRateBpm ||
                  recoveryEnd is < MinimumHeartRateBpm or > MaximumHeartRateBpm))
        {
            errors[nameof(CardioSessionValues.RecoveryStartBpm)] =
                $"Recovery heart rates must be between {MinimumHeartRateBpm} and {MaximumHeartRateBpm}.";
        }
    }

    private static void ValidateMaximumLength(
        string? value, int maximumLength, string key, string message, Dictionary<string, string> errors)
    {
        if (value?.Length > maximumLength)
        {
            errors[key] = message;
        }
    }

    private static List<CardioPhaseValues>? NormalizePhases(
        IReadOnlyList<CardioPhaseValues>? phases,
        Dictionary<string, string> errors)
    {
        if (phases is null || phases.Count == 0)
        {
            return null;
        }
        const string key = nameof(CardioSessionValues.Phases);
        if (phases.Count > MaximumPhases)
        {
            errors[key] = $"At most {MaximumPhases} phases are allowed.";
            return null;
        }

        var result = new List<CardioPhaseValues>(phases.Count);
        long previousEnd = 0;
        foreach (CardioPhaseValues phase in phases)
        {
            string? error = PhaseError(phase, previousEnd);
            if (error is not null)
            {
                errors[key] = error;
                return null;
            }
            result.Add(phase with { Name = phase.Name.Trim() });
            previousEnd = (long)phase.StartOffsetSeconds + phase.DurationSeconds;
        }
        return result;
    }

    private static string? PhaseError(CardioPhaseValues? phase, long previousEnd)
    {
        if (phase is null)
        {
            return "A phase cannot be empty.";
        }
        string name = (phase.Name ?? string.Empty).Trim();
        if (name.Length is < 1 or > MaximumPhaseNameLength)
        {
            return $"A phase name must be between 1 and {MaximumPhaseNameLength} characters.";
        }
        if (phase.DurationSeconds is < MinimumPhaseSeconds or > MaximumPhaseSeconds)
        {
            return $"A phase must last between {MinimumPhaseSeconds} and {MaximumPhaseSeconds} seconds.";
        }
        if (phase.StartOffsetSeconds < previousEnd)
        {
            return "Phases must be in order, start at 0 or later and must not overlap.";
        }
        if ((phase.LowBpm is null) != (phase.HighBpm is null) ||
            (phase.LowBpm is { } low && phase.HighBpm is { } high &&
             (low < MinimumZoneBpm || high > MaximumZoneBpm || low >= high)))
        {
            return $"A phase zone must be set together and satisfy {MinimumZoneBpm} <= low < high <= {MaximumZoneBpm}.";
        }
        return (long)phase.StartOffsetSeconds + phase.DurationSeconds > MaximumPlannedSeconds
            ? "The phases cannot exceed 4 hours in total."
            : null;
    }

    /// <summary>
    /// The average incline is 0 to <see cref="MaximumInclinePercent"/> % with at most one decimal and only on the
    /// treadmill (#937).
    /// </summary>
    private static void ValidateIncline(CardioSessionValues session, Dictionary<string, string> errors)
    {
        if (session.InclinePercent is not { } incline)
        {
            return;
        }
        const string key = nameof(CardioSessionValues.InclinePercent);
        if (CardioActivityTypes.IsKnown(session.ActivityType) && !CardioActivityTypes.HasIncline(session.ActivityType))
        {
            errors[key] = "This activity type has no incline.";
        }
        else if (incline is < 0m or > MaximumInclinePercent || decimal.Round(incline, 1) != incline)
        {
            errors[key] = $"The incline must be between 0 and {MaximumInclinePercent} % with at most one decimal.";
        }
    }

    private static void ValidateRange(decimal? value, decimal maximum, string key, Dictionary<string, string> errors)
    {
        if (value is < 0m || value > maximum)
        {
            errors[key] = $"The value must be between 0 and {maximum}.";
        }
    }
}
