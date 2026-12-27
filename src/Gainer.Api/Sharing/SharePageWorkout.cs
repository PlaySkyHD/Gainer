using System.Globalization;
using System.Text;
using Gainer.Core.Sharing;
using Gainer.Core.Training;

namespace Gainer.Api.Sharing;

/// <summary>The strength workout view: header, key figures, muscle map, set tables and the volume comparison.</summary>
internal static class SharePageWorkout
{
    private const string BodyweightReason =
        "Ohne Körpergewicht: Diese Übung bewegt einen Teil des Körpergewichts, darum stehen hier kein Volumen und kein 1RM.";

    public static void WritePage(StringBuilder html, ShareSnapshot snapshot)
    {
        SharedWorkout workout = snapshot.Workouts[0];
        string date = ShareFormat.LongDate(DateOnly.FromDateTime(workout.StartLocal)) + " · " +
            ShareFormat.Time(workout.StartLocal) + "–" + ShareFormat.Time(workout.EndLocal);
        html.Append(CultureInfo.InvariantCulture, $$"""
            <header>
            <p class="kicker">Krafttraining</p>
            <h1>{{SharePage.E(snapshot.Headline)}}</h1>
            <p class="sub">{{SharePage.E(date)}}</p>
            {{Findings(workout)}}
            </header>
            """);
        Stats(html, workout);
        WriteSections(html, workout, snapshot.Include, headingLevel: 2);
    }

    /// <summary>Up to three findings: a record, the volume against the same plan and the top muscles.</summary>
    public static string Findings(SharedWorkout workout)
    {
        var items = new List<string>();
        if (workout.Records is [var record, ..])
        {
            items.Add($"Neuer Bestwert: {RecordLabel(record.Kind)} {record.Exercise} {RecordValue(record)}");
        }

        if (workout.Comparison is { } comparison &&
            ShareWorkoutSnapshots.ChangePercent(comparison.PreviousVolumeKg, comparison.VolumeKg) is { } percent)
        {
            items.Add($"{ShareFormat.Percent(percent)} Volumen gegenüber {ShareFormat.ShortDate(DateOnly.FromDateTime(comparison.PreviousStartLocal))}");
        }

        string[] top = workout.Muscles
            .OrderByDescending(muscle => muscle.Sets)
            .Take(3)
            .Select(muscle => ShareBodyMap.Instance.Label(muscle.Key))
            .ToArray();
        if (top.Length > 0)
        {
            items.Add("Meiste Sätze: " + string.Join(", ", top));
        }

        return items.Count == 0
            ? string.Empty
            : "<ul class=\"findings\">" + string.Concat(items.Select(item => $"<li>{SharePage.E(item)}</li>")) + "</ul>";
    }

    public static void Stats(StringBuilder html, SharedWorkout workout)
    {
        string volume = workout.VolumeKg is { } kg ? ShareFormat.Kg(kg) : "keine Angabe";
        string volumeNote = "Volumen";
        if (workout.VolumeWithoutBodyweight) volumeNote = "Volumen ohne Körpergewichtsübungen";
        if (workout.Comparison is { Rows.Count: > 0 } comparison) volumeNote += ", vorher " + ShareFormat.Kg(comparison.PreviousVolumeKg);
        html.Append("<ul class=\"stats\">");
        Stat(html, ShareFormat.Minutes(workout.DurationMinutes), "Dauer");
        Stat(html, volume, volumeNote);
        Stat(html, workout.WorkingSets.ToString(System.Globalization.CultureInfo.InvariantCulture),
            workout.WarmupSets > 0 ? $"Arbeitssätze, dazu {workout.WarmupSets} Aufwärmsätze" : "Arbeitssätze");
        Stat(html, workout.Records.Count.ToString(System.Globalization.CultureInfo.InvariantCulture), "Bestwerte");
        SharePageHeartRate.Stats(html, workout);
        html.Append("</ul>");
    }

    /// <summary>
    /// The sections of one workout; on the day page they sit one heading level lower. Heart rate follows the muscle
    /// overview, as an overview of the whole workout before the exercises.
    /// </summary>
    public static void WriteSections(StringBuilder html, SharedWorkout workout, ShareLinkInclude include, int headingLevel)
    {
        string h = "h" + headingLevel;
        html.Append("<div class=\"grid\">");
        Muscles(html, workout, h);
        SharePageHeartRate.Sections(html, workout, h);
        int? interval = workout.HeartRate?.SampleIntervalSeconds;
        foreach (SharedExercise exercise in workout.Exercises)
        {
            Exercise(html, exercise, h, interval);
        }

        Comparison(html, workout.Comparison, h);
        if (include.Notes && workout.Notes is { } notes)
        {
            html.Append(CultureInfo.InvariantCulture, $"<section class=\"card wide\"><{h}>Notiz zum Training</{h}><p>{SharePage.E(notes)}</p></section>");
        }

        html.Append("</div>");
    }

    private static void Muscles(StringBuilder html, SharedWorkout workout, string h) =>
        MuscleSection(html, workout.Muscles, "Muskelübersicht", h);

    /// <summary>The interactive body map with the muscle list; the week reuses it with its own heading.</summary>
    internal static void MuscleSection(StringBuilder html, IReadOnlyList<SharedMuscle> muscles, string heading, string h)
    {
        html.Append(CultureInfo.InvariantCulture, $"<section class=\"card wide mm\"><{h}>{SharePage.E(heading)}</{h}>");
        html.Append(SharePageSvg.BodyMap(muscles));
        html.Append(SharePageSvg.Legend());
        html.Append("<p class=\"pick\" aria-live=\"polite\"></p>");
        if (muscles.Count == 0)
        {
            html.Append("<p class=\"note\">Keine Übung mit zugeordneten Muskeln.</p>");
        }
        else
        {
            html.Append("<ol class=\"muscles\">");
            foreach (SharedMuscle muscle in muscles.OrderByDescending(item => item.Sets))
            {
                string text = MuscleText(muscle);
                string exercises = string.Join(", ", muscle.Exercises.Select(item =>
                    $"{item.Name} {ShareFormat.Number(item.Sets)}{(item.Role == "secondary" ? " (Hilfsmuskel, halb)" : string.Empty)}"));
                html.Append(CultureInfo.InvariantCulture, $"<li tabindex=\"0\" data-m=\"{SharePage.E(muscle.Key)}\" data-t=\"{SharePage.E(text)}\">" +
                    $"<b>{SharePage.E(ShareBodyMap.Instance.Label(muscle.Key))}</b> " +
                    $"{SharePage.E(SetsText(muscle.Sets))} · Stufe {SharePage.E(LevelText(muscle.Level))}" +
                    $"<br><small>{SharePage.E(exercises)}</small></li>");
            }

            html.Append("</ol>");
        }

        html.Append("<p class=\"note\">Hilfsmuskeln zählen halb. Stufen wie in der App: 0, unter 4, 4–9, 10–20, über 20 Sätze.</p></section>");
    }

    /// <summary>What the map and the list announce for a muscle: name, sets, level and exercises.</summary>
    internal static string MuscleText(SharedMuscle muscle) =>
        $"{ShareBodyMap.Instance.Label(muscle.Key)}: {SetsText(muscle.Sets)}, Stufe {LevelText(muscle.Level)} · " +
        string.Join(", ", muscle.Exercises.Select(item => item.Name));

    /// <summary>
    /// An exercise card. With <paramref name="heartRateInterval" /> (the page shows heart rate) the table has the
    /// column „Puls“.
    /// </summary>
    private static void Exercise(StringBuilder html, SharedExercise exercise, string h, int? heartRateInterval)
    {
        html.Append(CultureInfo.InvariantCulture, $"<section class=\"card wide\"><{h}>{SharePage.E(exercise.Name)}</{h}>");
        html.Append("<div class=\"scroll\"><table><thead><tr><th scope=\"col\">Satz</th><th scope=\"col\">" +
            (IsTimed(exercise) ? "Leistung" : "kg × Wdh.") + "</th>" +
            "<th scope=\"col\">RIR</th><th scope=\"col\">1RM ca.</th><th scope=\"col\">Vorher</th><th scope=\"col\">Änderung</th>" +
            (heartRateInterval is null ? string.Empty : "<th scope=\"col\">Puls</th>") +
            "</tr></thead><tbody>");
        string[] labels = SetLabels(exercise.Sets);
        for (int index = 0; index < exercise.Sets.Count; index++)
        {
            SetRow(html, exercise.Sets[index], labels[index], heartRateInterval);
        }

        html.Append("</tbody></table></div>");
        var notes = new List<string>();
        if (SharePageHeartRate.SetSpacing(exercise) is { } spacing) notes.Add(spacing);
        if (exercise.VolumeKg is { } volume) notes.Add("Volumen " + ShareFormat.Kg(volume));
        if (exercise.WithoutBodyweight) notes.Add(BodyweightReason);
        if (exercise.Notes is { } note) notes.Add("Notiz: " + note);
        html.Append(string.Concat(notes.Select(item => $"<p class=\"note\">{SharePage.E(item)}</p>")));
        html.Append("</section>");
    }

    private static bool IsTimed(SharedExercise exercise) =>
        exercise.Sets.Any(set => set.DurationSeconds is not null || set.DistanceMeters is not null);

    /// <summary>Working sets are numbered, warm-ups marked; drop sets keep their number with "Drop".</summary>
    internal static string[] SetLabels(IReadOnlyList<SharedSet> sets)
    {
        int number = 0;
        return sets.Select(set => set.Type switch
        {
            "warmup" => "Aufw.",
            "dropset" => $"{++number} Drop",
            _ => (++number).ToString(System.Globalization.CultureInfo.InvariantCulture),
        }).ToArray();
    }

    private static void SetRow(StringBuilder html, SharedSet set, string label, int? heartRateInterval)
    {
        string record = set.Record ? " <span class=\"rec\">Bestwert</span>" : string.Empty;
        string rowClass = set.Type == "warmup" ? " class=\"w\"" : string.Empty;
        string rir = set.Rir is { } value ? ShareFormat.Number(value) : "–";
        string oneRepMax = set.OneRepMaxKg is { } kg ? ShareFormat.Kg(kg) : "–";
        string before = set.Previous is { } previous ? Load(previous) : "–";
        html.Append($"<tr{rowClass}><td>{SharePage.E(label)}{record}</td><td>{SharePage.E(Load(Entered(set)))}</td>" +
            $"<td>{SharePage.E(rir)}</td><td>{SharePage.E(oneRepMax)}</td><td>{SharePage.E(before)}</td>" +
            $"<td>{SharePage.E(Change(set))}</td>" +
            (heartRateInterval is { } interval ? $"<td class=\"hrc\">{SharePageHeartRate.SetCell(set, interval)}</td>" : string.Empty) +
            "</tr>");
        if (set.Notes is { } note)
        {
            string columns = heartRateInterval is null ? "6" : "7";
            html.Append(CultureInfo.InvariantCulture, $"<tr><td colspan=\"{columns}\"><small>Notiz: {SharePage.E(note)}</small></td></tr>");
        }
    }

    /// <summary>
    /// The change against the previous value: other weight (missing counts as 0) the weight difference, else the
    /// difference in distance, time or repetitions, else "gleich"; "–" when only one of both has a distance, or
    /// neither has one and only one has a duration; "neu" without a previous value and "–" for warm-ups.
    /// </summary>
    internal static string Change(SharedSet set)
    {
        if (set.Type == "warmup") return "–";
        if (set.Previous is not { } before) return "neu";
        decimal weight = (set.WeightKg ?? 0m) - (before.WeightKg ?? 0m);
        if (weight != 0m) return ShareFormat.Signed(weight, 2) + " kg";
        if ((set.DurationSeconds ?? set.DistanceMeters ?? before.DurationSeconds ?? before.DistanceMeters) is not null)
        {
            return TimedChange(set, before);
        }

        int reps = (set.Reps ?? 0) - (before.Reps ?? 0);
        return reps != 0 ? ShareFormat.Signed(reps, 0) + " Wdh." : "gleich";
    }

    private static string TimedChange(SharedSet set, SharedPreviousSet before)
    {
        if (set.DistanceMeters is null != before.DistanceMeters is null) return "–";
        int distance = (set.DistanceMeters - before.DistanceMeters) ?? 0;
        if (distance != 0) return ShareFormat.Signed(distance, 0) + " m";
        if (set.DistanceMeters is null && set.DurationSeconds is null != before.DurationSeconds is null) return "–";
        int duration = (set.DurationSeconds - before.DurationSeconds) ?? 0;
        return duration != 0 ? ShareFormat.Signed(duration, 0) + " s" : "gleich";
    }

    private static SharedPreviousSet Entered(SharedSet set) =>
        new(set.WeightKg, set.Reps, set.DurationSeconds, set.DistanceMeters);

    private static string Load(SharedPreviousSet values) => TimedSetText.Values(
        values.WeightKg is { } kg ? ShareFormat.Number(kg, 2) + " kg" : null, values.DistanceMeters, values.DurationSeconds)
        ?? Load(values.WeightKg, values.Reps);

    private static string Load(decimal? weightKg, int? reps) => (weightKg, reps) switch
    {
        ({ } kg, { } count) => $"{ShareFormat.Number(kg, 2)} kg × {count}",
        (null, { } count) => $"{count} Wdh.",
        ({ } kg, null) => ShareFormat.Number(kg, 2) + " kg",
        _ => "–",
    };

    /// <summary>
    /// The comparison has no rows when both workouts hold only timed and carry exercises or ones left out for the
    /// hidden body weight; then only the note about the body weight remains. Links created earlier hold such snapshots.
    /// </summary>
    private static void Comparison(StringBuilder html, SharedComparison? comparison, string h)
    {
        if (comparison is null || (comparison.Rows.Count == 0 && !comparison.WithoutBodyweight)) return;
        html.Append(CultureInfo.InvariantCulture, $"<section class=\"card wide\"><{h}>Volumen gegenüber dem letzten gleichen Training</{h}>");
        if (comparison.Rows.Count > 0) ComparisonTable(html, comparison);
        if (comparison.WithoutBodyweight)
        {
            html.Append("<p class=\"note\">Ohne Übungen mit Körpergewicht, weil das Körpergewicht ausgeblendet ist.</p>");
        }

        html.Append("</section>");
    }

    private static void ComparisonTable(StringBuilder html, SharedComparison comparison)
    {
        string before = ShareFormat.ShortDate(DateOnly.FromDateTime(comparison.PreviousStartLocal));
        html.Append("<div class=\"scroll\"><table><thead><tr><th scope=\"col\">Übung</th>" +
            $"<th scope=\"col\">{SharePage.E(before)}</th>" +
            "<th scope=\"col\">Heute</th><th scope=\"col\">Änderung</th></tr></thead><tbody>");
        foreach (SharedComparisonRow row in comparison.Rows)
        {
            ComparisonRow(html, row.Exercise, row.PreviousVolumeKg, row.VolumeKg);
        }

        ComparisonRow(html, "Gesamt", comparison.PreviousVolumeKg, comparison.VolumeKg);
        html.Append("</tbody></table></div>");
    }

    private static void ComparisonRow(StringBuilder html, string name, decimal? before, decimal? today)
    {
        string change = ShareWorkoutSnapshots.ChangePercent(before, today) is { } percent
            ? ShareFormat.Percent(percent)
            : "–";
        html.Append(CultureInfo.InvariantCulture, $"<tr><td>{SharePage.E(name)}</td><td>{SharePage.E(before is { } b ? ShareFormat.Kg(b) : "–")}</td>" +
            $"<td>{SharePage.E(today is { } t ? ShareFormat.Kg(t) : "–")}</td><td>{SharePage.E(change)}</td></tr>");
    }

    internal static void Stat(StringBuilder html, string value, string label) =>
        html.Append(CultureInfo.InvariantCulture, $"<li><b>{SharePage.E(value)}</b><span>{SharePage.E(label)}</span></li>");

    internal static string SetsText(decimal sets) => ShareFormat.Number(sets) + (sets == 1m ? " Satz" : " Sätze");

    internal static string LevelText(string level) => level switch
    {
        "low" => "unter 4",
        "medium" => "4–9",
        "high" => "10–20",
        "veryHigh" => "über 20",
        _ => "0",
    };

    internal static string RecordLabel(string kind) => kind switch
    {
        "oneRepMax" => "1RM",
        "maxWeight" => "Höchstes Gewicht",
        "volume" => "Volumen",
        "maxLoad" => "Höchstes Gewicht",
        "maxDuration" => "Längste Zeit",
        "maxDistance" => "Weiteste Strecke",
        _ => "Meiste Wiederholungen",
    };

    internal static string RecordValue(SharedRecord record) => record.Kind switch
    {
        "maxRepetitions" => ShareFormat.Number(record.Value, 0) + " Wdh.",
        "maxDuration" => TimedSetText.Duration((int)record.Value),
        "maxDistance" => TimedSetText.Distance((int)record.Value),
        _ => ShareFormat.Kg(record.Value),
    };
}
