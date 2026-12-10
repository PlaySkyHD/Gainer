using Gainer.Api.Sharing;
using Gainer.Core.Sharing;

namespace Gainer.IntegrationTests;

/// <summary>Energy, set spacing and heart rate on the rendered workout and day pages (#843).</summary>
public sealed partial class SharePageTests
{
    private static readonly ShareLinkInclude WithHeartRate = new(false, false, false, HeartRate: true);

    [TestMethod]
    public void WorkoutPageWithHeartRateShowsTilesCurveHighestSetAndRecovery()
    {
        // An estimate is in the snapshot only with body weight shown (#930).
        ShareSnapshot snapshot = WorkoutSnapshot(WithHeartRate with { BodyWeight = true }) with { Workouts = [MeasuredWorkout()] };

        string html = SharePage.Render(snapshot, Page(snapshot, null, Created.AddDays(30)), Origin);

        Assert.Contains("<li><b>≈ 295 kcal</b><span>Energie, aus Dauer und Gewicht geschätzt</span></li>", html);
        Assert.Contains("<li><b>118 bpm</b><span>Puls Ø, max. 164 bpm</span></li>", html);
        Assert.Contains("<th scope=\"col\">Puls</th>", html);
        Assert.Contains("98→148 · +50 · −33", html);
        Assert.Contains("101→164 · +63 · zu kurze Pause", html);
        Assert.Contains("aria-label=\"Puls um den Satz: Startpuls 98, Spitze 148, Anstieg 50, Erholung 33\"", html);
        Assert.Contains("<p class=\"note\">Satzabstand Ø 2:18</p>", html);
        Assert.Contains("<h2>Puls über das ganze Training</h2>", html);
        Assert.Contains("Gemessen mit Apple Watch · 5-s-Werte", html);
        Assert.Contains("aria-label=\"Puls über das Training: Ø 118 bpm, max. 164 bpm, 1 h 08 min\"", html);
        Assert.Contains("<rect class=\"hs r\"", html, "the set with a record is drawn stronger");
        Assert.Contains("<h2>Satz 2 in Bankdrücken trieb den Puls am höchsten: 101 → 164 bpm</h2>", html);
        Assert.Contains("<li><span>Satz 1</span><span>Start 98 bpm, Spitze 148 bpm</span></li>", html);
        Assert.Contains("Gainer kennt nur den Zeitpunkt des Abhakens, nicht den Satzbeginn. Die Kurven beginnen 30 s davor; dort liegt das Spitzenfenster aus der Satzauswertung.", html);
        Assert.Contains("<path class=\"ol hi\"", html);
        Assert.Contains("<h2>Erholung je Übung</h2>", html);
        Assert.Contains("<li><span>Bankdrücken</span><span>Spitze Ø 142 bpm · Abfall nach 60 s Ø 31 bpm</span></li>", html);
        Assert.Contains("Sätze, nach denen der nächste vor 60 s abgehakt wurde, zählen beim Abfall nicht.", html);
        Assert.Contains("Enthalten: Sätze, Gewichte, Muskelübersicht, Vergleich, Energie, Körpergewicht, Puls", html);
        Assert.Contains("Ausgeblendet: Notizen</p>", html);
        Assert.IsLessThan(html.IndexOf("<h2>Bankdrücken</h2>", StringComparison.Ordinal),
            html.IndexOf("<h2>Puls über das ganze Training</h2>", StringComparison.Ordinal),
            "heart rate follows the muscle overview, before the exercises");
    }

    [TestMethod]
    public void PageWithoutHeartRateShowsNoPulseAndMeasuredEnergyWithoutApproximation()
    {
        SharedWorkout workout = MeasuredWorkout() with
        {
            HeartRate = null,
            Energy = new SharedEnergy(412m, "watch"),
            Exercises = [MeasuredWorkout().Exercises[0] with { HeartRate = null, Sets = Workout(WithHeartRate).Exercises[0].Sets }],
        };
        ShareSnapshot snapshot = WorkoutSnapshot(new ShareLinkInclude(false, false, false)) with { Workouts = [workout] };

        string html = SharePage.Render(snapshot, Page(snapshot, null, null), Origin);

        Assert.Contains("<li><b>412 kcal</b><span>Energie, Apple Watch</span></li>", html);
        Assert.Contains("Ausgeblendet: Notizen, Körpergewicht</p>", html, "a measured energy hides nothing");
        Assert.Contains("Satzabstand Ø 2:18", html);
        Assert.DoesNotContain("Puls", html, "a switched off heart rate is not named, also not as hidden");
        Assert.DoesNotContain("bpm", html);
        Assert.DoesNotContain("class=\"mini\"", html);

        ShareSnapshot withoutEnergy = snapshot with { Workouts = [workout with { Energy = null }] };
        Assert.DoesNotContain("Energie, ", SharePage.Render(withoutEnergy, Page(withoutEnergy, null, null), Origin));
    }

    [TestMethod]
    public void PageWithAnEstimateLeftOutShowsNoEnergyAndNamesItAsHidden()
    {
        // Without body weight the snapshot holds no estimate (#930); the footer says what is missing.
        SharedWorkout workout = MeasuredWorkout() with { Energy = null, EnergyHidden = true };
        ShareSnapshot snapshot = WorkoutSnapshot(WithHeartRate) with { Workouts = [workout] };

        string html = SharePage.Render(snapshot, Page(snapshot, null, null), Origin);

        Assert.DoesNotContain("<span>Energie, ", html);
        Assert.DoesNotContain("kcal", html);
        Assert.Contains("Ausgeblendet: Notizen, Körpergewicht, geschätzte Energie</p>", html);

        ShareSnapshot day = DaySnapshot(WithHeartRate with { Meals = true }, manual: false) with { Workouts = [workout] };
        Assert.Contains("Ausgeblendet: Notizen, Körpergewicht, geschätzte Energie</p>", SharePage.Render(day, Page(day, null, null), Origin));
    }

    [TestMethod]
    public void DayPageShowsTheSameHeartRateAndEnergyForItsWorkout()
    {
        ShareSnapshot day = DaySnapshot(WithHeartRate with { BodyWeight = true, Meals = true }, manual: false);
        day = day with { Workouts = [MeasuredWorkout()] };

        string html = SharePage.Render(day, Page(day, null, null), Origin);

        Assert.Contains("<li><b>≈ 295 kcal</b><span>Energie, aus Dauer und Gewicht geschätzt</span></li>", html);
        Assert.Contains("<li><b>118 bpm</b><span>Puls Ø, max. 164 bpm</span></li>", html);
        Assert.Contains("<h3>Puls über das ganze Training</h3>", html);
        Assert.Contains("<h3>Erholung je Übung</h3>", html);
        Assert.Contains("98→148 · +50 · −33", html);
        Assert.Contains(", Energie, Kalorien", html);
        Assert.Contains(", Puls", html);
    }

    [TestMethod]
    public void SummaryBeforePublishingNamesASwitchedOffHeartRateAsHidden()
    {
        (string included, string hidden) = SharePage.Contents(new ShareLinkInclude(false, false, false), ShareLinkKind.Workout, heartRateHidden: true);
        Assert.DoesNotContain("Puls", included);
        Assert.AreEqual("Notizen, Körpergewicht, Puls", hidden);

        (string page, string pageHidden) = SharePage.Contents(new ShareLinkInclude(false, false, false), ShareLinkKind.Workout);
        Assert.DoesNotContain("Puls", page + pageHidden);

        (string week, string weekHidden) = SharePage.Contents(new ShareLinkInclude(false, false, false), ShareLinkKind.Week, heartRateHidden: true);
        Assert.DoesNotContain("Puls", week + weekHidden);
    }

    [TestMethod]
    public void ContentsNameALeftOutEstimateAfterBodyWeight()
    {
        var off = new ShareLinkInclude(false, false, false);

        Assert.AreEqual("Notizen, Körpergewicht, geschätzte Energie, Puls",
            SharePage.Contents(off, ShareLinkKind.Workout, heartRateHidden: true, estimatedEnergyHidden: true).Hidden);
        Assert.AreEqual("Notizen, Körpergewicht, geschätzte Energie, Mahlzeiten",
            SharePage.Contents(off, ShareLinkKind.Day, estimatedEnergyHidden: true).Hidden);
        Assert.AreEqual("Eiweißquellen, Körpergewicht, geschätzte Energie",
            SharePage.Contents(off, ShareLinkKind.Week, estimatedEnergyHidden: true).Hidden);
        Assert.AreEqual("Notizen, geschätzte Energie, Puls",
            SharePage.CardioContents(off, ["Strecke"], heartRateHidden: true, estimatedEnergyHidden: true).Hidden);
        Assert.AreEqual("Notizen, Körpergewicht", SharePage.Contents(off, ShareLinkKind.Workout).Hidden);
        Assert.AreEqual("Notizen", SharePage.CardioContents(off, ["Strecke"]).Hidden);
    }

    /// <summary>
    /// Bench press with a warm-up and three working sets ticked off at 18:10:00, 18:12:10 and 18:14:35; the second working
    /// set peaks highest and the third had a short rest.
    /// </summary>
    private static SharedWorkout MeasuredWorkout()
    {
        SharedWorkout workout = Workout(WithHeartRate);
        IReadOnlyList<SharedSet> sets = workout.Exercises[0].Sets;
        int[] window = Enumerable.Range(0, 27).Select(index => 100 + index * 2).ToArray();
        SharedSet[] measured =
        [
            sets[0],
            sets[1] with { HeartRate = SetHeartRate(600, 98, 148, 50, 33, shortRest: false, window) },
            sets[2] with { HeartRate = SetHeartRate(730, 101, 164, 63, null, shortRest: true, window) },
            sets[3] with { HeartRate = SetHeartRate(875, 104, 150, 46, 29, shortRest: false, window) },
            sets[4],
        ];
        int[] curve = Enumerable.Range(0, 816).Select(index => index % 50 == 0 ? 0 : 100 + index % 60).ToArray();
        return workout with
        {
            Energy = new SharedEnergy(295m, "met"),
            HeartRate = new SharedWorkoutHeartRate
            {
                AverageBpm = 118,
                MaximumBpm = 164,
                SensorName = "Apple Watch",
                SampleIntervalSeconds = 5,
                Curve = new SharedHeartRateCurve(5, curve),
                Peak = new SharedHeartRatePeak(0, 2),
            },
            Exercises =
            [
                workout.Exercises[0] with
                {
                    Sets = measured,
                    SetSpacingSeconds = 138,
                    HeartRate = new SharedExerciseHeartRate(142, 31),
                },
            ],
        };
    }

    private static SharedSetHeartRate SetHeartRate(
        int second, int start, int peak, int rise, int? recovery, bool shortRest, int[] window) => new()
        {
            CompletedSecond = second,
            StartBpm = start,
            PeakBpm = peak,
            RiseBpm = rise,
            Recovery60Bpm = recovery,
            ShortRest = shortRest,
            WindowOffsetSeconds = -40,
            Window = window,
        };
}
