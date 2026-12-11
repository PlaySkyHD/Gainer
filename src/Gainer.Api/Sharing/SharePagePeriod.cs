using System.Globalization;
using System.Text;
using Gainer.Core.Sharing;

namespace Gainer.Api.Sharing;

/// <summary>Texts and sections shared by the week and the month page.</summary>
internal static class SharePagePeriod
{
    public const string NoValue = "keine Angabe";

    /// <summary>"1 Lauf", "4 Läufe".</summary>
    public static string Count(int count, string one, string many) =>
        count.ToString(CultureInfo.InvariantCulture) + " " + (count == 1 ? one : many);

    /// <summary>"a", "a und b", "a, b und c".</summary>
    public static string Join(IReadOnlyList<string> parts) => parts.Count switch
    {
        0 => string.Empty,
        1 => parts[0],
        _ => string.Join(", ", parts.Take(parts.Count - 1)) + " und " + parts[^1],
    };

    /// <summary>"2 Läufe" when all sessions are runs, else "2 Cardio-Einheiten".</summary>
    public static string CardioCount(SharedCardioTotals cardio) => cardio.OnlyRunning
        ? Count(cardio.Sessions, "Lauf", "Läufe")
        : Count(cardio.Sessions, "Cardio-Einheit", "Cardio-Einheiten");

    /// <summary>The origin of a unit's energy as the app names it (unit_energy_text.dart).</summary>
    public static string EnergyMethod(string? method) => method switch
    {
        "manual" => "von Hand",
        "watch" => "Apple Watch",
        "imported" => "aus Apple Health",
        "power" => "aus Leistung geschätzt",
        "heartRate" => "aus Puls geschätzt",
        "speed" => "aus Tempo geschätzt",
        "met" => "aus Dauer und Gewicht geschätzt",
        _ => NoValue,
    };

    /// <summary>"420 kcal · Apple Watch"; a left-out estimate "ausgeblendet" (#930); without energy "keine Angabe".</summary>
    public static string Energy(SharedUnit unit) => unit switch
    {
        { EnergyHidden: true } => EnergyHidden,
        { EnergyKcal: { } kcal } => ShareFormat.Kcal(kcal) + " · " + EnergyMethod(unit.EnergyMethod),
        _ => NoValue,
    };

    /// <summary>The cell of a unit whose estimated energy is left out.</summary>
    public const string EnergyHidden = "ausgeblendet";

    public static string Distance(decimal km) => ShareFormat.Number(km, 1) + " km";

    /// <summary>Kcal and protein on average with their targets; "keine Angabe" without logged days.</summary>
    public static void NutritionStats(StringBuilder html, SharedPeriodNutrition? nutrition)
    {
        if (nutrition is null)
        {
            SharePageWorkout.Stat(html, NoValue, "Kalorien Ø");
            SharePageWorkout.Stat(html, NoValue, "Eiweiß Ø");
            return;
        }

        SharedMacros? target = nutrition.AverageTarget;
        SharePageWorkout.Stat(
            html,
            ShareFormat.Kcal(nutrition.Average.Kcal),
            target is null ? "Kalorien Ø" : "Kalorien Ø, Ziel Ø " + ShareFormat.Kcal(target.Kcal));
        string proteinLabel = target?.ProteinGrams is { } goal ? "Eiweiß Ø, Ziel Ø " + ShareFormat.Grams(goal) : "Eiweiß Ø";
        if (nutrition.ProteinPerKg is { } perKg) proteinLabel += ", " + ShareFormat.Number(perKg) + " g/kg";
        SharePageWorkout.Stat(
            html,
            nutrition.Average.ProteinGrams is { } protein ? ShareFormat.Grams(protein) : NoValue,
            proteinLabel);
    }

    /// <summary>All strength workouts and cardio sessions with day, duration, work and energy with its origin.</summary>
    public static void Units(StringBuilder html, IReadOnlyList<SharedUnit> units, string h)
    {
        if (units.Count == 0) return;
        html.Append($"<section class=\"card wide\"><{h}>Einheiten</{h}><div class=\"scroll\"><table><thead><tr>" +
            "<th scope=\"col\">Tag</th><th scope=\"col\">Einheit</th><th scope=\"col\">Dauer</th>" +
            "<th scope=\"col\">Leistung</th><th scope=\"col\">Energie</th></tr></thead><tbody>");
        bool leftOut = false;
        bool energyHidden = false;
        foreach (SharedUnit unit in units)
        {
            leftOut |= unit.VolumeWithoutBodyweight;
            energyHidden |= unit.EnergyHidden;
            html.Append(CultureInfo.InvariantCulture, $"<tr><td>{SharePage.E(ShareFormat.ShortWeekdayDate(unit.Date) + " " + unit.Start)}</td>" +
                $"<td>{SharePage.E(unit.Name)}</td><td>{SharePage.E(ShareFormat.Minutes(unit.DurationMinutes))}</td>" +
                $"<td>{SharePage.E(Work(unit))}</td><td>{SharePage.E(Energy(unit))}</td></tr>");
        }

        html.Append("</tbody></table></div>");
        if (leftOut)
        {
            html.Append("<p class=\"note\">* Ohne Übungen mit Körpergewicht, weil das Körpergewicht ausgeblendet ist.</p>");
        }

        html.Append("<p class=\"note\">Energie mit ihrer Herkunft wie in der App; ohne Messung „keine Angabe“.</p>");
        if (energyHidden)
        {
            html.Append("<p class=\"note\">„ausgeblendet“: geschätzte Energie, weil das Körpergewicht ausgeblendet ist.</p>");
        }

        html.Append("</section>");
    }

    /// <summary>Average kcal and macros with their targets and the logged days.</summary>
    public static void NutritionAverages(StringBuilder html, SharedPeriodNutrition? nutrition, string heading, string h)
    {
        if (nutrition is null) return;
        html.Append(CultureInfo.InvariantCulture, $"<section class=\"card\"><{h}>{SharePage.E(heading)}</{h}>");
        SharedMacros average = nutrition.Average;
        SharedMacros? target = nutrition.AverageTarget;
        AverageBar(html, "Kalorien", average.Kcal, target?.Kcal, "bk", " kcal");
        AverageBar(html, "Eiweiß", average.ProteinGrams, target?.ProteinGrams, "bp", " g");
        AverageBar(html, "Kohlenhydrate", average.CarbsGrams, target?.CarbsGrams, "bc", " g");
        AverageBar(html, "Fett", average.FatGrams, target?.FatGrams, "bf", " g");
        string logged = $"Schnitt der Tage mit Einträgen, an {nutrition.LoggedDays} von {nutrition.Days} Tagen erfasst. " +
            "Tage ohne Eintrag zählen nicht mit.";
        html.Append(CultureInfo.InvariantCulture, $"<p class=\"note\">{SharePage.E(logged)}</p></section>");
    }

    private static void AverageBar(StringBuilder html, string label, decimal? value, decimal? target, string cssClass, string unit)
    {
        if (value is not { } amount) return;
        string text = ShareFormat.Number(amount, 0) + unit;
        string goal = target is { } t ? "Ziel Ø " + ShareFormat.Number(t, 0) + unit : string.Empty;
        html.Append(CultureInfo.InvariantCulture, $"<div class=\"barrow\"><div class=\"bl\"><span>{SharePage.E(label + " Ø " + text)}</span>" +
            $"<span>{SharePage.E(goal)}</span></div>{SharePageSvg.Bar(amount, target, cssClass, $"{label} Ø {text} {goal}".Trim())}</div>");
    }

    private static string Work(SharedUnit unit)
    {
        if (unit.DistanceKm is { } km) return Distance(km);
        if (unit.VolumeKg is { } kg) return ShareFormat.Kg(kg) + (unit.VolumeWithoutBodyweight ? " *" : string.Empty);
        return "–";
    }

    /// <summary>The largest protein sources with their meals; only with the protein sources switch.</summary>
    public static void ProteinSources(StringBuilder html, SharedProteinSources? sources, string period, string h)
    {
        if (sources is null) return;
        html.Append(CultureInfo.InvariantCulture, $"<section class=\"card wide\"><{h}>{SharePage.E(ProteinSourcesHeading(sources))}</{h}>");
        decimal largest = sources.Items.Count == 0 ? 1m : sources.Items[0].Grams;
        foreach (SharedProteinSource source in sources.Items)
        {
            SourceRow(html, source.Name, source.Grams, source.Meals, largest);
        }

        if (sources.OtherGrams > 0) SourceRow(html, "Sonstiges", sources.OtherGrams, sources.OtherMeals, largest);
        html.Append(CultureInfo.InvariantCulture, $"<p class=\"note\">Eiweiß je Lebensmittel {SharePage.E(period)}, zusammen {SharePage.E(ShareFormat.Grams(sources.TotalGrams))}.</p></section>");
    }

    /// <summary>"62 % des Eiweißes kamen aus drei Lebensmitteln"; with fewer than three foods "Eiweißquellen".</summary>
    internal static string ProteinSourcesHeading(SharedProteinSources sources)
    {
        if (sources.Items.Count < 3 || sources.TotalGrams <= 0) return "Eiweißquellen";
        decimal share = sources.Items.Take(3).Sum(item => item.Grams) * 100m / sources.TotalGrams;
        return $"{ShareFormat.Number(share, 0)} % des Eiweißes kamen aus drei Lebensmitteln";
    }

    private static void SourceRow(StringBuilder html, string name, decimal grams, int meals, decimal largest)
    {
        string text = $"{ShareFormat.Grams(grams)} · {SharePagePeriod.Count(meals, "Mahlzeit", "Mahlzeiten")}";
        html.Append($"<div class=\"barrow\"><div class=\"bl\"><span>{SharePage.E(name)}</span><span>{SharePage.E(text)}</span></div>" +
            SharePageSvg.Relative(grams, largest, "bp", $"{name}: {text}") + "</div>");
    }
}
