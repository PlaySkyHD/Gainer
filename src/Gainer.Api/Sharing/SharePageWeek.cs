using System.Globalization;
using System.Text;
using Gainer.Core.Sharing;

namespace Gainer.Api.Sharing;

/// <summary>
/// The week view: header with findings, key figures, the days, macros per day, "Kurz erklärt", muscles, protein
/// sources and units. Sentences follow fixed rules from the snapshot's values; a line without data is left out.
/// </summary>
internal static class SharePageWeek
{
    private const string H2 = "h2";

    /// <summary>"KW 49: 4 Krafttrainings, 2 Läufe und Protein an 6 von 7 Tagen".</summary>
    public static string Headline(SharedWeek week)
    {
        ArgumentNullException.ThrowIfNull(week);
        var parts = new List<string>();
        if (week.StrengthWorkouts > 0) parts.Add(SharePagePeriod.Count(week.StrengthWorkouts, "Krafttraining", "Krafttrainings"));
        if (week.Cardio.Sessions > 0) parts.Add(SharePagePeriod.CardioCount(week.Cardio));
        if (week.Nutrition is { ProteinTargetDays: > 0 } nutrition)
        {
            parts.Add($"Protein an {nutrition.ProteinHitDays} von {nutrition.ProteinTargetDays} Tagen");
        }

        string prefix = "KW " + week.Number.ToString(CultureInfo.InvariantCulture) + ": ";
        return prefix + (parts.Count == 0 ? ShareFormat.Range(week.Start, week.Start.AddDays(6)) : SharePagePeriod.Join(parts));
    }

    public static void Write(StringBuilder html, ShareSnapshot snapshot)
    {
        SharedWeek week = snapshot.Week!;
        string range = ShareFormat.Range(week.Start, week.Start.AddDays(6)) + " · KW " +
            week.Number.ToString(CultureInfo.InvariantCulture);
        html.Append(CultureInfo.InvariantCulture, $$"""
            <header>
            <p class="kicker">Woche</p>
            <h1>{{SharePage.E(snapshot.Headline)}}</h1>
            <p class="sub">{{SharePage.E(range)}}</p>
            {{Findings(week)}}
            </header>
            """);
        Stats(html, week);
        html.Append("<div class=\"grid\">");
        Days(html, week);
        Macros(html, week);
        Explained(html, week);
        SharePageWorkout.MuscleSection(html, week.Muscles, MusclesHeading(week.Muscles), H2);
        SharePagePeriod.ProteinSources(html, week.ProteinSources, "über die Woche", H2);
        SharePagePeriod.Units(html, week.Units, H2);
        html.Append("</div>");
    }

    /// <summary>The week's record (1RM first) and the volume against the previous week.</summary>
    internal static string Findings(SharedWeek week)
    {
        var items = new List<string>();
        if (week.Records is [var record, ..])
        {
            items.Add($"Bestwert der Woche: {SharePageWorkout.RecordLabel(record.Kind)} {record.Exercise} {SharePageWorkout.RecordValue(record)}");
        }

        if (week.VolumeChangePercent is { } percent)
        {
            items.Add($"{ShareFormat.Percent(percent)} Volumen gegenüber der Vorwoche");
        }

        return items.Count == 0
            ? string.Empty
            : "<ul class=\"findings\">" + string.Concat(items.Select(item => $"<li>{SharePage.E(item)}</li>")) + "</ul>";
    }

    private static void Stats(StringBuilder html, SharedWeek week)
    {
        html.Append("<ul class=\"stats\">");
        SharePageWorkout.Stat(
            html,
            week.StrengthWorkouts.ToString(CultureInfo.InvariantCulture),
            week.StrengthWorkouts == 0 ? "Krafttrainings" : "Krafttrainings, " + ShareFormat.Minutes(week.StrengthMinutes));
        string volumeLabel = week.VolumeWithoutBodyweight ? "Volumen ohne Körpergewichtsübungen" : "Volumen";
        if (week.VolumeChangePercent is { } change) volumeLabel += ", " + ShareFormat.Percent(change) + " zur Vorwoche";
        SharePageWorkout.Stat(html, week.VolumeKg is { } kg ? ShareFormat.Kg(kg) : SharePagePeriod.NoValue, volumeLabel);
        string cardioLabel = week.Cardio.OnlyRunning ? "Läufe" : "Cardio-Einheiten";
        if (week.Cardio.DistanceKm is { } km) cardioLabel += ", " + SharePagePeriod.Distance(km);
        SharePageWorkout.Stat(html, week.Cardio.Sessions.ToString(CultureInfo.InvariantCulture), cardioLabel);
        SharePageWorkout.Stat(
            html,
            week.AverageSteps is { } steps ? ShareFormat.Number(steps, 0) : SharePagePeriod.NoValue,
            "Schritte Ø");
        SharePagePeriod.NutritionStats(html, week.Nutrition);
        html.Append("</ul>");
    }

    private static void Days(StringBuilder html, SharedWeek week)
    {
        html.Append($"<section class=\"card wide\"><{H2}>Die Woche Tag für Tag</{H2}><div class=\"scroll\"><table><thead><tr>" +
            "<th scope=\"col\">Tag</th><th scope=\"col\">Krafttraining</th><th scope=\"col\">Cardio</th>" +
            "<th scope=\"col\">Kalorien</th><th scope=\"col\">Eiweiß</th><th scope=\"col\">Schritte</th></tr></thead><tbody>");
        foreach (SharedWeekDay day in week.Days)
        {
            html.Append(CultureInfo.InvariantCulture, $"<tr><td>{SharePage.E(ShareFormat.ShortWeekdayDate(day.Date))}</td>" +
                $"<td>{SharePage.E(day.Workouts == 0 ? "–" : day.Workouts.ToString(CultureInfo.InvariantCulture))}</td>" +
                $"<td>{SharePage.E(day.CardioMinutes is { } minutes ? ShareFormat.Minutes(minutes) : "–")}</td>" +
                $"<td>{SharePage.E(KcalCell(day))}</td><td>{SharePage.E(ProteinCell(day))}</td>" +
                $"<td>{SharePage.E(day.Steps is { } steps ? ShareFormat.Number(steps, 0) : "–")}</td></tr>");
        }

        html.Append("</tbody></table></div><p class=\"note\">Kalorien „im Ziel“ bei höchstens 5 % Abweichung vom Tagesziel, " +
            "Eiweiß erreicht ab 90 % des Ziels. Tage ohne Eintrag zählen nicht als 0.</p></section>");
    }

    internal static string KcalCell(SharedWeekDay day)
    {
        if (day.Intake is not { } intake) return SharePagePeriod.NoValue;
        string value = day.Target is { } target
            ? $"{ShareFormat.Number(intake.Kcal, 0)} / {ShareFormat.Kcal(target.Kcal)}"
            : ShareFormat.Kcal(intake.Kcal);
        return day.Status switch
        {
            "within" => value + " · im Ziel",
            "below" => value + " · darunter",
            "above" => value + " · darüber",
            _ => value,
        };
    }

    private static string ProteinCell(SharedWeekDay day)
    {
        if (day.Intake is not { } intake) return SharePagePeriod.NoValue;
        string value = intake.ProteinGrams is { } grams ? ShareFormat.Grams(grams) : SharePagePeriod.NoValue;
        return day.ProteinHit switch
        {
            true => value + " · erreicht",
            false => value + " · unter Ziel",
            _ => value,
        };
    }

    /// <summary>
    /// Protein, carbohydrates and fat per logged day as kcal, with a mark at the day's target only where its macro
    /// targets are shown (#931).
    /// </summary>
    private static void Macros(StringBuilder html, SharedWeek week)
    {
        SharedWeekDay[] logged = week.Days.Where(day => day.Intake is not null).ToArray();
        if (logged.Length == 0) return;
        html.Append($"<section class=\"card wide\"><{H2}>Makros je Tag</{H2}>");
        html.Append("<ul class=\"legend\"><li><svg class=\"sw\" viewBox=\"0 0 12 12\" aria-hidden=\"true\"><rect class=\"bp\" width=\"12\" height=\"12\" rx=\"3\"/></svg>Eiweiß</li>" +
            "<li><svg class=\"sw\" viewBox=\"0 0 12 12\" aria-hidden=\"true\"><rect class=\"bc\" width=\"12\" height=\"12\" rx=\"3\"/></svg>Kohlenhydrate</li>" +
            "<li><svg class=\"sw\" viewBox=\"0 0 12 12\" aria-hidden=\"true\"><rect class=\"bf\" width=\"12\" height=\"12\" rx=\"3\"/></svg>Fett</li></ul>");
        bool markLeftOut = false;
        foreach (SharedWeekDay day in logged)
        {
            SharedMacros intake = day.Intake!;
            string text = $"{ShareFormat.ShortWeekdayDate(day.Date)} · E {Grams(intake.ProteinGrams)} · " +
                $"K {Grams(intake.CarbsGrams)} · F {Grams(intake.FatGrams)}";
            SharedMacros? target = day.Target is { ProteinGrams: not null } withMacros ? withMacros : null;
            markLeftOut |= day.Target is not null && target is null;
            string goal = target is null ? string.Empty : "Ziel " + ShareFormat.Kcal(target.Kcal);
            (decimal, string)[] parts =
            [
                ((intake.ProteinGrams ?? 0m) * 4m, "bp"),
                ((intake.CarbsGrams ?? 0m) * 4m, "bc"),
                ((intake.FatGrams ?? 0m) * 9m, "bf"),
            ];
            html.Append($"<div class=\"barrow\"><div class=\"bl\"><span>{SharePage.E(text)}</span><span>{SharePage.E(goal)}</span></div>" +
                SharePageSvg.Stack(parts, target?.Kcal, null, $"{text} {goal}".Trim()) + "</div>");
        }

        html.Append("<p class=\"note\">Balken in kcal (Eiweiß und Kohlenhydrate 4 kcal je g, Fett 9 kcal je g), " +
            "Strich am Kalorienziel des Tages je nach Tagesart." +
            (markLeftOut ? " Ohne sichtbare Makroziele kein Strich." : string.Empty) + "</p></section>");
    }

    private static string Grams(decimal? grams) => grams is { } value ? ShareFormat.Grams(value) : "–";

    private static void Explained(StringBuilder html, SharedWeek week)
    {
        if (week.Explained is not { } explained) return;
        IReadOnlyList<(string Topic, string Text)> lines = ExplainedLines(explained, week.Nutrition);
        if (lines.Count == 0) return;
        html.Append($"<section class=\"card wide\"><{H2}>Kurz erklärt</{H2}><ul class=\"rows\">");
        foreach ((string topic, string text) in lines)
        {
            html.Append(CultureInfo.InvariantCulture, $"<li><span><b>{SharePage.E(topic)}</b> {SharePage.E(text)}</span></li>");
        }

        html.Append("</ul></section>");
    }

    /// <summary>One sentence per topic with values; a topic without data is left out.</summary>
    internal static IReadOnlyList<(string Topic, string Text)> ExplainedLines(
        SharedWeekExplained explained,
        SharedPeriodNutrition? nutrition)
    {
        var lines = new List<(string, string)>();
        if (explained.Calories is { } calories) lines.Add(("Kalorien:", CaloriesText(calories)));
        if (explained.Protein is { } protein) lines.Add(("Eiweiß:", ProteinText(protein, nutrition?.ProteinPerKg)));
        if (explained.Carbs is { } carbs) lines.Add(("Kohlenhydrate:", CarbsText(carbs)));
        if (explained.Fat is { } fat)
        {
            lines.Add(("Fett:", $"Ø {ShareFormat.Grams(fat.AverageGrams)} am Tag" +
                (fat.AverageTargetGrams is { } goal ? $" bei Ø {ShareFormat.Grams(goal)} Ziel." : ".")));
        }

        if (explained.Logged is { } logged)
        {
            lines.Add(("Erfasst:", $"An {logged.Days} von 7 Tagen, Ø {ShareFormat.Number(logged.AverageMeals)} Mahlzeiten am Tag, " +
                $"meist von {logged.FirstTime} bis {logged.LastTime} Uhr."));
        }

        return lines;
    }

    private static string CaloriesText(SharedCaloriesNote calories)
    {
        string text = $"Ø {ShareFormat.Kcal(calories.AverageKcal)} am Tag" +
            (calories.AverageTargetKcal is { } goal ? $" bei Ø {ShareFormat.Kcal(goal)} Ziel." : ".");
        return calories switch
        {
            { DeviationKcal: 0m } => text + " Über die Woche genau im Ziel.",
            { DeviationKcal: { } deviation, BodyFatGrams: { } fat } =>
                text + $" Über die Woche {ShareFormat.Kcal(Math.Abs(deviation))} {(deviation < 0 ? "unter" : "über")} dem Ziel, " +
                $"rechnerisch rund {ShareFormat.Number(fat, 0)} g Körperfett {(deviation < 0 ? "weniger" : "mehr")} (7.700 kcal je kg).",
            _ => text,
        };
    }

    private static string ProteinText(SharedProteinNote protein, decimal? perKg)
    {
        var details = new List<string>();
        if (protein.AverageTargetGrams is { } goal) details.Add("Ziel Ø " + ShareFormat.Grams(goal));
        if (perKg is { } value) details.Add(ShareFormat.Number(value) + " g/kg");
        string text = $"Ø {ShareFormat.Grams(protein.AverageGrams)} am Tag" +
            (details.Count == 0 ? "." : $" ({string.Join(", ", details)}).");
        if (protein.MissedDays.Count > 0)
        {
            return text + " Unter dem Ziel: " + string.Join(", ", protein.MissedDays.Select(day =>
                $"{ShareFormat.ShortWeekdayDate(day.Date)} mit {ShareFormat.Grams(day.Value)}")) + ".";
        }

        return protein.AverageTargetGrams is null ? text : text + " Ziel an jedem erfassten Tag erreicht.";
    }

    private static string CarbsText(SharedCarbsNote carbs)
    {
        string training = carbs.PeakWorkouts.Count == 0
            ? "ohne Training"
            : "mit Training (" + string.Join(", ", carbs.PeakWorkouts) + ")";
        return $"Ø {ShareFormat.Grams(carbs.AverageGrams)} am Tag. Am meisten am {ShareFormat.ShortWeekdayDate(carbs.Peak.Date)} " +
            $"mit {ShareFormat.Grams(carbs.Peak.Value)}, ein Tag {training}.";
    }

    /// <summary>"5 von 9 Muskeln im Bereich von 10 bis 20 Sätzen"; without trained muscles "Muskeln der Woche".</summary>
    internal static string MusclesHeading(IReadOnlyList<SharedMuscle> muscles) => muscles.Count == 0
        ? "Muskeln der Woche"
        : $"{muscles.Count(muscle => muscle.Level == "high")} von {muscles.Count} Muskeln im Bereich von 10 bis 20 Sätzen";
}
