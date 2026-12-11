using System.Globalization;
using System.Text;
using Gainer.Core.Sharing;

namespace Gainer.Api.Sharing;

/// <summary>
/// The month view: header with findings, key figures, calendar, volume per week, main lifts, weight with the 7-day
/// average and the goal corridor (only with body weight) and nutrition on average.
/// </summary>
internal static class SharePageMonth
{
    private const string H2 = "h2";

    /// <summary>"November: 15 Trainings, 8 Läufe, 0,8 kg zugelegt"; the weight only when the snapshot holds it.</summary>
    public static string Headline(SharedMonth month)
    {
        ArgumentNullException.ThrowIfNull(month);
        var parts = new List<string>();
        if (month.Workouts > 0) parts.Add(SharePagePeriod.Count(month.Workouts, "Training", "Trainings"));
        if (month.Cardio.Sessions > 0) parts.Add(SharePagePeriod.CardioCount(month.Cardio));
        if (month.Weight is { } weight) parts.Add(WeightChange(weight.ChangeKg));
        return parts.Count == 0
            ? ShareFormat.Month(month.Start)
            : ShareFormat.MonthName(month.Start) + ": " + string.Join(", ", parts);
    }

    /// <summary>"0,8 kg zugelegt", "1,2 kg abgenommen", below 0,1 kg "Gewicht gehalten".</summary>
    internal static string WeightChange(decimal changeKg)
    {
        decimal rounded = decimal.Round(changeKg, 1, MidpointRounding.AwayFromZero);
        return rounded switch
        {
            > 0m => ShareFormat.Kg(rounded) + " zugelegt",
            < 0m => ShareFormat.Kg(-rounded) + " abgenommen",
            _ => "Gewicht gehalten",
        };
    }

    public static void Write(StringBuilder html, ShareSnapshot snapshot)
    {
        SharedMonth month = snapshot.Month!;
        DateOnly last = month.Start.AddMonths(1).AddDays(-1);
        html.Append(CultureInfo.InvariantCulture, $$"""
            <header>
            <p class="kicker">Monat</p>
            <h1>{{SharePage.E(snapshot.Headline)}}</h1>
            <p class="sub">{{SharePage.E(ShareFormat.Range(month.Start, last))}}</p>
            {{Findings(month)}}
            </header>
            """);
        Stats(html, month);
        html.Append("<div class=\"grid\">");
        Calendar(html, month);
        Weeks(html, month);
        Lifts(html, month.Lifts);
        Weight(html, month);
        SharePagePeriod.NutritionAverages(html, month.Nutrition, "Ernährung im Schnitt", H2);
        SharePagePeriod.ProteinSources(html, month.ProteinSources, "über den Monat", H2);
        html.Append("</div>");
    }

    /// <summary>The strongest increase of a main lift, the weight pace (only with body weight) and the regularity.</summary>
    internal static string Findings(SharedMonth month)
    {
        var items = new List<string>();
        if (month.Lifts.Where(lift => lift.ChangePercent is > 0).MaxBy(lift => lift.ChangePercent) is { } best)
        {
            items.Add($"Stärkste Steigerung: {best.Exercise} {ShareFormat.Percent(best.ChangePercent!.Value)} (1RM ca.)");
        }

        if (month.Weight?.Goal is { } goal && PaceText(goal) is { } pace) items.Add(pace);
        if (month.Workouts + month.Cardio.Sessions > 0)
        {
            items.Add($"Ø {ShareFormat.Number(month.UnitsPerWeek)} Einheiten pro Woche");
        }

        return items.Count == 0
            ? string.Empty
            : "<ul class=\"findings\">" + string.Concat(items.Select(item => $"<li>{SharePage.E(item)}</li>")) + "</ul>";
    }

    /// <summary>The verdict of the body goal on the last day; null with too few weigh-ins.</summary>
    internal static string? PaceText(SharedWeightGoal goal) => goal.Pace switch
    {
        "onTrack" => goal.Kind == "maintain" ? "Gewicht stabil wie geplant" : "Gewicht im Plan zum Ziel",
        "tooSlow" => "Gewicht langsamer als geplant",
        "wrongDirection" => "Gewicht entfernt sich vom Ziel",
        "reached" => "Gewichtsziel erreicht",
        _ => null,
    };

    private static void Stats(StringBuilder html, SharedMonth month)
    {
        html.Append("<ul class=\"stats\">");
        SharePageWorkout.Stat(html, month.Workouts.ToString(CultureInfo.InvariantCulture), "Krafttrainings");
        SharePageWorkout.Stat(
            html,
            month.VolumeKg is { } kg ? ShareFormat.Number(kg / 1000m) + " t" : SharePagePeriod.NoValue,
            month.VolumeWithoutBodyweight ? "Volumen ohne Körpergewichtsübungen" : "Volumen");
        SharePageWorkout.Stat(
            html,
            month.Cardio.DistanceKm is { } km ? SharePagePeriod.Distance(km) : SharePagePeriod.NoValue,
            "Cardio-Distanz, " + SharePagePeriod.CardioCount(month.Cardio));
        if (month.Weight is { } weight) SharePageWorkout.Stat(html, ShareFormat.Kg(weight.AverageKg), "Gewicht Ø 7 Tage am Monatsende");
        SharePagePeriod.NutritionStats(html, month.Nutrition);
        html.Append("</ul>");
    }

    private static void Calendar(StringBuilder html, SharedMonth month)
    {
        int strength = month.Calendar.Count(day => day.Level > 0);
        int cardio = month.Calendar.Count(day => day.Cardio);
        html.Append($"<section class=\"card wide\"><{H2}>Kalender</{H2}>");
        html.Append(SharePageMonthSvg.Calendar(month));
        html.Append("<ul class=\"legend\" aria-hidden=\"true\">" +
            string.Concat(Enumerable.Range(1, 4).Select(level =>
                $"<li><svg viewBox=\"0 0 12 12\"><rect class=\"l{level}\" width=\"12\" height=\"12\" rx=\"3\"/></svg>{LevelText(level)}</li>")) +
            "<li><svg viewBox=\"0 0 12 12\"><circle class=\"dot\" cx=\"6\" cy=\"6\" r=\"4\"/></svg>Cardio</li></ul>");
        string note = $"Krafttraining an {SharePagePeriod.Count(strength, "Tag", "Tagen")}, Cardio an {SharePagePeriod.Count(cardio, "Tag", "Tagen")}. " +
            "Die Stärke der Fläche folgt dem Volumen des Tages im Vergleich zu den anderen Trainingstagen des Monats.";
        html.Append(CultureInfo.InvariantCulture, $"<p class=\"note\">{SharePage.E(note)}</p></section>");
    }

    private static string LevelText(int level) => level switch
    {
        1 => "wenig Volumen",
        2 => "mittel",
        3 => "viel",
        _ => "am meisten",
    };

    private static void Weeks(StringBuilder html, SharedMonth month)
    {
        if (month.Weeks.All(week => week.VolumeKg == 0m && week.DistanceKm is null)) return;
        html.Append($"<section class=\"card\"><{H2}>Volumen je Woche</{H2}>");
        decimal largest = month.Weeks.Max(week => week.VolumeKg);
        foreach (SharedWeekVolume week in month.Weeks)
        {
            string label = "KW " + week.Number.ToString(CultureInfo.InvariantCulture);
            string value = ShareFormat.Kg(week.VolumeKg) + (week.DistanceKm is { } km ? " · " + SharePagePeriod.Distance(km) : string.Empty);
            html.Append($"<div class=\"barrow\"><div class=\"bl\"><span>{SharePage.E(label)}</span><span>{SharePage.E(value)}</span></div>" +
                SharePageSvg.Relative(week.VolumeKg, largest, "bk", $"{label}: {value}") + "</div>");
        }

        html.Append("<p class=\"note\">Nur Tage innerhalb des Monats.</p></section>");
    }

    private static void Lifts(StringBuilder html, IReadOnlyList<SharedLift> lifts)
    {
        if (lifts.Count == 0) return;
        html.Append($"<section class=\"card wide\"><{H2}>Grundübungen</{H2}><div class=\"scroll\"><table><thead><tr>" +
            "<th scope=\"col\">Übung</th><th scope=\"col\">Arbeitssätze</th><th scope=\"col\">Erste Einheit</th>" +
            "<th scope=\"col\">Letzte Einheit</th><th scope=\"col\">Änderung</th></tr></thead><tbody>");
        foreach (SharedLift lift in lifts)
        {
            string change = lift.ChangePercent is { } percent ? ShareFormat.Percent(percent) : "–";
            string last = lift.Sessions < 2 ? "–" : $"{ShareFormat.ShortDate(lift.Last.Date)}: {ShareFormat.Kg(lift.Last.Value)}";
            html.Append(CultureInfo.InvariantCulture, $"<tr><td>{SharePage.E(lift.Exercise)}</td><td>{lift.WorkingSets.ToString(CultureInfo.InvariantCulture)}</td>" +
                $"<td>{SharePage.E($"{ShareFormat.ShortDate(lift.First.Date)}: {ShareFormat.Kg(lift.First.Value)}")}</td>" +
                $"<td>{SharePage.E(last)}</td><td>{SharePage.E(change)}</td></tr>");
        }

        html.Append("</tbody></table></div><p class=\"note\">Die fünf Übungen mit den meisten Arbeitssätzen. 1RM ca. aus dem " +
            "besten Satz der ersten und der letzten Einheit im Monat (Epley).</p></section>");
    }

    private static void Weight(StringBuilder html, SharedMonth month)
    {
        if (month.Weight is not { } weight) return;
        html.Append($"<section class=\"card wide\"><{H2}>Gewicht</{H2}>");
        html.Append(SharePageMonthSvg.Weight(month.Start, weight));
        html.Append("<ul class=\"rows\">");
        Row(html, "Ø 7 Tage am Monatsende", ShareFormat.Kg(weight.AverageKg));
        Row(html, "Änderung im Monat", ShareFormat.Signed(weight.ChangeKg) + " kg");
        Row(html, "Wiegungen", weight.Points.Count.ToString(CultureInfo.InvariantCulture));
        if (weight.Goal is { } goal)
        {
            Row(html, "Ziel", GoalText(goal));
            if (PaceText(goal) is { } pace) Row(html, "Tempo", pace);
        }

        html.Append("</ul><p class=\"note\">Punkte: Wiegungen. Linie: Durchschnitt der Wiegungen der letzten 7 Tage. " +
            "Fläche: Bereich zwischen Start- und Zielgewicht, gestrichelt der geplante Verlauf.</p></section>");
    }

    internal static string GoalText(SharedWeightGoal goal)
    {
        string kind = goal.Kind switch
        {
            "bulk" => "Aufbau",
            "cut" => "Abnehmen",
            _ => "Halten",
        };
        string text = goal.Kind == "maintain"
            ? $"{kind} bei {ShareFormat.Kg(goal.TargetKg)}"
            : $"{kind} von {ShareFormat.Kg(goal.StartKg)} auf {ShareFormat.Kg(goal.TargetKg)}";
        return goal.TargetDate is { } date ? $"{text} bis {ShareFormat.Date(date)}" : text;
    }

    private static void Row(StringBuilder html, string label, string value) =>
        html.Append(CultureInfo.InvariantCulture, $"<li><span>{SharePage.E(label)}</span><span>{SharePage.E(value)}</span></li>");
}
