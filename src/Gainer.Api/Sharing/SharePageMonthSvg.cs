using System.Globalization;
using System.Text;
using Gainer.Core.Sharing;

namespace Gainer.Api.Sharing;

/// <summary>Server-side SVG of the month page: calendar and weight chart. Colors come from CSS classes.</summary>
internal static class SharePageMonthSvg
{
    private const int Cell = 40;
    private const int Gap = 4;
    private const int HeaderHeight = 18;
    private const string SvgEnd = "</svg>";
    private static readonly string[] WeekdayLabels = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"];

    /// <summary>
    /// The month in Monday-to-Sunday rows: strength as a filled day in four levels, cardio as a dot. Every day carries
    /// its values as a title; the aria label sums them up.
    /// </summary>
    public static string Calendar(SharedMonth month)
    {
        DateOnly first = month.Start;
        int days = first.AddMonths(1).AddDays(-1).Day;
        int offset = ((int)first.DayOfWeek + 6) % 7;
        int rows = (offset + days + 6) / 7;
        int width = 7 * Cell + 6 * Gap;
        int height = HeaderHeight + rows * (Cell + Gap);
        Dictionary<DateOnly, SharedCalendarDay> byDate = month.Calendar.ToDictionary(day => day.Date);
        string label = $"Kalender {ShareFormat.Month(first)}: " +
            $"Krafttraining an {SharePagePeriod.Count(month.Calendar.Count(day => day.Level > 0), "Tag", "Tagen")}, " +
            $"Cardio an {SharePagePeriod.Count(month.Calendar.Count(day => day.Cardio), "Tag", "Tagen")}";
        var svg = new StringBuilder($"<svg class=\"chart cal\" viewBox=\"0 0 {width} {height}\" role=\"img\" aria-label=\"{SharePage.E(label)}\">");
        for (int column = 0; column < 7; column++)
        {
            svg.Append(CultureInfo.InvariantCulture, $"<text class=\"axis\" x=\"{column * (Cell + Gap) + Cell / 2}\" y=\"12\" text-anchor=\"middle\">{WeekdayLabels[column]}</text>");
        }

        for (int index = 0; index < days; index++)
        {
            DateOnly date = first.AddDays(index);
            int x = (offset + index) % 7 * (Cell + Gap);
            int y = HeaderHeight + (offset + index) / 7 * (Cell + Gap);
            svg.Append(Day(date, byDate.GetValueOrDefault(date), x, y));
        }

        return svg.Append(SvgEnd).ToString();
    }

    private static string Day(DateOnly date, SharedCalendarDay? day, int x, int y)
    {
        string cssClass = day is { Level: > 0 } ? "l" + day.Level.ToString(CultureInfo.InvariantCulture) : "bg";
        var parts = new List<string>();
        if (day?.VolumeKg is { } kg) parts.Add("Krafttraining " + ShareFormat.Kg(kg));
        else if (day is { Level: > 0 }) parts.Add("Krafttraining");
        if (day is { Cardio: true }) parts.Add(day.DistanceKm is { } km ? "Cardio " + SharePagePeriod.Distance(km) : "Cardio");
        string title = ShareFormat.ShortDate(date) + (parts.Count == 0 ? string.Empty : ": " + string.Join(", ", parts));
        var svg = new StringBuilder($"<g><title>{SharePage.E(title)}</title>");
        svg.Append(CultureInfo.InvariantCulture, $"<rect class=\"{cssClass}\" x=\"{x}\" y=\"{y}\" width=\"{Cell}\" height=\"{Cell}\" rx=\"8\"/>");
        svg.Append(CultureInfo.InvariantCulture, $"<text class=\"cn\" x=\"{x + 6}\" y=\"{y + 15}\">{date.Day.ToString(CultureInfo.InvariantCulture)}</text>");
        if (day is { Cardio: true })
        {
            svg.Append(CultureInfo.InvariantCulture, $"<circle class=\"dot cd\" cx=\"{x + Cell - 10}\" cy=\"{y + Cell - 10}\" r=\"5\"/>");
        }

        return svg.Append("</g>").ToString();
    }

    /// <summary>
    /// Weigh-ins as points, the 7-day average as a line and the goal: the band between start and target weight with the
    /// planned line, or the target line when maintaining.
    /// </summary>
    public static string Weight(DateOnly first, SharedMonthWeight weight)
    {
        var chart = new WeightChart(first, weight);
        var svg = new StringBuilder($"<svg class=\"chart\" viewBox=\"0 0 {WeightChart.Width} {WeightChart.Height}\" role=\"img\" " +
            $"aria-label=\"{SharePage.E(chart.Label)}\">");
        chart.Goal(svg);
        chart.Axes(svg);
        svg.Append(CultureInfo.InvariantCulture, $"<polyline class=\"curve\" points=\"{string.Join(' ', weight.Average.Select(item => chart.Point(item)))}\"/>");
        foreach (SharedDayValue point in weight.Points)
        {
            svg.Append(CultureInfo.InvariantCulture, $"<circle class=\"pt\" cx=\"{chart.X(point.Date)}\" cy=\"{chart.Y(point.Value)}\" r=\"3\">" +
                $"<title>{SharePage.E(ShareFormat.ShortDate(point.Date) + ": " + ShareFormat.Kg(point.Value))}</title></circle>");
        }

        return svg.Append(SvgEnd).ToString();
    }

    /// <summary>Scales and the goal of the weight chart.</summary>
    private sealed class WeightChart
    {
        public const int Width = 640;
        public const int Height = 220;
        private const int Left = 44;
        private const int Right = 8;
        private const int Top = 14;
        private const int Bottom = 24;

        private readonly DateOnly first;
        private readonly int days;
        private readonly SharedMonthWeight weight;
        private readonly decimal minimum;
        private readonly decimal maximum;

        public WeightChart(DateOnly first, SharedMonthWeight weight)
        {
            this.first = first;
            this.weight = weight;
            days = first.AddMonths(1).AddDays(-1).Day;
            decimal[] values = weight.Points.Select(item => item.Value)
                .Concat(weight.Average.Select(item => item.Value))
                .Concat(weight.Goal is { } goal ? [goal.StartKg, goal.TargetKg] : [])
                .ToArray();
            minimum = Math.Floor(values.Min() - 0.5m);
            maximum = Math.Ceiling(values.Max() + 0.5m);
        }

        public string Label => $"Gewicht im {ShareFormat.Month(first)}: {weight.Points.Count} Wiegungen, " +
            $"Durchschnitt der letzten 7 Tage am Ende {ShareFormat.Kg(weight.AverageKg)}";

        public string X(DateOnly date) => N(XValue(date));

        public string Y(decimal kg) => N(YValue(kg));

        public string Point(SharedDayValue value) => X(value.Date) + "," + Y(value.Value);

        public void Axes(StringBuilder svg)
        {
            foreach (decimal kg in new[] { minimum, maximum })
            {
                svg.Append(CultureInfo.InvariantCulture, $"<line class=\"gl\" x1=\"{Left}\" y1=\"{Y(kg)}\" x2=\"{Width - Right}\" y2=\"{Y(kg)}\"/>");
                svg.Append(CultureInfo.InvariantCulture, $"<text class=\"axis\" x=\"{Left - 6}\" y=\"{N(YValue(kg) + 4m)}\" text-anchor=\"end\">{SharePage.E(ShareFormat.Number(kg, 0))}</text>");
            }

            foreach (int day in new[] { 1, 8, 15, 22, days }.Distinct())
            {
                svg.Append(CultureInfo.InvariantCulture, $"<text class=\"axis\" x=\"{X(first.AddDays(day - 1))}\" y=\"{Height - 6}\" text-anchor=\"middle\">{day.ToString(CultureInfo.InvariantCulture)}</text>");
            }
        }

        public void Goal(StringBuilder svg)
        {
            if (weight.Goal is not { } goal) return;
            if (goal.Kind == "maintain")
            {
                svg.Append(CultureInfo.InvariantCulture, $"<line class=\"goal\" x1=\"{Left}\" y1=\"{Y(goal.TargetKg)}\" x2=\"{Width - Right}\" y2=\"{Y(goal.TargetKg)}\"/>");
                return;
            }

            decimal low = Math.Min(goal.StartKg, goal.TargetKg);
            decimal high = Math.Max(goal.StartKg, goal.TargetKg);
            svg.Append(CultureInfo.InvariantCulture, $"<rect class=\"band\" x=\"{Left}\" y=\"{Y(high)}\" width=\"{Width - Left - Right}\" height=\"{N(YValue(low) - YValue(high))}\"/>");
            if (goal.TargetDate is { } targetDate && targetDate > goal.StartDate) Planned(svg, goal, targetDate);
        }

        /// <summary>The straight plan from start to target weight, drawn where it overlaps the month.</summary>
        private void Planned(StringBuilder svg, SharedWeightGoal goal, DateOnly targetDate)
        {
            DateOnly last = first.AddDays(days - 1);
            DateOnly from = goal.StartDate > first ? goal.StartDate : first;
            DateOnly through = targetDate < last ? targetDate : last;
            if (from > through) return;
            decimal span = targetDate.DayNumber - goal.StartDate.DayNumber;
            decimal At(DateOnly date) => goal.StartKg + (goal.TargetKg - goal.StartKg) * (date.DayNumber - goal.StartDate.DayNumber) / span;
            svg.Append(CultureInfo.InvariantCulture, $"<line class=\"goal\" x1=\"{X(from)}\" y1=\"{Y(At(from))}\" x2=\"{X(through)}\" y2=\"{Y(At(through))}\"/>");
        }

        private decimal XValue(DateOnly date)
        {
            decimal position = days <= 1 ? 0m : (date.DayNumber - first.DayNumber) / (decimal)(days - 1);
            return Left + 6m + (Width - Left - Right - 12m) * position;
        }

        private decimal YValue(decimal kg) => Top + (Height - Top - Bottom) * (1m - (kg - minimum) / (maximum - minimum));

        private static string N(decimal value) =>
            decimal.Round(value, 1, MidpointRounding.AwayFromZero).ToString("0.#", CultureInfo.InvariantCulture);
    }
}
