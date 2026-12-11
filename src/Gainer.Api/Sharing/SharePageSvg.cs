using System.Globalization;
using System.Text;
using Gainer.Core.Sharing;

namespace Gainer.Api.Sharing;

/// <summary>Server-side SVG of the share page: body map, calorie curve and bars. Colors come from CSS classes.</summary>
internal static class SharePageSvg
{
    private const int MinutesPerDay = 1440;
    private const string SvgEnd = "</svg>";
    private static int mapCount;

    /// <summary>
    /// Front and back with the levels of the app. Every muscle carries its text in <c>data-t</c> for the script;
    /// the list next to the map holds the same values without script.
    /// </summary>
    public static string BodyMap(IReadOnlyList<SharedMuscle> muscles)
    {
        ShareBodyMap map = ShareBodyMap.Instance;
        Dictionary<string, SharedMuscle> byKey = muscles
            .GroupBy(muscle => muscle.Key)
            .ToDictionary(group => group.Key, group => group.First());
        string id = "sil" + Interlocked.Increment(ref mapCount).ToString(CultureInfo.InvariantCulture);
        string label = "Körperkarte vorne und hinten: " + (muscles.Count == 0
            ? "keine Sätze"
            : string.Join(", ", muscles.OrderByDescending(muscle => muscle.Sets).Select(muscle =>
                $"{map.Label(muscle.Key)} {SharePageWorkout.SetsText(muscle.Sets)}")));
        var svg = new StringBuilder();
        svg.Append(CultureInfo.InvariantCulture, $"<svg class=\"map\" viewBox=\"0 0 {map.Width} {map.Height}\" role=\"img\" aria-label=\"{SharePage.E(label)}\">");
        svg.Append(CultureInfo.InvariantCulture, $"<defs><g id=\"{id}\">");
        foreach (string part in map.Silhouette)
        {
            svg.Append(CultureInfo.InvariantCulture, $"<path d=\"{SharePage.E(part)}\"/>");
        }

        svg.Append("</g></defs>");
        foreach (ShareBodyMapView view in map.Views)
        {
            svg.Append(CultureInfo.InvariantCulture, $"<g transform=\"translate({view.OffsetX} 0)\"><use href=\"#{id}\" class=\"o\"/><use href=\"#{id}\" class=\"b\"/>");
            foreach (ShareBodyMapLayer layer in view.Layers)
            {
                svg.Append(MusclePath(map, layer, byKey.GetValueOrDefault(layer.Muscle)));
            }

            if (view.View == "front")
            {
                foreach (int y in map.AbdominalLines.Ys)
                {
                    svg.Append(CultureInfo.InvariantCulture, $"<line class=\"ab\" x1=\"{map.AbdominalLines.X1}\" y1=\"{y}\" x2=\"{map.AbdominalLines.X2}\" y2=\"{y}\"/>");
                }
            }

            svg.Append("</g>");
        }

        svg.Append(SvgEnd);
        return svg.ToString();
    }

    private static string MusclePath(ShareBodyMap map, ShareBodyMapLayer layer, SharedMuscle? muscle)
    {
        string text = muscle is null
            ? map.Label(layer.Muscle) + ": 0 Sätze"
            : SharePageWorkout.MuscleText(muscle);
        string level = muscle is null ? string.Empty : " " + LevelClass(muscle.Level, "l");
        return $"<path class=\"m{level}\" data-m=\"{SharePage.E(layer.Muscle)}\" data-t=\"{SharePage.E(text)}\" d=\"{SharePage.E(layer.Path)}\"/>";
    }

    /// <summary>The five levels with their colors.</summary>
    public static string Legend()
    {
        (string Level, string Text)[] levels =
            [("none", "0"), ("low", "unter 4"), ("medium", "4–9"), ("high", "10–20"), ("veryHigh", "über 20")];
        return "<ul class=\"legend\" aria-label=\"Stufen in Sätzen\">" + string.Concat(levels.Select(item =>
                $"<li><svg viewBox=\"0 0 12 12\" aria-hidden=\"true\"><rect class=\"{LevelClass(item.Level, "k")}\" width=\"12\" height=\"12\" rx=\"3\"/></svg>{SharePage.E(item.Text)}</li>")) +
            "</ul>";
    }

    private static string LevelClass(string level, string prefix) => prefix + level switch
    {
        "low" => "1",
        "medium" => "2",
        "high" => "3",
        "veryHigh" => "4",
        _ => "0",
    };

    /// <summary>
    /// The kcal summed up over the day as a step curve with the dashed target and the workouts as columns. Points with
    /// meal and kcal only when the meals are shown.
    /// </summary>
    public static string Curve(SharedDay day, IReadOnlyList<SharedWorkout> workouts)
    {
        const int width = 640;
        const int height = 220;
        const int left = 8;
        const int right = 8;
        const int top = 14;
        const int bottom = 24;
        decimal last = day.Curve.Count == 0 ? 0m : day.Curve[^1].Kcal;
        decimal maximum = Math.Max(Math.Max(last, day.Target?.Kcal ?? 0m), 100m) * 1.1m;
        static decimal X(int minutes) => left + (width - left - right) * (decimal)minutes / MinutesPerDay;
        decimal Y(decimal kcal) => top + (height - top - bottom) * (1m - kcal / maximum);

        string label = day.Target is { } target
            ? $"Kalorien über den Tag: {ShareFormat.Number(last, 0)} von {ShareFormat.Kcal(target.Kcal)}"
            : $"Kalorien über den Tag: {ShareFormat.Kcal(last)}";
        var svg = new StringBuilder();
        svg.Append(CultureInfo.InvariantCulture, $"<svg class=\"chart\" viewBox=\"0 0 {width} {height}\" role=\"img\" aria-label=\"{SharePage.E(label)}\">");
        foreach (SharedWorkout workout in workouts)
        {
            decimal from = X(MinuteOf(workout.StartLocal));
            decimal to = Math.Max(X(MinuteOf(workout.EndLocal)), from + 2m);
            svg.Append(CultureInfo.InvariantCulture, $"<rect class=\"train\" x=\"{N(from)}\" y=\"{top}\" width=\"{N(to - from)}\" height=\"{height - top - bottom}\"><title>{SharePage.E("Training " + workout.Title)}</title></rect>");
        }

        svg.Append(CultureInfo.InvariantCulture, $"<line class=\"gl\" x1=\"{left}\" y1=\"{N(Y(0m))}\" x2=\"{width - right}\" y2=\"{N(Y(0m))}\"/>");
        for (int hour = 0; hour <= 24; hour += 6)
        {
            svg.Append(CultureInfo.InvariantCulture, $"<text class=\"axis\" x=\"{N(Math.Clamp(X(hour * 60), left + 8, width - right - 8))}\" y=\"{height - 6}\" text-anchor=\"middle\">{hour}</text>");
        }

        if (day.Target is { } goal)
        {
            svg.Append(CultureInfo.InvariantCulture, $"<line class=\"goal\" x1=\"{left}\" y1=\"{N(Y(goal.Kcal))}\" x2=\"{width - right}\" y2=\"{N(Y(goal.Kcal))}\"/>");
            svg.Append(CultureInfo.InvariantCulture, $"<text class=\"axis\" x=\"{left + 2}\" y=\"{N(Y(goal.Kcal) - 4m)}\">{SharePage.E("Ziel " + ShareFormat.Kcal(goal.Kcal))}</text>");
        }

        var path = new StringBuilder($"M{N(X(0))} {N(Y(0m))}");
        foreach (SharedCurvePoint point in day.Curve)
        {
            path.Append(CultureInfo.InvariantCulture, $" H{N(X(MinuteOf(point.Time)))} V{N(Y(point.Kcal))}");
        }

        path.Append(CultureInfo.InvariantCulture, $" H{N(X(MinutesPerDay))}");
        svg.Append(CultureInfo.InvariantCulture, $"<path class=\"curve\" d=\"{path}\"/>");
        foreach (SharedCurvePoint point in day.Curve.Where(item => item.Meal is not null))
        {
            string title = $"{SharePageDay.MealLabel(point.Meal!)} · {point.Time} · {ShareFormat.Kcal(point.Kcal)}";
            svg.Append(CultureInfo.InvariantCulture, $"<circle class=\"dot\" cx=\"{N(X(MinuteOf(point.Time)))}\" cy=\"{N(Y(point.Kcal))}\" r=\"4\"><title>{SharePage.E(title)}</title></circle>");
        }

        svg.Append(SvgEnd);
        return svg.ToString();
    }

    /// <summary>A horizontal bar with the value and a mark at the target; the scale fits both.</summary>
    public static string Bar(decimal value, decimal? target, string cssClass, string label)
    {
        decimal scale = Math.Max(Math.Max(value, target ?? 0m), 1m);
        var svg = new StringBuilder($"<svg viewBox=\"0 0 100 10\" preserveAspectRatio=\"none\" role=\"img\" aria-label=\"{SharePage.E(label)}\">");
        svg.Append("<rect class=\"bg\" width=\"100\" height=\"10\" rx=\"2\"/>");
        svg.Append(CultureInfo.InvariantCulture, $"<rect class=\"{cssClass}\" width=\"{N(value / scale * 100m)}\" height=\"10\" rx=\"2\"/>");
        if (target is { } mark)
        {
            svg.Append(CultureInfo.InvariantCulture, $"<line class=\"mark\" x1=\"{N(mark / scale * 100m)}\" y1=\"0\" x2=\"{N(mark / scale * 100m)}\" y2=\"10\"/>");
        }

        return svg.Append(SvgEnd).ToString();
    }

    /// <summary>A horizontal bar of the value relative to <paramref name="largest" />, without a mark.</summary>
    public static string Relative(decimal value, decimal largest, string cssClass, string label)
    {
        decimal scale = Math.Max(Math.Max(largest, value), 1m);
        return $"<svg viewBox=\"0 0 100 10\" preserveAspectRatio=\"none\" role=\"img\" aria-label=\"{SharePage.E(label)}\">" +
            "<rect class=\"bg\" width=\"100\" height=\"10\" rx=\"2\"/>" +
            $"<rect class=\"{cssClass}\" width=\"{N(Math.Max(value, 0m) / scale * 100m)}\" height=\"10\" rx=\"2\"/>" + SvgEnd;
    }

    /// <summary>Stacked parts (value, css class) with marks for the target (if any) and what was eaten.</summary>
    public static string Stack(IReadOnlyList<(decimal Value, string CssClass)> parts, decimal? target, decimal? eaten, string label)
    {
        decimal scale = Math.Max(Math.Max(parts.Sum(part => Math.Max(part.Value, 0m)), target ?? 0m), eaten ?? 0m);
        scale = Math.Max(scale, 1m);
        var svg = new StringBuilder($"<svg viewBox=\"0 0 100 10\" preserveAspectRatio=\"none\" role=\"img\" aria-label=\"{SharePage.E(label)}\">");
        svg.Append("<rect class=\"bg\" width=\"100\" height=\"10\"/>");
        decimal x = 0m;
        foreach ((decimal value, string cssClass) in parts.Where(part => part.Value > 0m))
        {
            decimal w = value / scale * 100m;
            svg.Append(CultureInfo.InvariantCulture, $"<rect class=\"{cssClass}\" x=\"{N(x)}\" width=\"{N(w)}\" height=\"10\"/>");
            x += w;
        }

        if (target is { } mark)
        {
            svg.Append(CultureInfo.InvariantCulture, $"<line class=\"mark\" x1=\"{N(mark / scale * 100m)}\" y1=\"0\" x2=\"{N(mark / scale * 100m)}\" y2=\"10\"/>");
        }

        if (eaten is { } value2)
        {
            svg.Append(CultureInfo.InvariantCulture, $"<line class=\"goal\" x1=\"{N(value2 / scale * 100m)}\" y1=\"0\" x2=\"{N(value2 / scale * 100m)}\" y2=\"10\"/>");
        }

        return svg.Append(SvgEnd).ToString();
    }

    private static int MinuteOf(DateTime local) => local.Hour * 60 + local.Minute;

    private static int MinuteOf(string time) =>
        TimeOnly.TryParseExact(time, "HH:mm", CultureInfo.InvariantCulture, DateTimeStyles.None, out TimeOnly parsed)
            ? parsed.Hour * 60 + parsed.Minute
            : 0;

    private static string N(decimal value) =>
        decimal.Round(value, 1, MidpointRounding.AwayFromZero).ToString("0.#", CultureInfo.InvariantCulture);
}
