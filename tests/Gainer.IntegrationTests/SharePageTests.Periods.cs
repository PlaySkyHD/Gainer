using Gainer.Api.Sharing;
using Gainer.Core.Sharing;

namespace Gainer.IntegrationTests;

/// <summary>The week and month pages: headlines, sections, sentences, energy with its origin and hidden content.</summary>
public sealed partial class SharePageTests
{
    private static readonly DateOnly Monday = new(2026, 11, 30);
    private static readonly DateOnly November = new(2026, 11, 1);

    [TestMethod]
    public void WeekPageShowsHeadlineDaysExplanationsMusclesSourcesAndUnits()
    {
        ShareSnapshot snapshot = WeekSnapshot(new ShareLinkInclude(false, true, true));

        string html = SharePage.Render(snapshot, Page(snapshot, null, Created.AddDays(30)), Origin);

        Assert.AreEqual("KW 49: 4 Krafttrainings, 2 Läufe und Protein an 6 von 7 Tagen", SharePageWeek.Headline(snapshot.Week!));
        Assert.Contains("<p class=\"kicker\">Woche</p>", html);
        Assert.Contains("30. November – 6. Dezember 2026 · KW 49", html);
        Assert.Contains("Bestwert der Woche: 1RM Bankdrücken 105 kg", html);
        Assert.Contains("+8 % Volumen gegenüber der Vorwoche", html);
        Assert.Contains("Die Woche Tag für Tag", html);
        Assert.Contains("3.140 / 3.000 kcal · im Ziel", html);
        Assert.Contains("3.160 / 3.000 kcal · darüber", html);
        Assert.Contains("2.500 / 3.000 kcal · darunter", html);
        Assert.Contains("Makros je Tag", html);
        Assert.Contains("Kurz erklärt", html);
        Assert.Contains("Über die Woche 1.500 kcal unter dem Ziel, rechnerisch rund 190 g Körperfett weniger", html);
        Assert.Contains("Unter dem Ziel: Mi., 2. Dez. mit 140 g", html);
        Assert.Contains("(Ziel Ø 170 g, 2,1 g/kg)", html);
        Assert.Contains("Am meisten am Di., 1. Dez. mit 420 g, ein Tag mit Training (Push A)", html);
        Assert.Contains("An 5 von 7 Tagen, Ø 3,2 Mahlzeiten am Tag, meist von 07:30 bis 20:00 Uhr.", html);
        Assert.Contains("1 von 2 Muskeln im Bereich von 10 bis 20 Sätzen", html);
        Assert.Contains("75 % des Eiweißes kamen aus drei Lebensmitteln", html);
        Assert.Contains("Skyr", html);
        Assert.Contains("420 kcal · Apple Watch", html);
        Assert.Contains("310 kcal · aus Dauer und Gewicht geschätzt", html);
        Assert.DoesNotContain("geschätzte Energie, weil das Körpergewicht ausgeblendet ist", html);
        Assert.Contains("<td>keine Angabe</td>", html);
        Assert.Contains("Ausgeblendet: nichts", html);
        Assert.Contains("<meta property=\"og:description\" content=\"Woche · 30. November – 6. Dezember 2026\">", html);
    }

    [TestMethod]
    public void WeekPageWithoutSwitchesHasNoSourcesAndNoGramsPerKilogram()
    {
        ShareSnapshot snapshot = WeekSnapshot(new ShareLinkInclude(false, false, false));

        string html = SharePage.Render(snapshot, Page(snapshot, null, Created.AddDays(30)), Origin);

        Assert.DoesNotContain("Skyr", html);
        Assert.DoesNotContain("des Eiweißes kamen", html);
        Assert.DoesNotContain("g/kg", html);
        Assert.Contains("Ausgeblendet: Eiweißquellen, Körpergewicht, geschätzte Energie</p>", html);
        Assert.DoesNotContain("Notizen", html);
        Assert.Contains("420 kcal · Apple Watch", html);
        Assert.Contains("<td>ausgeblendet</td>", html);
        Assert.Contains("<p class=\"note\">„ausgeblendet“: geschätzte Energie, weil das Körpergewicht ausgeblendet ist.</p>", html);
        Assert.DoesNotContain("310 kcal", html);
        Assert.DoesNotContain("730 kcal", html, "no energy sum with the hidden estimate");
    }

    [TestMethod]
    public void WeekPageWithAHiddenMacroTargetDrawsNoMarkThereAndNamesNoMacroTarget()
    {
        // Wednesday's calculated target is shared without body weight: only its kcal stay, the average has no macros (#931).
        ShareSnapshot snapshot = WeekSnapshot(new ShareLinkInclude(false, false, false));
        SharedWeek week = snapshot.Week!;
        SharedWeekDay[] days = week.Days
            .Select(day => day.Date == Monday.AddDays(2) ? day with { Target = day.Target!.KcalOnly(), ProteinHit = null } : day)
            .ToArray();
        snapshot = snapshot with
        {
            Week = week with
            {
                Days = days,
                Nutrition = week.Nutrition! with { AverageTarget = week.Nutrition.AverageTarget!.KcalOnly(), TargetMacrosHidden = true },
                Explained = week.Explained! with
                {
                    Protein = week.Explained.Protein! with { AverageTargetGrams = null, MissedDays = [] },
                    Fat = week.Explained.Fat! with { AverageTargetGrams = null },
                },
            },
        };

        string html = SharePage.Render(snapshot, Page(snapshot, null, null), Origin);

        Assert.Contains("2.500 / 3.000 kcal · darunter", html);
        Assert.Contains("<span>Mi., 2. Dez. · E 170 g · K 330 g · F 85 g</span><span></span>", html);
        Assert.Contains("<span>Di., 1. Dez. · E 170 g · K 330 g · F 85 g</span><span>Ziel 3.000 kcal</span>", html);
        Assert.Contains("Ohne sichtbare Makroziele kein Strich.", html);
        Assert.DoesNotContain("Ziel Ø 170 g", html);
        Assert.DoesNotContain("bei Ø 90 g Ziel", html);
        Assert.Contains("Ausgeblendet: Eiweißquellen, Körpergewicht, geschätzte Energie, Makroziele</p>", html);
    }

    [TestMethod]
    public void MonthPageWithHiddenMacroTargetsNamesOnlyTheAverageKcalTarget()
    {
        ShareSnapshot snapshot = MonthSnapshot(withWeight: false);
        SharedPeriodNutrition nutrition = snapshot.Month!.Nutrition!;
        snapshot = snapshot with
        {
            Month = snapshot.Month with
            {
                Nutrition = nutrition with { AverageTarget = nutrition.AverageTarget!.KcalOnly(), TargetMacrosHidden = true },
            },
        };

        string html = SharePage.Render(snapshot, Page(snapshot, null, null), Origin);

        Assert.Contains("Ziel Ø 3.000 kcal", html);
        Assert.DoesNotContain("Ziel Ø 170 g", html);
        Assert.Contains("Ausgeblendet: Eiweißquellen, Körpergewicht, Makroziele</p>", html);
    }

    [TestMethod]
    public void WeekWithoutNutritionLeavesOutTheExplanation()
    {
        ShareSnapshot snapshot = WeekSnapshot(new ShareLinkInclude(false, false, false));
        snapshot = snapshot with { Week = snapshot.Week! with { Explained = null, Nutrition = null } };

        string html = SharePage.Render(snapshot, Page(snapshot, null, null), Origin);

        Assert.DoesNotContain("Kurz erklärt", html);
        Assert.Contains("<b>keine Angabe</b><span>Kalorien Ø</span>", html);
    }

    [TestMethod]
    public void MonthPageShowsHeadlineCalendarLiftsWeightAndNutrition()
    {
        ShareSnapshot snapshot = MonthSnapshot(withWeight: true);

        string html = SharePage.Render(snapshot, Page(snapshot, null, Created.AddDays(7)), Origin);

        Assert.AreEqual("November: 15 Trainings, 8 Läufe, 0,8 kg zugelegt", SharePageMonth.Headline(snapshot.Month!));
        Assert.Contains("<p class=\"kicker\">Monat</p>", html);
        Assert.Contains("1. November – 30. November 2026", html);
        Assert.Contains("Stärkste Steigerung: Bankdrücken +5 % (1RM ca.)", html);
        Assert.Contains("Gewicht im Plan zum Ziel", html);
        Assert.Contains("Ø 5,4 Einheiten pro Woche", html);
        Assert.Contains("Kalender", html);
        Assert.Contains("aria-label=\"Kalender November 2026: Krafttraining an 2 Tagen, Cardio an 1 Tag\"", html);
        Assert.Contains("Volumen je Woche", html);
        Assert.Contains("Grundübungen", html);
        Assert.Contains("3. Nov.: 116,7 kg", html);
        Assert.Contains("24. Nov.: 122,5 kg", html);
        Assert.Contains("<td>+5 %</td>", html);
        Assert.Contains("Gewicht Ø 7 Tage am Monatsende", html);
        Assert.Contains("Aufbau von 80 kg auf 85 kg bis 1. März 2027", html);
        Assert.Contains("Ernährung im Schnitt", html);
        Assert.Contains("an 24 von 30 Tagen erfasst", html);
        Assert.Contains("<meta property=\"og:description\" content=\"Monat · November 2026\">", html);
        Assert.Contains("Ausgeblendet: Eiweißquellen", html);
    }

    [TestMethod]
    public void MonthPageWithoutBodyWeightNamesNoWeight()
    {
        ShareSnapshot snapshot = MonthSnapshot(withWeight: false);

        string html = SharePage.Render(snapshot, Page(snapshot, null, null), Origin);

        Assert.AreEqual("November: 15 Trainings, 8 Läufe", SharePageMonth.Headline(snapshot.Month!));
        Assert.DoesNotContain("zugelegt", html);
        Assert.DoesNotContain("Gewicht Ø", html);
        Assert.DoesNotContain("Zum Ziel", html);
        Assert.DoesNotContain("Aufbau", html);
        Assert.Contains("Ausgeblendet: Eiweißquellen, Körpergewicht", html);
    }

    [TestMethod]
    public void WeightChangeWordsAndProteinHeadingFollowTheirRules()
    {
        Assert.AreEqual("Gewicht gehalten", SharePageMonth.WeightChange(0.04m));
        Assert.AreEqual("0 kg", ShareFormat.Signed(0.04m) + " kg");
        Assert.AreEqual("−0,1 kg", ShareFormat.Signed(-0.05m) + " kg");
        Assert.AreEqual("1,2 kg abgenommen", SharePageMonth.WeightChange(-1.2m));
        Assert.AreEqual("Eiweißquellen", SharePagePeriod.ProteinSourcesHeading(new SharedProteinSources(
            [new SharedProteinSource("Skyr", 100m, 3)], 0m, 0, 100m)));
        Assert.AreEqual("Muskeln der Woche", SharePageWeek.MusclesHeading([]));
        Assert.AreEqual("1 Cardio-Einheit", SharePagePeriod.CardioCount(new SharedCardioTotals(1, 30, null, false)));
    }

    private static ShareSnapshot WeekSnapshot(ShareLinkInclude include) => new()
    {
        SchemaVersion = 1,
        Kind = "week",
        CreatedAtUtc = Created,
        Include = include,
        Headline = "KW 49: 4 Krafttrainings, 2 Läufe und Protein an 6 von 7 Tagen",
        Workouts = [],
        Week = new SharedWeek
        {
            Start = Monday,
            Number = 49,
            StrengthWorkouts = 4,
            StrengthMinutes = 260,
            VolumeKg = 42000m,
            PreviousVolumeKg = 38900m,
            VolumeChangePercent = 8,
            Cardio = new SharedCardioTotals(2, 75, 14.2m, true),
            AverageSteps = 9800,
            Nutrition = new SharedPeriodNutrition
            {
                LoggedDays = 7,
                Days = 7,
                Average = new SharedMacros(2860m, 165m, 330m, 85m),
                AverageTarget = new SharedMacros(3000m, 170m, 360m, 90m),
                ProteinHitDays = 6,
                ProteinTargetDays = 7,
                ProteinPerKg = include.BodyWeight ? 2.1m : null,
            },
            Records = [new SharedRecord("Bankdrücken", "oneRepMax", 105m)],
            Days =
            [
                Day(0, 1, 3140m, "within", true),
                Day(1, 1, 3160m, "above", true),
                Day(2, 0, 2500m, "below", false),
                Day(3, 1, 2700m, "below", true),
                Day(4, 1, 2800m, "below", true),
                Day(5, 0, null, null, null),
                Day(6, 0, null, null, null),
            ],
            Explained = new SharedWeekExplained
            {
                Calories = new SharedCaloriesNote(2860m, 3000m, -1500m, 190),
                Protein = new SharedProteinNote(165m, 170m, [new SharedDayValue(Monday.AddDays(2), 140m)]),
                Carbs = new SharedCarbsNote(330m, new SharedDayValue(Monday.AddDays(1), 420m), ["Push A"]),
                Fat = new SharedFatNote(85m, 90m),
                Logged = new SharedLoggedNote(5, 3.2m, "07:30", "20:00"),
            },
            Muscles =
            [
                new SharedMuscle("chest", 12m, "high", [new SharedMuscleExercise("Bankdrücken", "primary", 12m)]),
                new SharedMuscle("triceps", 6m, "medium", [new SharedMuscleExercise("Bankdrücken", "secondary", 6m)]),
            ],
            ProteinSources = include.Meals
                ? new SharedProteinSources(
                    [
                        new SharedProteinSource("Skyr", 300m, 6),
                        new SharedProteinSource("Hähnchen", 250m, 4),
                        new SharedProteinSource("Eier", 200m, 5),
                    ],
                    250m,
                    7,
                    1000m)
                : null,
            Units =
            [
                new SharedUnit { Kind = "strength", Date = Monday.AddDays(1), Start = "18:00", Name = "Push A", DurationMinutes = 65, VolumeKg = 12000m },
                new SharedUnit
                {
                    Kind = "cardio", Date = Monday.AddDays(2), Start = "07:00", Name = "Laufen", DurationMinutes = 40, DistanceKm = 8.1m,
                    EnergyKcal = 420m, EnergyMethod = "watch",
                },
                // An estimate is in the snapshot only with body weight shown (#930).
                include.BodyWeight
                    ? new SharedUnit
                    {
                        Kind = "cardio", Date = Monday.AddDays(4), Start = "07:00", Name = "Laufen", DurationMinutes = 35, DistanceKm = 6.1m,
                        EnergyKcal = 310m, EnergyMethod = "met",
                    }
                    : new SharedUnit
                    {
                        Kind = "cardio", Date = Monday.AddDays(4), Start = "07:00", Name = "Laufen", DurationMinutes = 35, DistanceKm = 6.1m,
                        EnergyHidden = true,
                    },
            ],
        },
    };

    private static SharedWeekDay Day(int offset, int workouts, decimal? kcal, string? status, bool? proteinHit) => new()
    {
        Date = Monday.AddDays(offset),
        Workouts = workouts,
        Intake = kcal is { } value ? new SharedMacros(value, 170m, 330m, 85m) : null,
        Target = kcal is null ? null : new SharedMacros(3000m, 170m, 360m, 90m),
        Status = status,
        ProteinHit = proteinHit,
        Steps = 9000 + offset,
    };

    private static ShareSnapshot MonthSnapshot(bool withWeight) => new()
    {
        SchemaVersion = 1,
        Kind = "month",
        CreatedAtUtc = Created,
        Include = new ShareLinkInclude(false, withWeight, false),
        Headline = "November",
        Workouts = [],
        Month = new SharedMonth
        {
            Start = November,
            Workouts = 15,
            VolumeKg = 182500m,
            Cardio = new SharedCardioTotals(8, 320, 62.4m, true),
            UnitsPerWeek = 5.4m,
            Calendar =
            [
                new SharedCalendarDay(November.AddDays(2), 2, 11000m, false, null),
                new SharedCalendarDay(November.AddDays(4), 0, null, true, 8.1m),
                new SharedCalendarDay(November.AddDays(23), 4, 14000m, false, null),
            ],
            Weeks =
            [
                new SharedWeekVolume(new DateOnly(2026, 10, 26), 44, 0m, null),
                new SharedWeekVolume(new DateOnly(2026, 11, 2), 45, 11000m, 8.1m),
                new SharedWeekVolume(new DateOnly(2026, 11, 23), 48, 14000m, null),
            ],
            Lifts =
            [
                new SharedLift("Bankdrücken", 24, 6, new SharedDayValue(November.AddDays(2), 116.67m), new SharedDayValue(November.AddDays(23), 122.5m), 5),
                new SharedLift("Kniebeuge", 12, 1, new SharedDayValue(November.AddDays(5), 140m), new SharedDayValue(November.AddDays(5), 140m), null),
            ],
            Weight = withWeight
                ? new SharedMonthWeight
                {
                    Points = [new SharedDayValue(November, 81.2m), new SharedDayValue(November.AddDays(29), 82m)],
                    Average = [new SharedDayValue(November, 81.2m), new SharedDayValue(November.AddDays(29), 82m)],
                    AverageKg = 82m,
                    ChangeKg = 0.8m,
                    Goal = new SharedWeightGoal("bulk", new DateOnly(2026, 10, 1), 80m, 85m, new DateOnly(2027, 3, 1), "onTrack"),
                }
                : null,
            Nutrition = new SharedPeriodNutrition
            {
                LoggedDays = 24,
                Days = 30,
                Average = new SharedMacros(2900m, 170m, 340m, 88m),
                AverageTarget = new SharedMacros(3000m, 170m, 360m, 90m),
                ProteinHitDays = 20,
                ProteinTargetDays = 24,
            },
        },
    };
}
