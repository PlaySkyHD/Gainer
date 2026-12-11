using System.Globalization;
using System.Text;
using Gainer.Core.Sharing;
using Gainer.Core.Training;

namespace Gainer.Api.Sharing;

/// <summary>
/// Energy, set spacing and heart rate of a shared strength workout (#843). Every number comes from the snapshot, which
/// takes it from the server functions of #804 and #820; the page only formats and draws.
/// </summary>
internal static class SharePageHeartRate
{
    /// <summary>The overlay and the set areas start this many seconds before the completion (peak window of #804).</summary>
    private const int PeakWindowSeconds = 30;

    /// <summary>The overlay ends this many seconds after the completion.</summary>
    private const int OverlayAfterSeconds = 90;

    private const string Minus = "−";
    private const string Bpm = " bpm";
    private const string SvgEnd = "</svg>";

    /// <summary>The tiles „Energie“ (with its origin, „≈“ for estimates) and „Puls Ø“; each only with a value.</summary>
    public static void Stats(StringBuilder html, SharedWorkout workout)
    {
        if (workout.Energy is { } energy)
        {
            string value = (UnitEnergyMethods.IsEstimate(energy.Method) ? "≈ " : string.Empty) + ShareFormat.Kcal(energy.Kcal);
            SharePageWorkout.Stat(html, value, "Energie, " + SharePagePeriod.EnergyMethod(energy.Method));
        }

        if (workout.HeartRate is { AverageBpm: { } average } heartRate)
        {
            string label = heartRate.MaximumBpm is { } maximum ? $"Puls Ø, max. {maximum}{Bpm}" : "Puls Ø";
            SharePageWorkout.Stat(html, average + Bpm, label);
        }
    }

    /// <summary>„Satzabstand Ø 2:18“; null without a spacing.</summary>
    public static string? SetSpacing(SharedExercise exercise) => exercise.SetSpacingSeconds is { } seconds
        ? $"Satzabstand Ø {seconds / 60}:{seconds % 60:00}"
        : null;

    /// <summary>
    /// The cell of the column „Puls“: the window of the set as a small curve and the values as in the app,
    /// „98→148 · +50 · −33“ or „… · zu kurze Pause“; „–“ without values.
    /// </summary>
    public static string SetCell(SharedSet set, int intervalSeconds)
    {
        if (set.HeartRate is not { } value)
        {
            return "–";
        }

        string text = SetText(value) ?? "–";
        return MiniCurve(value, intervalSeconds) + SharePage.E(text);
    }

    /// <summary>The values of a set as in the app (workout_heart_rate_format.dart); null when none is left.</summary>
    internal static string? SetText(SharedSetHeartRate value)
    {
        var parts = new List<string>();
        if (value is { StartBpm: { } start, PeakBpm: { } peak })
        {
            parts.Add($"{start}→{peak}");
        }
        else if (value.PeakBpm is { } onlyPeak)
        {
            parts.Add(onlyPeak.ToString(CultureInfo.InvariantCulture));
        }
        else if (value.StartBpm is { } onlyStart)
        {
            parts.Add($"Start {onlyStart}");
        }

        if (value.RiseBpm is { } rise) parts.Add(Signed(rise));
        if (value.ShortRest) parts.Add("zu kurze Pause");
        else if (value.Recovery60Bpm is { } recovery) parts.Add(Signed(-recovery));
        return parts.Count == 0 ? null : string.Join(" · ", parts.Select(part => part.Replace(' ', ' ')));
    }

    /// <summary>What a screen reader says for a set: „Startpuls 98, Spitze 148, Anstieg 50, Erholung 33“.</summary>
    private static string SetLabel(SharedSetHeartRate value)
    {
        var parts = new List<string>();
        if (value.StartBpm is { } start) parts.Add($"Startpuls {start}");
        if (value.PeakBpm is { } peak) parts.Add($"Spitze {peak}");
        if (value.RiseBpm is { } rise) parts.Add($"Anstieg {Spoken(rise)}");
        if (value.ShortRest) parts.Add("Erholung: zu kurze Pause");
        else if (value.Recovery60Bpm is { } recovery) parts.Add($"Erholung {Spoken(recovery)}");
        return parts.Count == 0 ? "Puls um den Satz" : "Puls um den Satz: " + string.Join(", ", parts);
    }

    /// <summary>The window of a set (40 s before to 90 s after the completion) as a 72 × 24 curve.</summary>
    private static string MiniCurve(SharedSetHeartRate value, int intervalSeconds)
    {
        const int width = 72;
        const int height = 24;
        const int from = -ShareWorkoutHeartRates.WindowBeforeSeconds;
        const int to = ShareWorkoutHeartRates.WindowAfterSeconds;
        (int Low, int High) range = Range([value.Window]);
        string path = Line(value.Window, value.WindowOffsetSeconds, intervalSeconds, from, to,
            seconds => (decimal)(seconds - from) / (to - from) * width,
            bpm => Scale(bpm, range, height, 2));
        return $"<svg class=\"mini\" viewBox=\"0 0 {width} {height}\" role=\"img\" aria-label=\"{SharePage.E(SetLabel(value))}\">" +
            $"<line class=\"gl\" x1=\"{N((decimal)-from / (to - from) * width)}\" y1=\"0\" x2=\"{N((decimal)-from / (to - from) * width)}\" y2=\"{height}\"/>" +
            (path.Length == 0 ? string.Empty : $"<path class=\"hl\" d=\"{path}\"/>") + SvgEnd;
    }

    /// <summary>The three sections with heart rate: the whole workout, the highest set and the recovery per exercise.</summary>
    public static void Sections(StringBuilder html, SharedWorkout workout, string h)
    {
        if (workout.HeartRate is not { } heartRate)
        {
            return;
        }

        WholeWorkout(html, workout, heartRate, h);
        HighestSet(html, workout, heartRate, h);
        Recovery(html, workout, h);
    }

    private static void WholeWorkout(StringBuilder html, SharedWorkout workout, SharedWorkoutHeartRate heartRate, string h)
    {
        html.Append(CultureInfo.InvariantCulture, $"<section class=\"card wide\"><{h}>Puls über das ganze Training</{h}>");
        html.Append(CurveChart(workout, heartRate));
        string source = $"{heartRate.SampleIntervalSeconds}-s-Werte";
        if (heartRate.SensorName is { } sensor) source = $"Gemessen mit {sensor} · {source}";
        html.Append(CultureInfo.InvariantCulture, $"<p class=\"note\">{SharePage.E(source)}</p>");
        html.Append("<p class=\"note\">Die Flächen zeigen die 30 s vor dem Abhaken jedes Arbeitssatzes, kräftiger der Satz mit Bestwert.</p>");
        html.Append("</section>");
    }

    /// <summary>The curve with gaps where there is no value, the sets as areas and a minute axis.</summary>
    private static string CurveChart(SharedWorkout workout, SharedWorkoutHeartRate heartRate)
    {
        const int width = 640;
        const int height = 200;
        const int left = 34;
        const int right = 8;
        const int top = 10;
        const int bottom = 24;
        SharedHeartRateCurve curve = heartRate.Curve;
        int total = Math.Max(curve.Bpm.Count * curve.IntervalSeconds, 1);
        (int Low, int High) range = Range([curve.Bpm]);
        decimal X(int seconds) => left + (width - left - right) * (decimal)Math.Clamp(seconds, 0, total) / total;
        decimal Y(int bpm) => Scale(bpm, range, height - bottom, top);

        string label = $"Puls über das Training: Ø {heartRate.AverageBpm}{Bpm}" +
            (heartRate.MaximumBpm is { } maximum ? $", max. {maximum}{Bpm}" : string.Empty) +
            ", " + ShareFormat.Minutes(workout.DurationMinutes);
        var svg = new StringBuilder();
        svg.Append(CultureInfo.InvariantCulture, $"<svg class=\"chart\" viewBox=\"0 0 {width} {height}\" role=\"img\" aria-label=\"{SharePage.E(label)}\">");
        SetAreas(svg, workout, X, top, height - bottom);
        foreach (int bpm in new[] { range.Low, range.High })
        {
            svg.Append(CultureInfo.InvariantCulture, $"<line class=\"gl\" x1=\"{left}\" y1=\"{N(Y(bpm))}\" x2=\"{width - right}\" y2=\"{N(Y(bpm))}\"/>");
            svg.Append(CultureInfo.InvariantCulture, $"<text class=\"axis\" x=\"{left - 4}\" y=\"{N(Y(bpm) + 4m)}\" text-anchor=\"end\">{bpm}</text>");
        }

        int step = total switch
        {
            <= 1800 => 5,
            <= 5400 => 15,
            _ => 30,
        };
        for (int minute = 0; minute * 60 <= total; minute += step)
        {
            svg.Append(CultureInfo.InvariantCulture, $"<text class=\"axis\" x=\"{N(Math.Clamp(X(minute * 60), left + 8, width - right - 8))}\" y=\"{height - 6}\" text-anchor=\"middle\">{minute}</text>");
        }

        string path = Line(curve.Bpm, 0, curve.IntervalSeconds, 0, total, X, Y);
        if (path.Length > 0) svg.Append(CultureInfo.InvariantCulture, $"<path class=\"hl\" d=\"{path}\"/>");
        return svg.Append(SvgEnd).ToString();
    }

    private static void SetAreas(StringBuilder svg, SharedWorkout workout, Func<int, decimal> x, int top, int bottom)
    {
        foreach (SharedExercise exercise in workout.Exercises)
        {
            string[] labels = SharePageWorkout.SetLabels(exercise.Sets);
            for (int index = 0; index < exercise.Sets.Count; index++)
            {
                SharedSet set = exercise.Sets[index];
                if (set.HeartRate is not { } value) continue;
                decimal from = x(value.CompletedSecond - PeakWindowSeconds);
                decimal to = Math.Max(x(value.CompletedSecond), from + 1m);
                string css = set.Record ? "hs r" : "hs";
                svg.Append(CultureInfo.InvariantCulture, $"<rect class=\"{css}\" x=\"{N(from)}\" y=\"{top}\" width=\"{N(to - from)}\" height=\"{bottom - top}\">" +
                    $"<title>{SharePage.E($"{exercise.Name}, Satz {labels[index]}")}</title></rect>");
            }
        }
    }

    /// <summary>
    /// „Satz n in &lt;Übung&gt; trieb den Puls am höchsten: a → b bpm“ with the working sets of that exercise laid over
    /// each other from 30 s before to 90 s after the completion; the named set is drawn stronger.
    /// </summary>
    private static void HighestSet(StringBuilder html, SharedWorkout workout, SharedWorkoutHeartRate heartRate, string h)
    {
        if (heartRate.Peak is not { } peak ||
            workout.Exercises.ElementAtOrDefault(peak.Exercise) is not { } exercise ||
            exercise.Sets.ElementAtOrDefault(peak.Set)?.HeartRate is not { } highest)
        {
            return;
        }

        string[] labels = SharePageWorkout.SetLabels(exercise.Sets);
        string values = highest.StartBpm is { } start ? $"{start} → {highest.PeakBpm}{Bpm}" : $"{highest.PeakBpm}{Bpm}";
        string heading = $"Satz {labels[peak.Set]} in {exercise.Name} trieb den Puls am höchsten: {values}";
        html.Append(CultureInfo.InvariantCulture, $"<section class=\"card wide\"><{h}>{SharePage.E(heading)}</{h}>");
        html.Append(Overlay(exercise, labels, peak.Set, heartRate.SampleIntervalSeconds));
        html.Append("<ul class=\"rows wrap\">");
        for (int index = 0; index < exercise.Sets.Count; index++)
        {
            if (exercise.Sets[index].HeartRate is { } value)
            {
                html.Append(CultureInfo.InvariantCulture, $"<li><span>{SharePage.E($"Satz {labels[index]}")}</span><span>{SharePage.E(StartAndPeak(value))}</span></li>");
            }
        }

        html.Append("</ul><p class=\"note\">Gainer kennt nur den Zeitpunkt des Abhakens, nicht den Satzbeginn. Die Kurven beginnen 30 s davor; dort liegt das Spitzenfenster aus der Satzauswertung.</p></section>");
    }

    private static string StartAndPeak(SharedSetHeartRate value)
    {
        var parts = new List<string>();
        if (value.StartBpm is { } start) parts.Add($"Start {start}{Bpm}");
        if (value.PeakBpm is { } peak) parts.Add($"Spitze {peak}{Bpm}");
        return parts.Count == 0 ? "keine Pulswerte" : string.Join(", ", parts);
    }

    private static string Overlay(SharedExercise exercise, string[] labels, int highlighted, int intervalSeconds)
    {
        const int width = 640;
        const int height = 200;
        const int left = 34;
        const int right = 8;
        const int top = 10;
        const int bottom = 24;
        const int from = -PeakWindowSeconds;
        const int to = OverlayAfterSeconds;
        (int Index, SharedSetHeartRate Value)[] sets = exercise.Sets
            .Select((set, index) => (index, set.HeartRate))
            .Where(item => item.HeartRate is not null)
            .Select(item => (item.index, item.HeartRate!))
            .ToArray();
        (int Low, int High) range = Range(sets.Select(item => item.Value.Window).ToArray());
        static decimal X(int seconds) => left + (width - left - right) * (decimal)(seconds - from) / (to - from);
        decimal Y(int bpm) => Scale(bpm, range, height - bottom, top);

        string label = $"Puls um die Sätze von {exercise.Name}, 30 s vor bis 90 s nach dem Abhaken: " +
            string.Join("; ", sets.Select(item => $"Satz {labels[item.Index]} {StartAndPeak(item.Value)}"));
        var svg = new StringBuilder();
        svg.Append(CultureInfo.InvariantCulture, $"<svg class=\"chart\" viewBox=\"0 0 {width} {height}\" role=\"img\" aria-label=\"{SharePage.E(label)}\">");
        svg.Append(CultureInfo.InvariantCulture, $"<rect class=\"hs\" x=\"{N(X(from))}\" y=\"{top}\" width=\"{N(X(0) - X(from))}\" height=\"{height - top - bottom}\"/>");
        foreach (int bpm in new[] { range.Low, range.High })
        {
            svg.Append(CultureInfo.InvariantCulture, $"<line class=\"gl\" x1=\"{left}\" y1=\"{N(Y(bpm))}\" x2=\"{width - right}\" y2=\"{N(Y(bpm))}\"/>");
            svg.Append(CultureInfo.InvariantCulture, $"<text class=\"axis\" x=\"{left - 4}\" y=\"{N(Y(bpm) + 4m)}\" text-anchor=\"end\">{bpm}</text>");
        }

        foreach (int second in new[] { -30, 0, 30, 60, 90 })
        {
            string text = second switch { 0 => "Abhaken", < 0 => $"{Minus}{-second} s", _ => $"+{second} s" };
            svg.Append(CultureInfo.InvariantCulture, $"<text class=\"axis\" x=\"{N(Math.Clamp(X(second), left + 16, width - right - 16))}\" y=\"{height - 6}\" text-anchor=\"middle\">{text}</text>");
        }

        foreach ((int index, SharedSetHeartRate value) in sets.OrderBy(item => item.Index == highlighted))
        {
            string path = Line(value.Window, value.WindowOffsetSeconds, intervalSeconds, from, to, X, Y);
            if (path.Length == 0) continue;
            string css = index == highlighted ? "ol hi" : "ol";
            svg.Append(CultureInfo.InvariantCulture, $"<path class=\"{css}\" d=\"{path}\"><title>{SharePage.E($"Satz {labels[index]}")}</title></path>");
        }

        return svg.Append(SvgEnd).ToString();
    }

    /// <summary>„Spitze Ø 142 bpm · Abfall nach 60 s Ø 31 bpm“ for every exercise with values.</summary>
    private static void Recovery(StringBuilder html, SharedWorkout workout, string h)
    {
        SharedExercise[] exercises = workout.Exercises.Where(exercise => exercise.HeartRate is not null).ToArray();
        if (exercises.Length == 0)
        {
            return;
        }

        html.Append(CultureInfo.InvariantCulture, $"<section class=\"card wide\"><{h}>Erholung je Übung</{h}><ul class=\"rows wrap\">");
        foreach (SharedExercise exercise in exercises)
        {
            SharedExerciseHeartRate value = exercise.HeartRate!;
            var parts = new List<string>();
            if (value.AveragePeakBpm is { } peak) parts.Add($"Spitze Ø {peak}{Bpm}");
            if (value.AverageRecovery60Bpm is { } recovery) parts.Add($"Abfall nach 60 s Ø {Spoken(recovery)}{Bpm}");
            html.Append(CultureInfo.InvariantCulture, $"<li><span>{SharePage.E(exercise.Name)}</span><span>{SharePage.E(string.Join(" · ", parts))}</span></li>");
        }

        html.Append("</ul><p class=\"note\">Sätze, nach denen der nächste vor 60 s abgehakt wurde, zählen beim Abfall nicht.</p></section>");
    }

    /// <summary>
    /// A path through the values above 0 between <paramref name="from" /> and <paramref name="to" /> seconds; a value of
    /// 0 (no signal) breaks the line. The first value lies at <paramref name="offsetSeconds" />.
    /// </summary>
    internal static string Line(
        IReadOnlyList<int> values,
        int offsetSeconds,
        int intervalSeconds,
        int from,
        int to,
        Func<int, decimal> x,
        Func<int, decimal> y)
    {
        var path = new StringBuilder();
        bool open = false;
        for (int index = 0; index < values.Count; index++)
        {
            int second = offsetSeconds + index * intervalSeconds;
            if (values[index] <= 0 || second < from || second > to)
            {
                open = false;
                continue;
            }

            path.Append(path.Length == 0 ? string.Empty : " ").Append(open ? 'L' : 'M')
                .Append(N(x(second))).Append(' ').Append(N(y(values[index])));
            open = true;
        }

        return path.ToString();
    }

    /// <summary>The bpm range of all values above 0, widened to whole tens with room; 60–180 without a value.</summary>
    internal static (int Low, int High) Range(IReadOnlyList<IReadOnlyList<int>> series)
    {
        int[] values = series.SelectMany(item => item).Where(bpm => bpm > 0).ToArray();
        if (values.Length == 0)
        {
            return (60, 180);
        }

        int low = (int)Math.Floor((values.Min() - 5) / 10.0) * 10;
        int high = (int)Math.Ceiling((values.Max() + 5) / 10.0) * 10;
        return (Math.Max(low, 0), high);
    }

    /// <summary>The y position of <paramref name="bpm" />: <paramref name="low" /> at the range's low end.</summary>
    internal static decimal Scale(int bpm, (int Low, int High) range, decimal low, decimal high) =>
        low + (high - low) * (bpm - range.Low) / Math.Max(range.High - range.Low, 1);

    /// <summary>„+50“, „−5“, „0“ with the typographic minus.</summary>
    private static string Signed(int value) => value switch
    {
        < 0 => Minus + (-value).ToString(CultureInfo.InvariantCulture),
        > 0 => "+" + value.ToString(CultureInfo.InvariantCulture),
        _ => "0",
    };

    /// <summary>„50“, „−5“.</summary>
    private static string Spoken(int value) => value < 0
        ? Minus + (-value).ToString(CultureInfo.InvariantCulture)
        : value.ToString(CultureInfo.InvariantCulture);

    internal static string N(decimal value) =>
        decimal.Round(value, 1, MidpointRounding.AwayFromZero).ToString("0.#", CultureInfo.InvariantCulture);
}
