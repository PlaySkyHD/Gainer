using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using Gainer.Api.Sharing;
using Gainer.Core.Sharing;

namespace Gainer.IntegrationTests;

/// <summary>The rendered share page: headings, set changes, hidden content, policy hashes, sources and identifiers.</summary>
[TestClass]
public sealed partial class SharePageTests
{
    private const string Origin = "https://gainer.markfort.xyz";
    private static readonly DateTime Created = new(2026, 12, 9, 19, 30, 0, DateTimeKind.Utc);

    [TestMethod]
    public void WorkoutPageShowsHeadingFindingsSetChangesAndFooter()
    {
        ShareSnapshot snapshot = WorkoutSnapshot(new ShareLinkInclude(false, false, false));

        string html = SharePage.Render(snapshot, Page(snapshot, null, Created.AddDays(30)), Origin);

        Assert.Contains("<h1>Push A mit neuem Bestwert in Bankdrücken</h1>", html);
        Assert.Contains("Dienstag, 8. Dezember 2026 · 18:00–19:08", html);
        Assert.Contains("+2 % Volumen gegenüber 5. Dez.", html);
        Assert.Contains("<td>+2,5 kg</td>", html);
        Assert.Contains("<td>+1 Wdh.</td>", html);
        Assert.Contains("<td>gleich</td>", html);
        Assert.Contains("<td>neu</td>", html);
        Assert.Contains("<td>–</td>", html);
        Assert.Contains("Bestwert", html);
        Assert.Contains("Brust", html);
        Assert.Contains("Momentaufnahme vom 9. Dezember 2026, 20:30. Spätere Änderungen erscheinen hier nicht.", html);
        Assert.Contains("Ausgeblendet: Notizen, Körpergewicht", html);
        Assert.Contains("Sichtbar für alle mit diesem Link, bis 8. Januar 2027. Nicht in Suchmaschinen.", html);
        Assert.Contains("<meta property=\"og:title\" content=\"Push A mit neuem Bestwert in Bankdrücken\">", html);
        Assert.Contains("<meta property=\"og:description\" content=\"Krafttraining · 8. Dezember 2026\">", html);
        Assert.Contains($"<meta property=\"og:image\" content=\"{Origin}/s/og.png\">", html);
        Assert.Contains("<meta name=\"robots\" content=\"noindex, nofollow, noarchive\">", html);
        Assert.DoesNotContain("Geheim", html);
    }

    [TestMethod]
    public void WorkoutPageShowsTimeAndDistanceWithTheirChanges()
    {
        var include = new ShareLinkInclude(false, false, false);
        SharedWorkout workout = Workout(include) with
        {
            Exercises =
            [
                new SharedExercise
                {
                    Name = "Unterarmstütz",
                    Sets =
                    [
                        new SharedSet { Type = "normal", DurationSeconds = 90, Previous = new SharedPreviousSet(null, null, 50) },
                        new SharedSet { Type = "normal", DurationSeconds = 45, Previous = new SharedPreviousSet(null, null, 45) },
                    ],
                },
                new SharedExercise
                {
                    Name = "Kofferlauf",
                    Sets =
                    [
                        new SharedSet { Type = "normal", WeightKg = 32m, DistanceMeters = 40, Previous = new SharedPreviousSet(32m, null, null, 30) },
                        new SharedSet { Type = "normal", WeightKg = 32m, DurationSeconds = 45, Previous = new SharedPreviousSet(32m, null, null, 30) },
                    ],
                },
            ],
        };
        // The page names the first record.
        (SharedRecord Record, string Text)[] records =
        [
            (new SharedRecord("Unterarmstütz", "maxDuration", 90m), "Neuer Bestwert: Längste Zeit Unterarmstütz 1:30 min"),
            (new SharedRecord("Kofferlauf", "maxLoad", 32m), "Neuer Bestwert: Höchstes Gewicht Kofferlauf 32 kg"),
            (new SharedRecord("Kofferlauf", "maxDistance", 40m), "Neuer Bestwert: Weiteste Strecke Kofferlauf 40 m"),
        ];
        string html = "";
        foreach ((SharedRecord record, string text) in records)
        {
            ShareSnapshot snapshot = WorkoutSnapshot(include) with { Workouts = [workout with { Records = [record] }] };
            html = SharePage.Render(snapshot, Page(snapshot, null, null), Origin);
            Assert.Contains(text, html);
        }

        Assert.Contains("<th scope=\"col\">Leistung</th>", html);
        Assert.DoesNotContain("kg × Wdh.", html);
        foreach (string cell in new[] { "1:30 min", "50 s", "+40 s", "gleich", "32 kg · 40 m", "+10 m", "32 kg · 45 s", "–" })
        {
            Assert.Contains($"<td>{cell}</td>", html, cell);
        }
    }

    [TestMethod]
    [DataRow(null, null, 45, null, null, null, "–")]
    [DataRow(null, null, null, null, null, 45, "–")]
    [DataRow(32, 40, 45, 32, 40, null, "gleich")]
    [DataRow(32, 40, null, 32, 40, 45, "gleich")]
    [DataRow(34, null, 45, 32, null, null, "+2 kg")]
    public void TimedChangeComparesOnlyValuesThatBothSetsHave(
        int? weight, int? distance, int? duration, int? weightBefore, int? distanceBefore, int? durationBefore, string expected)
    {
        var set = new SharedSet
        {
            Type = "normal",
            WeightKg = weight,
            DistanceMeters = distance,
            DurationSeconds = duration,
            Previous = new SharedPreviousSet(weightBefore, null, durationBefore, distanceBefore),
        };

        Assert.AreEqual(expected, SharePageWorkout.Change(set));
    }

    [TestMethod]
    [DataRow(false)]
    [DataRow(true)]
    public void VolumeComparisonWithoutRowsShowsNoTable(bool withoutBodyweight)
    {
        var include = new ShareLinkInclude(false, false, false);
        SharedWorkout workout = Workout(include);
        workout = workout with
        {
            VolumeKg = 0m,
            Comparison = workout.Comparison! with
            {
                PreviousVolumeKg = 0m,
                VolumeKg = 0m,
                WithoutBodyweight = withoutBodyweight,
                Rows = [],
            },
        };
        ShareSnapshot snapshot = WorkoutSnapshot(include) with { Workouts = [workout] };

        string html = SharePage.Render(snapshot, Page(snapshot, null, null), Origin);

        Assert.DoesNotContain("vorher 0 kg", html);
        Assert.DoesNotContain("<td>Gesamt</td>", html);
        Assert.AreEqual(withoutBodyweight, html.Contains("Volumen gegenüber dem letzten gleichen Training", StringComparison.Ordinal));
        Assert.AreEqual(withoutBodyweight, html.Contains("Ohne Übungen mit Körpergewicht, weil", StringComparison.Ordinal));
    }

    [TestMethod]
    public void PageNamesTheOwnerAndTheOpenEndAndEscapesText()
    {
        ShareSnapshot snapshot = WorkoutSnapshot(new ShareLinkInclude(true, true, false)) with
        {
            Headline = "Push <script>alert(1)</script> & mehr",
        };

        string html = SharePage.Render(snapshot, Page(snapshot, "Alex \"C\"", null), Origin);

        Assert.Contains("Push &lt;script&gt;alert(1)&lt;/script&gt; &amp; mehr", html);
        Assert.DoesNotContain("<script>alert", html);
        Assert.Contains("Geteilt von Alex &quot;C&quot;", html);
        Assert.Contains("Sichtbar für alle mit diesem Link, bis du ihn beendest. Nicht in Suchmaschinen.", html);
        Assert.Contains("Ausgeblendet: nichts", html);
        Assert.Contains("Geheime Notiz", html);
    }

    [TestMethod]
    public void PolicyHashesMatchAndThePageUsesOnlyRelativeSourcesAndNoIdentifiers()
    {
        ShareSnapshot workout = WorkoutSnapshot(new ShareLinkInclude(true, true, false));
        ShareSnapshot day = DaySnapshot(new ShareLinkInclude(false, true, true), manual: false);
        foreach (string html in new[]
                 {
                     SharePage.Render(workout, Page(workout, null, null), Origin),
                     SharePage.Render(day, Page(day, null, null), Origin),
                     SharePage.NotFound,
                     SharePage.TooMany,
                 })
        {
            string style = StyleBlock().Match(html).Groups[1].Value;
            Assert.Contains($"style-src 'sha256-{Hash(style)}'", SharePage.ContentSecurityPolicy);
            Match script = ScriptBlock().Match(html);
            if (script.Success)
            {
                Assert.Contains($"script-src 'sha256-{Hash(script.Groups[1].Value)}'", SharePage.ContentSecurityPolicy);
            }

            Assert.IsFalse(ExternalSource().IsMatch(html), "Only relative sources.");
            Assert.DoesNotContain(" style=\"", html);
            Assert.IsFalse(GuidPattern().IsMatch(html), "No identifiers on the page.");
        }

        Assert.Contains(SharePage.NotFoundText, SharePage.NotFound);
        Assert.Contains(SharePage.TooManyText, SharePage.TooMany);
        Assert.Contains("default-src 'none'", SharePage.ContentSecurityPolicy);
        Assert.Contains("frame-ancestors 'none'", SharePage.ContentSecurityPolicy);
    }

    [TestMethod]
    public void DayPageShowsNutritionMovementAndTheCompositionOfTheTarget()
    {
        ShareSnapshot snapshot = DaySnapshot(new ShareLinkInclude(false, true, true), manual: false);

        string html = SharePage.Render(snapshot, Page(snapshot, null, null), Origin);

        Assert.Contains("<h1>Push A, dazu 2.940 von 3.000 kcal und 172 g Eiweiß</h1>", html);
        Assert.Contains("Dienstag, 8. Dezember 2026 · Trainingstag", html);
        Assert.Contains("<h2>Training: Push A</h2>", html);
        Assert.Contains("<h3>Muskelübersicht</h3>", html);
        Assert.Contains("Laufen · 07:10", html);
        Assert.Contains("Kalorien über den Tag", html);
        Assert.Contains("Eiweiß ist ein Mindestziel", html);
        Assert.Contains("1 von 2 Mahlzeiten mit mindestens 32 g Eiweiß", html);
        Assert.Contains("Haferflocken", html);
        Assert.Contains("Rest zur Schlafenszeit (22:30)", html);
        Assert.Contains("<span>Schritte</span><span>keine Angabe</span>", html);
        Assert.Contains("<span>Gewicht</span><span>80 kg</span>", html);
        Assert.Contains("Grundumsatz", html);
        Assert.Contains("<span>1.800 kcal</span>", html);
        Assert.Contains("Ausgleich<br>", html);
        Assert.Contains("<span>+150 kcal</span>", html);
        Assert.Contains("gegessen", html);
        Assert.Contains("<meta property=\"og:description\" content=\"Tag · 8. Dezember 2026\">", html);
    }

    [TestMethod]
    public void DayPageWithHiddenMacroTargetsShowsOnlyTheKcalTargetAndSaysWhy()
    {
        // A calculated target shared without body weight keeps only its kcal (#931).
        ShareSnapshot snapshot = DaySnapshot(new ShareLinkInclude(false, false, true), manual: false);
        snapshot = snapshot with
        {
            Day = snapshot.Day! with
            {
                Target = snapshot.Day.Target!.KcalOnly(),
                TargetMacrosHidden = true,
                Composition = null,
                WeightKg = null,
                ProteinGuideGrams = null,
            },
        };

        string html = SharePage.Render(snapshot, Page(snapshot, null, null), Origin);

        Assert.Contains("<p><b>3.000 kcal</b></p>", html);
        Assert.Contains("<span>Kalorien, Ziel 3.000 kcal</span>", html);
        Assert.Contains("<span>Eiweiß</span>", html);
        Assert.DoesNotContain("mindestens 160 g", html);
        Assert.DoesNotContain("von 380 g", html);
        Assert.Contains("<p class=\"note\">Makroziele ausgeblendet, weil das Körpergewicht ausgeblendet ist.</p>", html);
        Assert.DoesNotContain("Eiweiß ist ein Mindestziel", html);
        Assert.Contains("Ausgeblendet: Notizen, Körpergewicht, Makroziele</p>", html);
    }

    [TestMethod]
    public void DayPageWithHiddenMealsAndAManualTargetSaysOnlyWhatIsShared()
    {
        ShareSnapshot snapshot = DaySnapshot(new ShareLinkInclude(false, true, false), manual: true) with { };
        SharedDay day = snapshot.Day! with { Meals = null, ProteinGuideGrams = null, Steps = 4200 };
        snapshot = snapshot with { Day = day };

        string html = SharePage.Render(snapshot, Page(snapshot, null, null), Origin);

        Assert.Contains("Ziel von Hand festgelegt.", html);
        Assert.DoesNotContain("Grundumsatz", html);
        Assert.DoesNotContain("Mahlzeiten mit mindestens", html);
        Assert.DoesNotContain("<h3>Mahlzeiten</h3>", html);
        Assert.Contains("<span>Schritte</span><span>4.200</span>", html);
        Assert.Contains("Ausgeblendet: Notizen, Mahlzeiten", html);
    }

    private static SharedPage Page(ShareSnapshot snapshot, string? displayName, DateTime? expires) =>
        new(ShareSnapshot.Serialize(snapshot), displayName, Created, expires);

    private static ShareSnapshot WorkoutSnapshot(ShareLinkInclude include) => new()
    {
        SchemaVersion = ShareLinkRules.SchemaVersion,
        Kind = "workout",
        CreatedAtUtc = Created,
        Include = include,
        Headline = "Push A mit neuem Bestwert in Bankdrücken",
        Workouts = [Workout(include)],
    };

    private static SharedWorkout Workout(ShareLinkInclude include) => new()
    {
        Title = "Push A",
        StartLocal = new DateTime(2026, 12, 8, 18, 0, 0),
        EndLocal = new DateTime(2026, 12, 8, 19, 8, 0),
        DurationMinutes = 68,
        WorkingSets = 4,
        WarmupSets = 1,
        VolumeKg = 1300m,
        Records = [new SharedRecord("Bankdrücken", "oneRepMax", 104.5m)],
        Muscles =
        [
            new SharedMuscle("chest", 4m, "medium", [new SharedMuscleExercise("Bankdrücken", "primary", 4m)]),
            new SharedMuscle("triceps", 2m, "low", [new SharedMuscleExercise("Bankdrücken", "secondary", 2m)]),
        ],
        Exercises =
        [
            new SharedExercise
            {
                Name = "Bankdrücken",
                VolumeKg = 1300m,
                Notes = include.Notes ? "Geheime Notiz" : null,
                Sets =
                [
                    new SharedSet { Type = "warmup", WeightKg = 40m, Reps = 10, Previous = new SharedPreviousSet(40m, 10) },
                    new SharedSet { Type = "normal", WeightKg = 82.5m, Reps = 8, OneRepMaxKg = 104.5m, Previous = new SharedPreviousSet(80m, 8), Record = true },
                    new SharedSet { Type = "normal", WeightKg = 80m, Reps = 9, OneRepMaxKg = 104m, Previous = new SharedPreviousSet(80m, 8) },
                    new SharedSet { Type = "normal", WeightKg = 80m, Reps = 8, OneRepMaxKg = 101.3m, Previous = new SharedPreviousSet(80m, 8) },
                    new SharedSet { Type = "dropset", WeightKg = 60m, Reps = 10, OneRepMaxKg = 80m },
                ],
            },
        ],
        Comparison = new SharedComparison
        {
            PreviousStartLocal = new DateTime(2026, 12, 5, 18, 0, 0),
            PreviousVolumeKg = 1280m,
            VolumeKg = 1300m,
            Rows = [new SharedComparisonRow("Bankdrücken", 1280m, 1300m)],
        },
        Notes = include.Notes ? "Geheime Trainingsnotiz" : null,
    };

    private static ShareSnapshot DaySnapshot(ShareLinkInclude include, bool manual) => new()
    {
        SchemaVersion = ShareLinkRules.SchemaVersion,
        Kind = "day",
        CreatedAtUtc = Created,
        Include = include,
        Headline = "Push A, dazu 2.940 von 3.000 kcal und 172 g Eiweiß",
        Workouts = [Workout(include)],
        Day = new SharedDay
        {
            Date = new DateOnly(2026, 12, 8),
            DayKind = "training",
            Target = new SharedMacros(3000m, 160m, 380m, 90m),
            ActivityAdjustmentKcal = 150,
            Totals = new SharedMacros(2940m, 172m, 360m, 85m),
            Curve =
            [
                new SharedCurvePoint("07:30", 700m, include.Meals ? "breakfast" : null),
                new SharedCurvePoint("20:00", 2940m, include.Meals ? "dinner" : null),
            ],
            Meals = include.Meals
                ?
                [
                    new SharedMeal("breakfast", "07:30", new SharedMacros(700m, 20m, 100m, 20m), [new SharedFood("Haferflocken", 100m, null, 370m)]),
                    new SharedMeal("dinner", "20:00", new SharedMacros(2240m, 152m, 260m, 65m), [new SharedFood("Ei", 120m, 2m, 180m)]),
                ]
                : null,
            ProteinGuideGrams = 32m,
            WaterMl = 2500,
            Caffeine = new SharedCaffeine(180, 25, "22:30", include.Meals ? [new SharedCaffeineEntry("Espresso", "08:00", 80m)] : null),
            Steps = null,
            ActiveEnergyKcal = null,
            WeightKg = include.BodyWeight ? 80m : null,
            Composition = manual
                ? new SharedTargetComposition { Manual = true }
                : new SharedTargetComposition
                {
                    BmrKcal = 1800,
                    EverydayKcal = 600,
                    SportKcal = 250,
                    Factor = 1.4m,
                    GoalAdjustmentKcal = 200,
                    ActivityAdjustmentKcal = 150,
                    TargetKcal = 3000,
                },
            Cardio = [new SharedCardio("Laufen", "07:10", 32, 5.2m)],
        },
    };

    private static string Hash(string value) => Convert.ToBase64String(SHA256.HashData(Encoding.UTF8.GetBytes(value)));

    [GeneratedRegex("<style>(.*?)</style>", RegexOptions.Singleline)]
    private static partial Regex StyleBlock();

    [GeneratedRegex("<script>(.*?)</script>", RegexOptions.Singleline)]
    private static partial Regex ScriptBlock();

    [GeneratedRegex("(src|href|action)=\"(https?:)?//", RegexOptions.IgnoreCase)]
    private static partial Regex ExternalSource();

    [GeneratedRegex("[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}", RegexOptions.IgnoreCase)]
    private static partial Regex GuidPattern();
}
