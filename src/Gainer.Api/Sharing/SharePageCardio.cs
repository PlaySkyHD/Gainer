using System.Globalization;
using System.Text;
using Gainer.Core.Sharing;
using Gainer.Core.Training;

namespace Gainer.Api.Sharing;

/// <summary>
/// The cardio session view (#844): header, key figures, the route as a line without a map, splits, elevation profile,
/// best efforts, heart rate and note. Every number comes from the snapshot; the page only formats and draws.
/// </summary>
internal static class SharePageCardio
{
    /// <summary>Note under the route; start and finish are always hidden.</summary>
    public const string HiddenNote = "Start und Ziel sind auf 200 m verdeckt. Ohne Karte, nur der Verlauf.";

    /// <summary>Shown instead of the line when no part of the route lies outside the hidden areas.</summary>
    public const string AllHiddenNote = "Die Strecke liegt ganz im verdeckten Bereich um Start und Ziel.";

    public const string LegendText = "Farbe der Linie: langsamer bis schneller";

    private const string Bpm = " bpm";
    private const string Dash = "–";
    private const string Minus = "−";
    private const string SvgEnd = "</svg>";
    private const string SectionEnd = "</section>";

    /// <summary>
    /// „Laufen über 10 km mit neuer Bestzeit über 5 km“, „Laufen über 10 km in 52:10 min“, without a distance
    /// „Rudergerät, 30 min“.
    /// </summary>
    public static string Headline(SharedCardioSession session)
    {
        ArgumentNullException.ThrowIfNull(session);
        if (session.DistanceKm is not > 0m)
        {
            return $"{session.Activity}, {ShareFormat.Minutes(session.ActiveSeconds / 60)}";
        }

        string distance = Km(session.DistanceKm.Value);
        return NewBest(session) is { } best
            ? $"{session.Activity} über {distance} mit neuer Bestzeit über {EffortName(best.DistanceM)}"
            : $"{session.Activity} über {distance} in {Duration(session.ActiveSeconds)}";
    }

    public static void WritePage(StringBuilder html, ShareSnapshot snapshot)
    {
        SharedCardioSession session = snapshot.Cardio!;
        string date = ShareFormat.LongDate(DateOnly.FromDateTime(session.StartLocal)) + " · " +
            ShareFormat.Time(session.StartLocal) + "–" + ShareFormat.Time(session.EndLocal);
        html.Append(CultureInfo.InvariantCulture, $$"""
            <header>
            <p class="kicker">Cardio · {{SharePage.E(session.Activity)}}</p>
            <h1>{{SharePage.E(snapshot.Headline)}}</h1>
            <p class="sub">{{SharePage.E(date)}}</p>
            {{Findings(session)}}
            </header>
            """);
        Stats(html, session);
        html.Append("<div class=\"grid\">");
        if (session.Route is { } route) Route(html, session, route);
        if (session.Splits.Count > 0) Splits(html, session);
        if (session.Elevation is { } elevation) Elevation(html, session, elevation);
        if (session.BestEfforts.Count > 0) BestEfforts(html, session);
        if (session.HeartRate?.Curve is not null) HeartRate(html, session.HeartRate);
        if (session.Notes is { } notes) html.Append(CultureInfo.InvariantCulture, $"<section class=\"card\"><h2>Notiz</h2><p>{SharePage.E(notes)}</p>{SectionEnd}");
        html.Append("</div>");
    }

    /// <summary>True for activity types whose tempo is a speed in km/h.</summary>
    public static bool IsCycling(string activityType) =>
        activityType is CardioActivityTypes.OutdoorCycling or CardioActivityTypes.IndoorCycling;

    /// <summary>The longest new best effort; null without one.</summary>
    private static SharedBestEffort? NewBest(SharedCardioSession session) =>
        session.BestEfforts.Where(effort => effort.IsPersonalBest).MaxBy(effort => effort.DistanceM);

    /// <summary>The fastest full kilometre, the first on a tie; null without one (cardio_detail_track.dart).</summary>
    private static SharedSplit? Fastest(IReadOnlyList<SharedSplit> splits)
    {
        SharedSplit? fastest = null;
        foreach (SharedSplit split in splits)
        {
            if (split.DistanceM != 1000 || split.ActiveSeconds <= 0) continue;
            if (fastest is null || split.ActiveSeconds < fastest.ActiveSeconds) fastest = split;
        }

        return fastest;
    }

    /// <summary>A new best effort, the fastest of at least two full kilometres and the ascent.</summary>
    private static string Findings(SharedCardioSession session)
    {
        var items = new List<string>();
        if (NewBest(session) is { } best)
        {
            items.Add($"Neue Bestzeit über {EffortName(best.DistanceM)}: {Clock(best.Seconds)}");
        }

        if (session.Splits.Count(split => split.DistanceM == 1000) >= 2 && Fastest(session.Splits) is { } fastest)
        {
            items.Add($"Schnellster Kilometer: km {fastest.Index} mit {Tempo(fastest.DistanceM, fastest.ActiveSeconds, session.ActivityType)}");
        }

        if (session.ElevationGainM is { } gain && gain > 0)
        {
            items.Add($"{ShareFormat.Number(gain, 0)} m Anstieg");
        }

        return items.Count == 0
            ? string.Empty
            : "<ul class=\"findings\">" + string.Concat(items.Select(item => $"<li>{SharePage.E(item)}</li>")) + "</ul>";
    }

    private static void Stats(StringBuilder html, SharedCardioSession session)
    {
        html.Append("<ul class=\"stats\">");
        if (session.DistanceKm is > 0m and var km)
        {
            SharePageWorkout.Stat(html, Km(km), session.DistanceFromGps ? "Distanz · GPS" : "Distanz");
        }

        SharePageWorkout.Stat(html, Duration(session.ActiveSeconds), "Aktive Zeit");
        if (session.DistanceKm is > 0m && session.ActiveSeconds > 0)
        {
            int meters = (int)Math.Round(session.DistanceKm.Value * 1000, MidpointRounding.AwayFromZero);
            SharePageWorkout.Stat(html, Tempo(meters, session.ActiveSeconds, session.ActivityType), "Tempo Ø");
        }

        if (session.ElevationGainM is { } gain) SharePageWorkout.Stat(html, ShareFormat.Number(gain, 0) + " m", "Anstieg");
        if (session.Energy is { } energy)
        {
            string value = (UnitEnergyMethods.IsEstimate(energy.Method) ? "≈ " : string.Empty) + ShareFormat.Kcal(energy.Kcal);
            SharePageWorkout.Stat(html, value, "Energie, " + SharePagePeriod.EnergyMethod(energy.Method));
        }

        if (session.HeartRate is { AverageBpm: { } average } heartRate)
        {
            string label = heartRate.MaximumBpm is { } maximum ? $"Puls Ø, max. {maximum}{Bpm}" : "Puls Ø";
            SharePageWorkout.Stat(html, average + Bpm, label);
        }

        html.Append("</ul>");
    }

    /// <summary>The route as coloured lines, the kilometre marks and the legend; a note when all of it is hidden.</summary>
    private static void Route(StringBuilder html, SharedCardioSession session, SharedRoute route)
    {
        html.Append("<section class=\"card wide\"><h2>Strecke</h2>");
        if (route.Pieces.Count == 0)
        {
            html.Append(CultureInfo.InvariantCulture, $"<p class=\"note\">{SharePage.E(AllHiddenNote)}</p>{SectionEnd}");
            return;
        }

        html.Append(RouteChart(session, route));
        html.Append(CultureInfo.InvariantCulture, $"<p class=\"note\">{SharePage.E(LegendText)}</p>");
        html.Append("<svg class=\"tbar\" viewBox=\"0 0 100 6\" preserveAspectRatio=\"none\" aria-hidden=\"true\">");
        for (int step = 0; step < ShareCardioRoute.TempoSteps; step++)
        {
            html.Append(CultureInfo.InvariantCulture, $"<rect class=\"tf{step}\" x=\"{step * 20}\" y=\"0\" width=\"20\" height=\"6\"/>");
        }

        html.Append(SvgEnd).Append(CultureInfo.InvariantCulture, $"<p class=\"note\">{SharePage.E(HiddenNote)}</p>").Append(SectionEnd);
    }

    private static string RouteChart(SharedCardioSession session, SharedRoute route)
    {
        const decimal width = 640m;
        const decimal maxHeight = 480m;
        const decimal pad = 16m;
        decimal routeWidth = Math.Max(route.WidthM, 1);
        decimal routeHeight = Math.Max(route.HeightM, 1);
        decimal scale = Math.Min((width - 2 * pad) / routeWidth, (maxHeight - 2 * pad) / routeHeight);
        decimal height = Math.Ceiling(routeHeight * scale + 2 * pad);
        decimal left = (width - routeWidth * scale) / 2;
        string X(int x) => N(left + x * scale);
        string Y(int y) => N(pad + (routeHeight - y) * scale);

        string label = "Strecke" + (session.DistanceKm is > 0m and var km ? " über " + Km(km) : string.Empty) +
            " ohne Kartenhintergrund, gefärbt nach Tempo; Start und Ziel sind auf 200 m verdeckt";
        var svg = new StringBuilder();
        svg.Append(CultureInfo.InvariantCulture, $"<svg class=\"chart\" viewBox=\"0 0 {N(width)} {N(height)}\" role=\"img\" aria-label=\"{SharePage.E(label)}\">");
        foreach (SharedRoutePiece piece in route.Pieces)
        {
            int index = 1;
            while (index < piece.X.Count)
            {
                int step = piece.Tempo[index];
                var points = new StringBuilder().Append(X(piece.X[index - 1])).Append(',').Append(Y(piece.Y[index - 1]));
                while (index < piece.X.Count && piece.Tempo[index] == step)
                {
                    points.Append(' ').Append(X(piece.X[index])).Append(',').Append(Y(piece.Y[index]));
                    index++;
                }

                svg.Append(CultureInfo.InvariantCulture, $"<polyline class=\"rt t{step}\" points=\"{points}\"/>");
            }
        }

        foreach (SharedRouteMarker marker in route.Markers)
        {
            svg.Append(CultureInfo.InvariantCulture, $"<circle class=\"km\" cx=\"{X(marker.X)}\" cy=\"{Y(marker.Y)}\" r=\"9\"/>");
            svg.Append(CultureInfo.InvariantCulture, $"<text class=\"kt\" x=\"{X(marker.X)}\" y=\"{N(pad + (routeHeight - marker.Y) * scale + 3.5m)}\" text-anchor=\"middle\">{marker.Kilometer}</text>");
        }

        return svg.Append(SvgEnd).ToString();
    }

    /// <summary>The splits as in the app's detail: kilometre, tempo, ascent and descent, heart rate with heart rate.</summary>
    private static void Splits(StringBuilder html, SharedCardioSession session)
    {
        bool cycling = IsCycling(session.ActivityType);
        bool heartRate = session.Splits.Any(split => split.AverageBpm is not null);
        SharedSplit? fastest = Fastest(session.Splits);
        html.Append("<section class=\"card\"><h2>Splits</h2><div class=\"scroll\"><table><thead><tr><th>km</th>");
        html.Append(cycling ? "<th>km/h</th>" : "<th>Tempo</th>").Append("<th>Höhe</th>");
        if (heartRate) html.Append("<th>Puls</th>");
        html.Append("</tr></thead><tbody>");
        foreach (SharedSplit split in session.Splits)
        {
            SplitRow(html, split, (cycling, heartRate), ReferenceEquals(split, fastest));
        }

        html.Append("</tbody></table></div>");
        if (fastest is not null) html.Append("<p class=\"note\">Hervorgehoben: der schnellste volle Kilometer.</p>");
        html.Append(SectionEnd);
    }

    /// <summary>One split: kilometre (or the distance of the rest), tempo, ascent and descent, heart rate if shown.</summary>
    private static void SplitRow(StringBuilder html, SharedSplit split, (bool Cycling, bool HeartRate) columns, bool fastest)
    {
        string kilometer = split.DistanceM == 1000
            ? split.Index.ToString(CultureInfo.InvariantCulture)
            : ShareFormat.Number(split.DistanceM / 1000m, 2);
        string tempo = split.ActiveSeconds > 0 && split.DistanceM > 0
            ? TempoValue(split.DistanceM, split.ActiveSeconds, columns.Cycling)
            : Dash;
        html.Append(fastest ? "<tr class=\"best\">" : "<tr>")
            .Append(CultureInfo.InvariantCulture, $"<td>{SharePage.E(kilometer)}</td><td>{SharePage.E(tempo)}</td><td>{SharePage.E(Climb(split))}</td>");
        if (columns.HeartRate) html.Append(CultureInfo.InvariantCulture, $"<td>{(split.AverageBpm is { } bpm ? bpm + Bpm : Dash)}</td>");
        html.Append("</tr>");
    }

    private static string Climb(SharedSplit split) => split.ElevationGainM is null && split.ElevationLossM is null
        ? Dash
        : $"+{split.ElevationGainM ?? 0} / {Minus}{split.ElevationLossM ?? 0} m";

    /// <summary>Smoothed altitude over the distance as an area with the lowest and highest altitude.</summary>
    private static void Elevation(StringBuilder html, SharedCardioSession session, SharedElevationProfile profile)
    {
        const int width = 640;
        const int height = 180;
        const int left = 40;
        const int right = 8;
        const int top = 10;
        const int bottom = 24;
        if (profile.DistanceM.Count < 2) return;
        int total = Math.Max(profile.DistanceM[^1], 1);
        int low = profile.AltitudeDm.Min();
        int high = Math.Max(profile.AltitudeDm.Max(), low + 10);
        decimal X(int meters) => left + (width - left - right) * (decimal)meters / total;
        decimal Y(int decimetres) => height - bottom - (height - bottom - top) * (decimal)(decimetres - low) / (high - low);

        string range = $"{Meters(low)}–{Meters(high)} m";
        var path = new StringBuilder().Append(CultureInfo.InvariantCulture, $"M{N(X(profile.DistanceM[0]))} {height - bottom}");
        for (int index = 0; index < profile.DistanceM.Count; index++)
        {
            path.Append(CultureInfo.InvariantCulture, $" L{N(X(profile.DistanceM[index]))} {N(Y(profile.AltitudeDm[index]))}");
        }

        path.Append(CultureInfo.InvariantCulture, $" L{N(X(profile.DistanceM[^1]))} {height - bottom} Z");
        html.Append("<section class=\"card\"><h2>Höhenprofil</h2>");
        html.Append(CultureInfo.InvariantCulture, $"<svg class=\"chart\" viewBox=\"0 0 {width} {height}\" role=\"img\" aria-label=\"{SharePage.E($"Höhenprofil über {Km(total / 1000m)}, {range}")}\">");
        html.Append(CultureInfo.InvariantCulture, $"<path class=\"elev\" d=\"{path}\"/>");
        html.Append(CultureInfo.InvariantCulture, $"<text class=\"axis\" x=\"{left - 4}\" y=\"{top + 8}\" text-anchor=\"end\">{Meters(high)}</text>");
        html.Append(CultureInfo.InvariantCulture, $"<text class=\"axis\" x=\"{left - 4}\" y=\"{height - bottom}\" text-anchor=\"end\">{Meters(low)}</text>");
        html.Append(CultureInfo.InvariantCulture, $"<text class=\"axis\" x=\"{left}\" y=\"{height - 6}\">0 km</text>");
        html.Append(CultureInfo.InvariantCulture, $"<text class=\"axis\" x=\"{width - right}\" y=\"{height - 6}\" text-anchor=\"end\">{SharePage.E(Km(total / 1000m))}</text>");
        html.Append(SvgEnd);
        string climb = $"Anstieg {session.ElevationGainM?.ToString(CultureInfo.InvariantCulture) ?? Dash} m · " +
            $"Abstieg {session.ElevationLossM?.ToString(CultureInfo.InvariantCulture) ?? Dash} m";
        html.Append(CultureInfo.InvariantCulture, $"<p class=\"note\">{SharePage.E(climb)}</p>").Append(SectionEnd);
    }

    private static void BestEfforts(StringBuilder html, SharedCardioSession session)
    {
        html.Append("<section class=\"card\"><h2>Bestzeiten</h2><ul class=\"rows\">");
        foreach (SharedBestEffort effort in session.BestEfforts.OrderBy(effort => effort.DistanceM))
        {
            string time = SharePage.E(Clock(effort.Seconds)) +
                (effort.IsPersonalBest ? " <span class=\"rec\">Neue Bestzeit</span>" : string.Empty);
            html.Append(CultureInfo.InvariantCulture, $"<li><span>{SharePage.E(EffortName(effort.DistanceM))}</span><span>{time}</span></li>");
        }

        html.Append("</ul>").Append(SectionEnd);
    }

    /// <summary>The curve over the active time with the target band or the phases and the time in the target.</summary>
    private static void HeartRate(StringBuilder html, SharedCardioHeartRate heartRate)
    {
        html.Append("<section class=\"card wide\"><h2>Puls</h2>").Append(HeartRateChart(heartRate));
        if (heartRate.TimeInZoneSeconds is { } inZone && heartRate.ZoneShare is { } share)
        {
            string percent = ShareFormat.Number(share * 100, 0);
            html.Append(CultureInfo.InvariantCulture, $"<p class=\"note\">Im Zielbereich: {SharePage.E(Clock(inZone))} · {percent} %</p>");
        }

        if (heartRate.SensorName is { } sensor) html.Append(CultureInfo.InvariantCulture, $"<p class=\"note\">Gemessen mit {SharePage.E(sensor)}</p>");
        html.Append(SectionEnd);
    }

    private static string HeartRateChart(SharedCardioHeartRate heartRate)
    {
        const int width = 640;
        const int height = 200;
        const int left = 34;
        const int right = 8;
        const int top = 10;
        const int bottom = 24;
        SharedHeartRateCurve curve = heartRate.Curve!;
        int total = Math.Max(curve.Bpm.Count * curve.IntervalSeconds, 1);
        (int Low, int High) range = SharePageHeartRate.Range([Bounds(heartRate, curve)]);
        decimal X(int seconds) => left + (width - left - right) * (decimal)Math.Clamp(seconds, 0, total) / total;
        decimal Y(int bpm) => SharePageHeartRate.Scale(Math.Clamp(bpm, range.Low, range.High), range, height - bottom, top);

        string label = $"Puls über die aktive Zeit: Ø {heartRate.AverageBpm}{Bpm}" +
            (heartRate.MaximumBpm is { } maximum ? $", max. {maximum}{Bpm}" : string.Empty);
        var svg = new StringBuilder();
        svg.Append(CultureInfo.InvariantCulture, $"<svg class=\"chart\" viewBox=\"0 0 {width} {height}\" role=\"img\" aria-label=\"{SharePage.E(label)}\">");
        Bands(svg, heartRate, total, X, Y);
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

        string path = SharePageHeartRate.Line(curve.Bpm, 0, curve.IntervalSeconds, 0, total, X, Y);
        if (path.Length > 0) svg.Append(CultureInfo.InvariantCulture, $"<path class=\"hl\" d=\"{path}\"/>");
        return svg.Append(SvgEnd).ToString();
    }

    /// <summary>The curve's values and the limits of the target zone and of every phase, for the value range.</summary>
    private static List<int> Bounds(SharedCardioHeartRate heartRate, SharedHeartRateCurve curve)
    {
        List<int> bounds = [.. curve.Bpm];
        if (heartRate.TargetZone is { } zone) bounds.AddRange([zone.LowBpm, zone.HighBpm]);
        foreach (SharedPhase phase in heartRate.Phases ?? [])
        {
            if (phase.LowBpm is { } low) bounds.Add(low);
            if (phase.HighBpm is { } high) bounds.Add(high);
        }

        return bounds;
    }

    /// <summary>The target zone over the whole time, or each phase with both limits over its own time.</summary>
    private static void Bands(StringBuilder svg, SharedCardioHeartRate heartRate, int total, Func<int, decimal> x, Func<int, decimal> y)
    {
        if (heartRate.TargetZone is { } target) svg.Append(Band(x(0), x(total), y(target.HighBpm), y(target.LowBpm), null));
        foreach (SharedPhase phase in heartRate.Phases ?? [])
        {
            if (phase.LowBpm is not { } low || phase.HighBpm is not { } high) continue;
            svg.Append(Band(x(phase.StartSeconds), x(phase.StartSeconds + phase.DurationSeconds), y(high), y(low), phase.Name));
        }
    }

    private static string Band(decimal from, decimal to, decimal top, decimal bottom, string? name)
    {
        string title = name is null ? string.Empty : $"<title>{SharePage.E(name)}</title>";
        return $"<rect class=\"band\" x=\"{N(from)}\" y=\"{N(top)}\" width=\"{N(Math.Max(to - from, 1m))}\" height=\"{N(Math.Max(bottom - top, 1m))}\">{title}</rect>";
    }

    /// <summary>„5 km“, „Halbmarathon“, „Marathon“ (cardio_format.dart).</summary>
    public static string EffortName(int meters) => meters switch
    {
        21_097 => "Halbmarathon",
        42_195 => "Marathon",
        _ => ShareFormat.Number(meters / 1000m, 3) + " km",
    };

    /// <summary>Tempo with unit: „5:12 /km“, on the bike „28,4 km/h“.</summary>
    private static string Tempo(int meters, int seconds, string activityType)
    {
        bool cycling = IsCycling(activityType);
        return TempoValue(meters, seconds, cycling) + (cycling ? " km/h" : " /km");
    }

    private static string TempoValue(int meters, int seconds, bool cycling) => cycling
        ? ShareFormat.Number((decimal)meters / seconds * 3.6m)
        : Clock((int)Math.Round(seconds / (meters / 1000m), MidpointRounding.AwayFromZero));

    /// <summary>Distance with up to two decimals as in the app: „10 km“, „5,21 km“.</summary>
    private static string Km(decimal km) => ShareFormat.Number(km, 2) + " km";

    /// <summary>„52:10 min“, from an hour „1:02:40 h“ (formatCardioDuration).</summary>
    private static string Duration(int seconds) => Clock(seconds) + (seconds >= 3600 ? " h" : " min");

    /// <summary>„5:12“, from an hour „1:02:40“ (formatClockDuration).</summary>
    private static string Clock(int seconds)
    {
        int total = Math.Max(seconds, 0);
        return total >= 3600
            ? $"{total / 3600}:{total / 60 % 60:00}:{total % 60:00}"
            : $"{total / 60}:{total % 60:00}";
    }

    private static string Meters(int decimetres) => ShareFormat.Number(decimetres / 10m, 0);

    private static string N(decimal value) => SharePageHeartRate.N(value);
}
