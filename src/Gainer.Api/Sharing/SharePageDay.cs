using System.Globalization;
using System.Text;
using Gainer.Core.Sharing;

namespace Gainer.Api.Sharing;

/// <summary>The day view: header, key figures, the workouts of the day, nutrition, movement and the daily target.</summary>
internal static class SharePageDay
{
    private const string NoValue = "keine Angabe";
    private const string SectionEnd = "</section>";

    public static void Write(StringBuilder html, ShareSnapshot snapshot)
    {
        SharedDay day = snapshot.Day!;
        string sub = ShareFormat.LongDate(day.Date) + DayKindText(day.DayKind);
        html.Append(CultureInfo.InvariantCulture, $$"""
            <header>
            <p class="kicker">Tag</p>
            <h1>{{SharePage.E(snapshot.Headline)}}</h1>
            <p class="sub">{{SharePage.E(sub)}}</p>
            </header>
            """);
        Stats(html, snapshot.Workouts, day);
        Training(html, snapshot);
        Nutrition(html, snapshot, day);
        Movement(html, snapshot.Include, day);
    }

    /// <summary>German label of a meal key of the snapshot.</summary>
    public static string MealLabel(string meal) => meal switch
    {
        "breakfast" => "Frühstück",
        "lunch" => "Mittagessen",
        "dinner" => "Abendessen",
        _ => "Snacks",
    };

    private static string DayKindText(string? kind) => kind switch
    {
        "training" => " · Trainingstag",
        "rest" => " · Ruhetag",
        _ => string.Empty,
    };

    private static void Stats(StringBuilder html, IReadOnlyList<SharedWorkout> workouts, SharedDay day)
    {
        html.Append("<ul class=\"stats\">");
        if (workouts.Count > 0)
        {
            SharePageWorkout.Stat(html, ShareFormat.Minutes(workouts.Sum(item => item.DurationMinutes)), TrainingNote(workouts));
        }

        SharedMacros? totals = day.Totals;
        SharePageWorkout.Stat(html, totals is null ? NoValue : ShareFormat.Kcal(totals.Kcal),
            WithTarget("Kalorien", day.Target is null ? null : ShareFormat.Kcal(day.Target.Kcal)));
        SharePageWorkout.Stat(html, GramsOrNone(totals?.ProteinGrams),
            WithTarget("Eiweiß", day.Target?.ProteinGrams is { } protein ? "mindestens " + ShareFormat.Grams(protein) : null));
        SharePageWorkout.Stat(html, GramsOrNone(totals?.CarbsGrams), "Kohlenhydrate");
        SharePageWorkout.Stat(html, GramsOrNone(totals?.FatGrams), "Fett");
        SharePageWorkout.Stat(html, day.WaterMl is { } water ? Liters(water) : NoValue, "Wasser");
        SharePageWorkout.Stat(html, day.Steps is { } steps ? ShareFormat.Number(steps, 0) : NoValue,
            day.ActiveEnergyKcal is { } energy ? $"Schritte, {ShareFormat.Kcal(energy)} aktive Energie" : "Schritte");
        html.Append("</ul>");
    }

    private static string TrainingNote(IReadOnlyList<SharedWorkout> workouts)
    {
        decimal?[] volumes = workouts.Select(item => item.VolumeKg).Where(value => value is not null).ToArray();
        string volume = volumes.Length == 0 ? string.Empty : ", " + ShareFormat.Kg(volumes.Sum()!.Value);
        return $"Training{volume}, {workouts.Sum(item => item.WorkingSets)} Arbeitssätze";
    }

    private static string WithTarget(string label, string? target) => target is null ? label : $"{label}, Ziel {target}";

    private static string GramsOrNone(decimal? grams) => grams is { } value ? ShareFormat.Grams(value) : NoValue;

    private static string Liters(int milliliters) => ShareFormat.Number(milliliters / 1000m, 2) + " l";

    private static void Training(StringBuilder html, ShareSnapshot snapshot)
    {
        foreach (SharedWorkout workout in snapshot.Workouts)
        {
            string time = ShareFormat.Time(workout.StartLocal) + "–" + ShareFormat.Time(workout.EndLocal) + " · " +
                ShareFormat.Minutes(workout.DurationMinutes);
            html.Append(CultureInfo.InvariantCulture, $"<section class=\"part\"><h2>{SharePage.E("Training: " + workout.Title)}</h2>");
            html.Append(CultureInfo.InvariantCulture, $"<p class=\"sub\">{SharePage.E(time)}</p>{SharePageWorkout.Findings(workout)}");
            SharePageWorkout.Stats(html, workout);
            SharePageWorkout.WriteSections(html, workout, snapshot.Include, headingLevel: 3);
            html.Append(SectionEnd);
        }

        if (snapshot.Day!.Cardio.Count == 0)
        {
            return;
        }

        html.Append("<section class=\"part\"><h2>Cardio</h2><div class=\"card\"><ul class=\"rows\">");
        foreach (SharedCardio session in snapshot.Day.Cardio)
        {
            string details = ShareFormat.Minutes(session.DurationMinutes) +
                (session.DistanceKm is { } km ? " · " + ShareFormat.Number(km, 2) + " km" : string.Empty);
            html.Append(CultureInfo.InvariantCulture, $"<li><span>{SharePage.E(session.Activity)} · {SharePage.E(session.Start)}</span><span>{SharePage.E(details)}</span></li>");
        }

        html.Append("</ul><p class=\"note\">Details zu Cardio-Einheiten folgen in einer späteren Ansicht.</p></div></section>");
    }

    private static void Nutrition(StringBuilder html, ShareSnapshot snapshot, SharedDay day)
    {
        html.Append("<section class=\"part\"><h2>Ernährung</h2><div class=\"grid\">");
        html.Append("<section class=\"card wide\"><h3>Kalorien über den Tag</h3>");
        if (day.Curve.Count == 0)
        {
            html.Append("<p class=\"note\">Keine Einträge an diesem Tag.</p>");
        }
        else
        {
            html.Append(SharePageSvg.Curve(day, snapshot.Workouts));
            html.Append("<p class=\"note\">Aufsummiert nach Uhrzeit. Gestrichelt: Tagesziel. Hinterlegt: Training.</p>");
        }

        html.Append(SectionEnd);
        Macros(html, day);
        ProteinPerMeal(html, day);
        Meals(html, day.Meals);
        WaterAndCaffeine(html, day);
        html.Append("</div></section>");
    }

    private static void Macros(StringBuilder html, SharedDay day)
    {
        html.Append("<section class=\"card\"><h3>Makros</h3>");
        if (day.Totals is not { } totals)
        {
            html.Append($"<p>{NoValue}</p></section>");
            return;
        }

        SharedMacros? target = day.Target;
        MacroBar(html, "Kalorien", totals.Kcal, target?.Kcal, "bk", "kcal");
        MacroBar(html, "Eiweiß", totals.ProteinGrams, target?.ProteinGrams, "bp", "g");
        MacroBar(html, "Kohlenhydrate", totals.CarbsGrams, target?.CarbsGrams, "bc", "g");
        MacroBar(html, "Fett", totals.FatGrams, target?.FatGrams, "bf", "g");
        if (Shares(totals) is { } shares)
        {
            html.Append(CultureInfo.InvariantCulture, $"<p class=\"note\">Anteil der Kalorien: {SharePage.E(shares)}</p>");
        }

        html.Append(day.TargetMacrosHidden
            ? "<p class=\"note\">Makroziele ausgeblendet, weil das Körpergewicht ausgeblendet ist.</p></section>"
            : "<p class=\"note\">Eiweiß ist ein Mindestziel: mehr ist in Ordnung. Kalorien, Kohlenhydrate und Fett sind Zielwerte für den Tag.</p></section>");
    }

    private static void MacroBar(StringBuilder html, string label, decimal? value, decimal? target, string cssClass, string unit)
    {
        string text = value is { } amount ? ShareFormat.Number(amount, 0) + " " + unit : NoValue;
        if (target is { } goal) text += $" von {ShareFormat.Number(goal, 0)} {unit}";
        html.Append(CultureInfo.InvariantCulture, $"<div class=\"barrow\"><div class=\"bl\"><span>{SharePage.E(label)}</span> <span>{SharePage.E(text)}</span></div>");
        html.Append(SharePageSvg.Bar(value ?? 0m, target, cssClass, $"{label}: {text}"));
        html.Append("</div>");
    }

    /// <summary>Shares of the kcal from protein (4 kcal/g), carbohydrates (4 kcal/g) and fat (9 kcal/g).</summary>
    internal static string? Shares(SharedMacros totals)
    {
        decimal protein = (totals.ProteinGrams ?? 0m) * 4m;
        decimal carbs = (totals.CarbsGrams ?? 0m) * 4m;
        decimal fat = (totals.FatGrams ?? 0m) * 9m;
        decimal sum = protein + carbs + fat;
        if (sum <= 0m) return null;
        return $"Eiweiß {Share(protein, sum)}, Kohlenhydrate {Share(carbs, sum)}, Fett {Share(fat, sum)}";
    }

    private static string Share(decimal part, decimal sum) =>
        decimal.Round(part / sum * 100m, 0, MidpointRounding.AwayFromZero).ToString(CultureInfo.InvariantCulture) + " %";

    private static void ProteinPerMeal(StringBuilder html, SharedDay day)
    {
        if (day.Meals is not { Count: > 0 } meals || day.ProteinGuideGrams is not { } guide)
        {
            return;
        }

        int reached = meals.Count(meal => meal.Totals.ProteinGrams >= guide);
        string heading = $"{reached} von {meals.Count} Mahlzeiten mit mindestens {ShareFormat.Grams(guide)} Eiweiß";
        html.Append(CultureInfo.InvariantCulture, $"<section class=\"card\"><h3>{SharePage.E(heading)}</h3>");
        foreach (SharedMeal meal in meals)
        {
            string label = MealLabel(meal.Meal);
            string text = GramsOrNone(meal.Totals.ProteinGrams);
            html.Append(CultureInfo.InvariantCulture, $"<div class=\"barrow\"><div class=\"bl\"><span>{SharePage.E(label)}</span> <span>{SharePage.E(text)}</span></div>");
            html.Append(SharePageSvg.Bar(meal.Totals.ProteinGrams ?? 0m, guide, "bp", $"{label}: {text}"));
            html.Append("</div>");
        }

        html.Append("<p class=\"note\">Richtwert 0,4 g Eiweiß je kg Körpergewicht und Mahlzeit.</p></section>");
    }

    private static void Meals(StringBuilder html, IReadOnlyList<SharedMeal>? meals)
    {
        if (meals is not { Count: > 0 })
        {
            return;
        }

        html.Append("<section class=\"card wide\"><h3>Mahlzeiten</h3>");
        foreach (SharedMeal meal in meals)
        {
            html.Append(CultureInfo.InvariantCulture, $"<h4>{SharePage.E(MealLabel(meal.Meal) + " · " + meal.Time)}</h4><ul class=\"rows\">");
            foreach (SharedFood food in meal.Foods)
            {
                html.Append(CultureInfo.InvariantCulture, $"<li><span>{SharePage.E(food.Name)} <small>{SharePage.E(Amount(food))}</small></span><span>{SharePage.E(ShareFormat.Kcal(food.Kcal))}</span></li>");
            }

            html.Append(CultureInfo.InvariantCulture, $"</ul><p class=\"note\">{SharePage.E(MacroLine(meal.Totals))}</p>");
        }

        html.Append(SectionEnd);
    }

    private static string Amount(SharedFood food) => food.Pieces is { } pieces
        ? $"{ShareFormat.Number(pieces)} Stück ({ShareFormat.Grams(food.Grams)})"
        : ShareFormat.Grams(food.Grams);

    private static string MacroLine(SharedMacros totals) =>
        $"Summe {ShareFormat.Kcal(totals.Kcal)} · Eiweiß {GramsOrNone(totals.ProteinGrams)} · " +
        $"Kohlenhydrate {GramsOrNone(totals.CarbsGrams)} · Fett {GramsOrNone(totals.FatGrams)}";

    private static void WaterAndCaffeine(StringBuilder html, SharedDay day)
    {
        html.Append("<section class=\"card\"><h3>Wasser und Koffein</h3><ul class=\"rows\">");
        Row(html, "Wasser", day.WaterMl is { } water ? Liters(water) : NoValue);
        if (day.Caffeine is { } caffeine)
        {
            Row(html, "Koffein am Tag", caffeine.TotalMilligrams + " mg");
            Row(html, $"Rest zur Schlafenszeit ({caffeine.Bedtime})", caffeine.BedtimeMilligrams + " mg");
            foreach (SharedCaffeineEntry entry in caffeine.Entries ?? [])
            {
                Row(html, $"{entry.Name} · {entry.Time}", ShareFormat.Number(entry.Milligrams, 0) + " mg");
            }
        }
        else
        {
            Row(html, "Koffein", NoValue);
        }

        html.Append("</ul></section>");
    }

    private static void Movement(StringBuilder html, ShareLinkInclude include, SharedDay day)
    {
        html.Append("<section class=\"part\"><h2>Bewegung und Tagesziel</h2><div class=\"grid\">");
        html.Append("<section class=\"card\"><h3>Bewegung</h3><ul class=\"rows\">");
        Row(html, "Schritte", day.Steps is { } steps ? ShareFormat.Number(steps, 0) : NoValue);
        Row(html, "Aktive Energie", day.ActiveEnergyKcal is { } energy ? ShareFormat.Kcal(energy) : NoValue);
        if (include.BodyWeight)
        {
            Row(html, "Gewicht", day.WeightKg is { } weight ? ShareFormat.Kg(weight) : NoValue);
        }

        html.Append("</ul></section>");
        Target(html, day);
        html.Append("</div></section>");
    }

    private static void Target(StringBuilder html, SharedDay day)
    {
        html.Append("<section class=\"card\"><h3>Tagesziel</h3>");
        if (day.Target is not { } target)
        {
            html.Append($"<p>{NoValue}</p></section>");
            return;
        }

        html.Append(CultureInfo.InvariantCulture, $"<p><b>{SharePage.E(ShareFormat.Kcal(target.Kcal))}</b>{SharePage.E(TargetMacros(target))}</p>");
        switch (day.Composition)
        {
            case { Manual: true }:
                html.Append("<p class=\"note\">Ziel von Hand festgelegt.</p>");
                break;
            case { } composition:
                Composition(html, composition, day.Totals?.Kcal);
                break;
            default:
                if (day.ActivityAdjustmentKcal is { } adjustment)
                {
                    html.Append(CultureInfo.InvariantCulture, $"<p class=\"note\">{SharePage.E($"Darin Ausgleich für Aktivität: {ShareFormat.Signed(adjustment, 0)} kcal")}</p>");
                }

                break;
        }

        html.Append(SectionEnd);
    }

    private static string TargetMacros(SharedMacros target)
    {
        var parts = new List<string>();
        if (target.ProteinGrams is { } protein) parts.Add("Eiweiß " + ShareFormat.Grams(protein));
        if (target.CarbsGrams is { } carbs) parts.Add("Kohlenhydrate " + ShareFormat.Grams(carbs));
        if (target.FatGrams is { } fat) parts.Add("Fett " + ShareFormat.Grams(fat));
        return parts.Count == 0 ? string.Empty : " · " + string.Join(" · ", parts);
    }

    /// <summary>The calculated target as a stacked bar with one explained row per part, as in the app's derivation sheet.</summary>
    private static void Composition(StringBuilder html, SharedTargetComposition composition, decimal? eaten)
    {
        string everyday = composition.QuickMode && composition.Factor is { } factor
            ? $"Alltag ×{ShareFormat.Number(factor, 2)}"
            : "Alltag";
        string everydayNote = composition.QuickMode
            ? "Bewegung über den Aktivitätsfaktor, Training eingeschlossen"
            : "Bewegung im Alltag ohne Training";
        var rows = new List<(string Label, string Note, int Kcal, string CssClass)>
        {
            ("Grundumsatz", "Energie in völliger Ruhe", composition.BmrKcal ?? 0, "s1"),
            (everyday, everydayNote, composition.EverydayKcal ?? 0, "s2"),
        };
        if (composition.SportKcal is { } sport) rows.Add(("Sport", "Training im Schnitt je Tag", sport, "s3"));
        if (composition.GoalAdjustmentKcal is { } goal) rows.Add(("Anpassung für das Ziel", "Überschuss oder Defizit für das Körperziel", goal, "s4"));
        if (composition.ActivityAdjustmentKcal is { } activity) rows.Add(("Ausgleich", "Aktivität des Tages über dem Alltag", activity, "s5"));

        decimal target = composition.TargetKcal ?? 0;
        string label = $"Zusammensetzung des Tagesziels: {string.Join(", ", rows.Select(row => $"{row.Label} {Kcal(row.Kcal, row.Label)}"))}, Ziel {ShareFormat.Kcal(target)}";
        html.Append("<div class=\"barrow\">");
        html.Append(SharePageSvg.Stack(rows.Select(row => ((decimal)row.Kcal, row.CssClass)).ToArray(), target, eaten, label));
        html.Append("</div><ul class=\"rows\">");
        foreach ((string rowLabel, string note, int kcal, string cssClass) in rows)
        {
            html.Append(CultureInfo.InvariantCulture, $"<li><span><svg class=\"sw\" viewBox=\"0 0 12 12\" aria-hidden=\"true\"><rect class=\"{cssClass}\" width=\"12\" height=\"12\" rx=\"3\"/></svg>{SharePage.E(rowLabel)}<br><small>{SharePage.E(note)}</small></span><span>{SharePage.E(Kcal(kcal, rowLabel))}</span></li>");
        }

        Row(html, "Ziel", ShareFormat.Kcal(target));
        html.Append("</ul><p class=\"note\">Strich: Ziel. Gestrichelt: gegessen");
        html.Append(eaten is { } value ? $" ({SharePage.E(ShareFormat.Kcal(value))})." : " (keine Einträge).");
        html.Append("</p>");
    }

    private static string Kcal(int kcal, string label) =>
        label is "Anpassung für das Ziel" or "Ausgleich" ? ShareFormat.Signed(kcal, 0) + " kcal" : ShareFormat.Kcal(kcal);

    private static void Row(StringBuilder html, string label, string value) =>
        html.Append(CultureInfo.InvariantCulture, $"<li><span>{SharePage.E(label)}</span><span>{SharePage.E(value)}</span></li>");
}
