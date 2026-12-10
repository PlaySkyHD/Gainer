using System.Text.RegularExpressions;
using Gainer.Api.Sharing;
using Gainer.Core.Sharing;
using Gainer.Core.Training;

namespace Gainer.IntegrationTests;

/// <summary>The rendered page of a shared cardio session: route line without map, splits, elevation, heart rate (#844).</summary>
public sealed partial class SharePageTests
{
    private static readonly ShareLinkInclude CardioOff = new(false, false, false);
    private static readonly ShareLinkInclude CardioOn = new(Notes: true, BodyWeight: false, Meals: false, HeartRate: true);

    [TestMethod]
    public void CardioPageShowsTheRouteLineSplitsElevationAndBestEfforts()
    {
        ShareSnapshot snapshot = CardioSnapshot(Run(), CardioOff);

        string html = SharePage.Render(snapshot, Page(snapshot, null, Created.AddDays(7)), Origin);

        Assert.Contains("<p class=\"kicker\">Cardio · Laufen</p>", html);
        Assert.Contains("<h1>Laufen über 10 km mit neuer Bestzeit über 5 km</h1>", html);
        Assert.Contains("Dienstag, 8. Dezember 2026 · 18:00–18:55", html);
        Assert.Contains("<li>Neue Bestzeit über 5 km: 24:30</li>", html);
        Assert.Contains("<li>Schnellster Kilometer: km 7 mit 4:40 /km</li>", html);
        Assert.Contains("<li>85 m Anstieg</li>", html);
        Assert.Contains("<li><b>10 km</b><span>Distanz · GPS</span></li>", html);
        Assert.Contains("<li><b>52:10 min</b><span>Aktive Zeit</span></li>", html);
        Assert.Contains("<li><b>5:13 /km</b><span>Tempo Ø</span></li>", html);
        Assert.Contains("<li><b>85 m</b><span>Anstieg</span></li>", html);
        Assert.Contains("<li><b>690 kcal</b><span>Energie, aus Apple Health</span></li>", html);
        Assert.Contains("<h2>Strecke</h2>", html);
        Assert.Contains(
            "aria-label=\"Strecke über 10 km ohne Kartenhintergrund, gefärbt nach Tempo; Start und Ziel sind auf 200 m verdeckt\"",
            html);
        Assert.HasCount(3, RoutePolylines().Matches(html), "a new line where the tempo step changes, one per piece");
        Assert.Contains("<polyline class=\"rt t0\"", html);
        Assert.Contains("<polyline class=\"rt t4\"", html);
        Assert.Contains("<circle class=\"km\"", html);
        Assert.Contains("text-anchor=\"middle\">5</text>", html);
        Assert.Contains("<p class=\"note\">Farbe der Linie: langsamer bis schneller</p>", html);
        Assert.Contains("<p class=\"note\">Start und Ziel sind auf 200 m verdeckt. Ohne Karte, nur der Verlauf.</p>", html);
        Assert.Contains("<tr class=\"best\"><td>7</td><td>4:40</td><td>+12 / −3 m</td></tr>", html);
        Assert.Contains("<tr><td>1</td><td>5:20</td><td>+5 / −8 m</td></tr>", html);
        Assert.Contains("Hervorgehoben: der schnellste volle Kilometer.", html);
        Assert.Contains("<h2>Höhenprofil</h2>", html);
        Assert.Contains("aria-label=\"Höhenprofil über 10 km, 34–42 m\"", html);
        Assert.Contains("Anstieg 85 m · Abstieg 80 m", html);
        Assert.Contains("<li><span>1 km</span><span>4:20</span></li>", html);
        Assert.Contains("<li><span>5 km</span><span>24:30 <span class=\"rec\">Neue Bestzeit</span></span></li>", html);
        Assert.DoesNotContain("Puls", html, "a switched off heart rate is not named");
        Assert.DoesNotContain("bpm", html);
        Assert.DoesNotContain("<h2>Notiz</h2>", html);
        Assert.Contains("Enthalten: Strecke, Splits, Höhe, Bestzeiten, Energie", html);
        Assert.Contains("Ausgeblendet: Notizen", html);
        Assert.Contains("<meta property=\"og:title\" content=\"Laufen über 10 km mit neuer Bestzeit über 5 km\">", html);
        Assert.Contains("<meta property=\"og:description\" content=\"Laufen · 8. Dezember 2026\">", html);
        AssertSelfContained(html);
    }

    [TestMethod]
    public void CardioPageOnTheBikeWithoutTrackShowsKilometresPerHourAndTheHeartRate()
    {
        SharedCardioSession ride = new()
        {
            ActivityType = CardioActivityTypes.OutdoorCycling,
            Activity = "Rad draußen",
            StartLocal = new DateTime(2026, 12, 8, 7, 0, 0),
            EndLocal = new DateTime(2026, 12, 8, 8, 5, 0),
            ActiveSeconds = 3600,
            DistanceKm = 28m,
            Energy = new SharedEnergy(820m, "watch"),
            Splits = [new SharedSplit(1, 1000, 120, null, null, 140), new SharedSplit(2, 1000, 130, null, null, 150)],
            BestEfforts = [],
            HeartRate = new SharedCardioHeartRate
            {
                AverageBpm = 142,
                MaximumBpm = 171,
                SensorName = "Brustgurt Test",
                Curve = new SharedHeartRateCurve(10, Enumerable.Range(0, 360).Select(index => 120 + index % 50).ToArray()),
                TargetZone = new SharedTargetZone(130, 155),
                TimeInZoneSeconds = 2480,
                ZoneShare = 0.79m,
            },
            Notes = "Gegenwind",
        };
        ShareSnapshot snapshot = CardioSnapshot(ride, CardioOn);

        string html = SharePage.Render(snapshot, Page(snapshot, null, null), Origin);

        Assert.Contains("<h1>Rad draußen über 28 km in 1:00:00 h</h1>", html);
        Assert.Contains("<li><b>28 km</b><span>Distanz</span></li>", html);
        Assert.Contains("<li><b>28 km/h</b><span>Tempo Ø</span></li>", html);
        Assert.Contains("<li>Schnellster Kilometer: km 1 mit 30 km/h</li>", html);
        Assert.Contains("<th>km/h</th>", html);
        Assert.Contains("<tr class=\"best\"><td>1</td><td>30</td><td>–</td><td>140 bpm</td></tr>", html);
        Assert.Contains("<tr><td>2</td><td>27,7</td><td>–</td><td>150 bpm</td></tr>", html);
        Assert.Contains("<li><b>820 kcal</b><span>Energie, Apple Watch</span></li>", html);
        Assert.Contains("<li><b>142 bpm</b><span>Puls Ø, max. 171 bpm</span></li>", html);
        Assert.Contains("<h2>Puls</h2>", html);
        Assert.Contains("aria-label=\"Puls über die aktive Zeit: Ø 142 bpm, max. 171 bpm\"", html);
        Assert.Contains("<rect class=\"band\"", html);
        Assert.Contains("<path class=\"hl\"", html);
        Assert.Contains("Im Zielbereich: 41:20 · 79 %", html);
        Assert.Contains("Gemessen mit Brustgurt Test", html);
        Assert.Contains("<h2>Notiz</h2><p>Gegenwind</p>", html);
        Assert.DoesNotContain("<h2>Strecke</h2>", html);
        Assert.DoesNotContain("200 m", html, "without a route there is nothing to hide");
        Assert.DoesNotContain("<h2>Höhenprofil</h2>", html);
        Assert.Contains("Enthalten: Distanz, Tempo, Splits, Energie, Notizen, Puls", html);
        Assert.Contains("Ausgeblendet: nichts", html);
        AssertSelfContained(html);
    }

    [TestMethod]
    public void CardioPageDrawsEachPhaseWithBothLimitsAsItsOwnBand()
    {
        SharedCardioSession run = Run() with
        {
            HeartRate = new SharedCardioHeartRate
            {
                AverageBpm = 150,
                MaximumBpm = 176,
                Curve = new SharedHeartRateCurve(10, Enumerable.Range(0, 300).Select(index => 130 + index % 40).ToArray()),
                Phases =
                [
                    new SharedPhase(0, 600, "Einlaufen", 110, 130),
                    new SharedPhase(600, 600, "Intervall", 160, 175),
                    new SharedPhase(1200, 1800, "Locker", null, 140),
                ],
                TimeInZoneSeconds = 1500,
                ZoneShare = 0.5m,
            },
        };
        ShareSnapshot snapshot = CardioSnapshot(run, CardioOn);

        string html = SharePage.Render(snapshot, Page(snapshot, null, null), Origin);

        // 3000 s over 598 px from x = 34: the interval runs from 600 to 1200 s.
        Assert.HasCount(2, BandPattern().Matches(html), "a phase without both limits has no band");
        Assert.Contains("<rect class=\"band\" x=\"34\"", html);
        Assert.Contains("<rect class=\"band\" x=\"153.6\"", html);
        Assert.Contains("width=\"119.6\"", html);
        Assert.Contains("<title>Einlaufen</title>", html);
        Assert.Contains("<title>Intervall</title>", html);
        Assert.DoesNotContain("<title>Locker</title>", html);
        Assert.Contains("Im Zielbereich: 25:00 · 50 %", html);
        AssertSelfContained(html);
    }

    [TestMethod]
    public void CardioPageWithAnEstimateLeftOutShowsNoEnergyAndNamesItAsHidden()
    {
        // A cardio snapshot never holds an estimate (#930); the footer says what is missing.
        ShareSnapshot snapshot = CardioSnapshot(Run() with { Energy = null, EnergyHidden = true }, CardioOff);

        string html = SharePage.Render(snapshot, Page(snapshot, null, null), Origin);

        Assert.DoesNotContain("kcal", html);
        Assert.Contains("Enthalten: Strecke, Splits, Höhe, Bestzeiten</p>", html);
        Assert.Contains("Ausgeblendet: Notizen, geschätzte Energie</p>", html);
    }

    [TestMethod]
    public void CardioPageWithTheWholeRouteHiddenSaysSoInsteadOfALine()
    {
        SharedCardioSession run = Run() with { Route = new SharedRoute { WidthM = 0, HeightM = 0, Pieces = [], Markers = [] } };
        ShareSnapshot snapshot = CardioSnapshot(run, CardioOff);

        string html = SharePage.Render(snapshot, Page(snapshot, null, null), Origin);

        Assert.Contains("<h2>Strecke</h2><p class=\"note\">Die Strecke liegt ganz im verdeckten Bereich um Start und Ziel.</p>", html);
        Assert.DoesNotContain("<polyline", html);
        Assert.DoesNotContain("Farbe der Linie", html);
    }

    [TestMethod]
    public void CardioHeadlineNamesDistanceAndTimeOrOnlyTheDuration()
    {
        SharedCardioSession run = Run();

        Assert.AreEqual("Laufen über 10 km mit neuer Bestzeit über 5 km", SharePageCardio.Headline(run));
        Assert.AreEqual("Laufen über 5,2 km in 27:40 min",
            SharePageCardio.Headline(run with { DistanceKm = 5.2m, ActiveSeconds = 1660, BestEfforts = [] }));
        Assert.AreEqual("Laufen über 21,1 km mit neuer Bestzeit über Halbmarathon", SharePageCardio.Headline(run with
        {
            DistanceKm = 21.1m,
            BestEfforts = [new SharedBestEffort(5_000, 1_470, true), new SharedBestEffort(21_097, 6_900, true)],
        }));
        Assert.AreEqual("Rudergerät, 30 min", SharePageCardio.Headline(run with
        {
            ActivityType = CardioActivityTypes.Rowing,
            Activity = "Rudergerät",
            DistanceKm = null,
            ActiveSeconds = 1800,
        }));
    }

    private static void AssertSelfContained(string html)
    {
        string style = StyleBlock().Match(html).Groups[1].Value;
        Assert.Contains($"style-src 'sha256-{Hash(style)}'", SharePage.ContentSecurityPolicy);
        Assert.IsFalse(ExternalSource().IsMatch(html), "No map tiles and no other outside source.");
        Assert.DoesNotContain(" style=\"", html);
        Assert.IsFalse(GuidPattern().IsMatch(html), "No identifiers on the page.");
    }

    private static ShareSnapshot CardioSnapshot(SharedCardioSession session, ShareLinkInclude include) => new()
    {
        SchemaVersion = ShareLinkRules.SchemaVersion,
        Kind = "cardio",
        CreatedAtUtc = Created,
        Include = include,
        Headline = SharePageCardio.Headline(session),
        Workouts = [],
        Cardio = session,
    };

    /// <summary>A 10 km run with a new best over 5 km, a route in two pieces and an elevation profile.</summary>
    private static SharedCardioSession Run()
    {
        int[] seconds = [320, 315, 312, 318, 310, 305, 280, 300, 330, 340];
        return new SharedCardioSession
        {
            ActivityType = CardioActivityTypes.Running,
            Activity = "Laufen",
            StartLocal = new DateTime(2026, 12, 8, 18, 0, 0),
            EndLocal = new DateTime(2026, 12, 8, 18, 55, 0),
            ActiveSeconds = seconds.Sum(),
            DistanceKm = 10.0m,
            DistanceFromGps = true,
            ElevationGainM = 85,
            ElevationLossM = 80,
            Energy = new SharedEnergy(690m, "imported"),
            Splits = seconds
                .Select((time, index) => index == 0
                    ? new SharedSplit(1, 1000, time, 5, 8, null)
                    : new SharedSplit(index + 1, 1000, time, index == 6 ? 12 : 8, 3, null))
                .ToArray(),
            Elevation = new SharedElevationProfile([0, 5000, 10000], [340, 420, 350]),
            BestEfforts = [new SharedBestEffort(1_000, 260, false), new SharedBestEffort(5_000, 1_470, true)],
            Route = new SharedRoute
            {
                WidthM = 1000,
                HeightM = 600,
                Pieces = [new SharedRoutePiece([0, 200, 400], [0, 0, 100], [0, 0, 4]), new SharedRoutePiece([600, 1000], [300, 600], [2, 2])],
                Markers = [new SharedRouteMarker(1, 100, 0), new SharedRouteMarker(5, 800, 450)],
            },
        };
    }

    [GeneratedRegex("<polyline class=\"rt t[0-4]\"")]
    private static partial Regex RoutePolylines();

    [GeneratedRegex("<rect class=\"band\"")]
    private static partial Regex BandPattern();
}
