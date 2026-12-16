using System.Text.Json;
using Gainer.Api.Sharing;
using Gainer.Core.Nutrition;
using Microsoft.EntityFrameworkCore;

namespace Gainer.IntegrationTests;

/// <summary>Snapshots built from the stored data: what a switch hides is missing from the stored JSON.</summary>
[TestClass]
public sealed class ShareSnapshotTests
{
    public TestContext TestContext { get; set; } = null!;

    [TestMethod]
    public async Task WorkoutSnapshotLeavesOutNotesAndBodyweightValuesUnlessSwitchedOn()
    {
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(TestContext.CancellationToken);
        (Guid owner, HttpClient client) = await host.SignedInAsync("owner@example.test");
        await host.SeedCheckInAsync(owner, ShareLinkTestHost.Yesterday.AddDays(-1), 81.5m, null);
        (Guid weighted, string weightedName) = await host.BaseExerciseAsync(owner);
        (Guid bodyweight, string bodyweightName) = await host.BaseExerciseAsync(owner, bodyweight: true);
        Guid workout = await host.SeedWorkoutAsync(owner, "Push A", ShareLinkTestHost.YesterdayAt(18), ShareLinkTestHost.YesterdayAt(19),
            "Geheime Trainingsnotiz",
            (weighted, weightedName, "Übungsnotiz", [("normal", 80m, 8, "Satznotiz")]),
            (bodyweight, bodyweightName, null, [("normal", 0m, 10, null)]));

        (Guid hiddenId, _) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.WorkoutLink(workout));
        (Guid shownId, _) = await ShareLinkTestHost.CreatedLinkAsync(
            client, ShareLinkTestHost.WorkoutLink(workout, notes: true, bodyWeight: true));

        using JsonDocument hidden = await host.SnapshotAsync(owner, hiddenId);
        string hiddenJson = hidden.RootElement.GetRawText();
        Assert.DoesNotContain("Geheime Trainingsnotiz", hiddenJson);
        Assert.DoesNotContain("Übungsnotiz", hiddenJson);
        Assert.DoesNotContain("Satznotiz", hiddenJson);
        Assert.DoesNotContain("81.5", hiddenJson);
        Assert.IsFalse(hidden.RootElement.TryGetProperty("day", out _));
        JsonElement hiddenWorkout = hidden.RootElement.GetProperty("workouts")[0];
        JsonElement hiddenBodyweight = Exercise(hiddenWorkout, bodyweightName);
        Assert.IsTrue(hiddenBodyweight.GetProperty("withoutBodyweight").GetBoolean());
        Assert.IsFalse(hiddenBodyweight.TryGetProperty("volumeKg", out _));
        Assert.IsFalse(hiddenBodyweight.GetProperty("sets")[0].TryGetProperty("oneRepMaxKg", out _));
        Assert.IsTrue(hiddenWorkout.GetProperty("volumeWithoutBodyweight").GetBoolean());
        Assert.IsFalse(hidden.RootElement.GetProperty("include").GetProperty("meals").GetBoolean());

        using JsonDocument shown = await host.SnapshotAsync(owner, shownId);
        JsonElement shownWorkout = shown.RootElement.GetProperty("workouts")[0];
        Assert.AreEqual("Geheime Trainingsnotiz", shownWorkout.GetProperty("notes").GetString());
        JsonElement shownWeighted = Exercise(shownWorkout, weightedName);
        Assert.AreEqual("Übungsnotiz", shownWeighted.GetProperty("notes").GetString());
        Assert.AreEqual("Satznotiz", shownWeighted.GetProperty("sets")[0].GetProperty("notes").GetString());
        Assert.IsTrue(Exercise(shownWorkout, bodyweightName).TryGetProperty("volumeKg", out _));
        Assert.IsFalse(shownWorkout.GetProperty("volumeWithoutBodyweight").GetBoolean());
    }

    [TestMethod]
    public async Task DaySnapshotLeavesOutMealsAndBodyWeightUnlessSwitchedOn()
    {
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(TestContext.CancellationToken);
        (Guid owner, HttpClient client) = await host.SignedInAsync("owner@example.test");
        DateOnly day = ShareLinkTestHost.Yesterday;
        await host.SeedCheckInAsync(owner, day, 80m, 9500);
        await host.SeedNutritionAsync(owner, day,
            (MealType.Breakfast, "Haferflocken Spezial", 80m, 300m, 10m, new TimeOnly(7, 30)),
            (MealType.Lunch, "Hähnchen Reis", 400m, 700m, 45m, new TimeOnly(12, 15)));
        await host.SeedSimpleWorkoutAsync(owner, "Push A");

        (Guid hiddenId, _) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.DayLink(day, meals: false));
        (Guid shownId, _) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.DayLink(day, bodyWeight: true));

        using JsonDocument hidden = await host.SnapshotAsync(owner, hiddenId);
        string hiddenJson = hidden.RootElement.GetRawText();
        JsonElement hiddenDay = hidden.RootElement.GetProperty("day");
        Assert.DoesNotContain("Haferflocken", hiddenJson);
        Assert.DoesNotContain("Hähnchen", hiddenJson);
        Assert.DoesNotContain("breakfast", hiddenJson);
        Assert.IsFalse(hiddenDay.TryGetProperty("meals", out _));
        Assert.IsFalse(hiddenDay.TryGetProperty("weightKg", out _));
        Assert.IsFalse(hiddenDay.TryGetProperty("proteinGuideGrams", out _));
        Assert.IsFalse(hiddenDay.TryGetProperty("composition", out _));
        Assert.AreEqual(2, hiddenDay.GetProperty("curve").GetArrayLength());
        Assert.AreEqual(1000m, hiddenDay.GetProperty("curve")[1].GetProperty("kcal").GetDecimal());
        Assert.IsFalse(hiddenDay.GetProperty("curve")[0].TryGetProperty("meal", out _));
        Assert.AreEqual(1000m, hiddenDay.GetProperty("totals").GetProperty("kcal").GetDecimal());
        Assert.AreEqual(9500, hiddenDay.GetProperty("steps").GetInt32());
        Assert.AreEqual(1, hidden.RootElement.GetProperty("workouts").GetArrayLength());
        Assert.StartsWith("Push A, dazu 1.000 kcal und 55 g Eiweiß", hidden.RootElement.GetProperty("headline").GetString()!);

        using JsonDocument shown = await host.SnapshotAsync(owner, shownId);
        JsonElement shownDay = shown.RootElement.GetProperty("day");
        Assert.AreEqual(80m, shownDay.GetProperty("weightKg").GetDecimal());
        Assert.AreEqual(32m, shownDay.GetProperty("proteinGuideGrams").GetDecimal());
        Assert.AreEqual("Haferflocken Spezial", shownDay.GetProperty("meals")[0].GetProperty("foods")[0].GetProperty("name").GetString());
        Assert.AreEqual("breakfast", shownDay.GetProperty("curve")[0].GetProperty("meal").GetString());
    }

    [TestMethod]
    public async Task WeekSnapshotCountsOnlyOwnDataAndLeavesOutSourcesNotesAndBodyWeight()
    {
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(TestContext.CancellationToken);
        (Guid owner, HttpClient client) = await host.SignedInAsync("owner@example.test");
        (Guid other, _) = await host.SignedInAsync("other@example.test");
        DateOnly monday = ShareLinkTestHost.LastWeekMonday;
        await host.SeedCheckInAsync(owner, monday.AddDays(2), 81.7m, 9000);
        (Guid exercise, string name) = await host.BaseExerciseAsync(owner);
        await host.SeedWorkoutAsync(owner, "Push A", ShareLinkTestHost.LocalAt(monday.AddDays(1), 18),
            ShareLinkTestHost.LocalAt(monday.AddDays(1), 19), "Geheime Wochennotiz",
            (exercise, name, "Übungsnotiz", [("normal", 80m, 8, "Satznotiz"), ("normal", 80m, 8, null)]));
        await host.SeedNutritionAsync(owner, monday.AddDays(1),
            (MealType.Breakfast, "Skyr Natur", 250m, 160m, 30m, new TimeOnly(7, 30)),
            (MealType.Dinner, "Hähnchenbrust", 200m, 300m, 46m, new TimeOnly(19, 0)));
        (Guid otherExercise, string otherName) = await host.BaseExerciseAsync(other);
        await host.SeedWorkoutAsync(other, "Fremdtraining", ShareLinkTestHost.LocalAt(monday.AddDays(3), 18),
            ShareLinkTestHost.LocalAt(monday.AddDays(3), 19), null, (otherExercise, otherName, null, [("normal", 100m, 5, null)]));
        await host.SeedNutritionAsync(other, monday.AddDays(3),
            (MealType.Lunch, "Fremdessen", 100m, 900m, 50m, new TimeOnly(12, 0)));

        (Guid hiddenId, _) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.PeriodLink("week", monday, meals: false));
        (Guid shownId, _) = await ShareLinkTestHost.CreatedLinkAsync(
            client, ShareLinkTestHost.PeriodLink("week", monday, bodyWeight: true));

        using JsonDocument hidden = await host.SnapshotAsync(owner, hiddenId);
        string hiddenJson = hidden.RootElement.GetRawText();
        foreach (string secret in new[] { "Skyr", "Hähnchenbrust", "Wochennotiz", "Übungsnotiz", "Satznotiz", "Fremd" })
        {
            Assert.DoesNotContain(secret, hiddenJson);
        }

        Assert.AreEqual("week", hidden.RootElement.GetProperty("kind").GetString());
        Assert.StartsWith(
            $"KW {System.Globalization.ISOWeek.GetWeekOfYear(monday.ToDateTime(TimeOnly.MinValue))}: 1 Krafttraining",
            hidden.RootElement.GetProperty("headline").GetString()!);
        Assert.IsFalse(hidden.RootElement.GetProperty("include").GetProperty("notes").GetBoolean());
        Assert.AreEqual(0, hidden.RootElement.GetProperty("workouts").GetArrayLength());
        JsonElement week = hidden.RootElement.GetProperty("week");
        Assert.AreEqual(1, week.GetProperty("strengthWorkouts").GetInt32());
        Assert.AreEqual(1, week.GetProperty("nutrition").GetProperty("loggedDays").GetInt32());
        Assert.AreEqual(460m, week.GetProperty("nutrition").GetProperty("average").GetProperty("kcal").GetDecimal());
        Assert.IsFalse(week.GetProperty("nutrition").TryGetProperty("proteinPerKg", out _));
        Assert.IsFalse(week.TryGetProperty("proteinSources", out _));
        Assert.AreEqual(7, week.GetProperty("days").GetArrayLength());
        Assert.AreEqual(9000, week.GetProperty("averageSteps").GetInt32());

        using JsonDocument shown = await host.SnapshotAsync(owner, shownId);
        JsonElement shownWeek = shown.RootElement.GetProperty("week");
        Assert.AreEqual("Hähnchenbrust", shownWeek.GetProperty("proteinSources").GetProperty("items")[0].GetProperty("name").GetString());
        Assert.AreEqual(0.9m, shownWeek.GetProperty("nutrition").GetProperty("proteinPerKg").GetDecimal());
        Assert.DoesNotContain("Wochennotiz", shown.RootElement.GetRawText());
    }

    [TestMethod]
    public async Task MonthSnapshotHasWeightOnlyWithBodyWeightAndCountsOnlyOwnData()
    {
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(TestContext.CancellationToken);
        (Guid owner, HttpClient client) = await host.SignedInAsync("owner@example.test");
        (Guid other, _) = await host.SignedInAsync("other@example.test");
        DateOnly first = ShareLinkTestHost.LastMonthFirst;
        await host.SeedCheckInAsync(owner, first.AddDays(1), 81.7m, null);
        await host.SeedCheckInAsync(owner, first.AddDays(10), 82.3m, null);
        (Guid exercise, string name) = await host.BaseExerciseAsync(owner);
        await host.SeedWorkoutAsync(owner, "Push A", ShareLinkTestHost.LocalAt(first.AddDays(2), 18),
            ShareLinkTestHost.LocalAt(first.AddDays(2), 19), null, (exercise, name, null, [("normal", 100m, 5, null), ("normal", 100m, 5, null)]));
        await host.SeedWorkoutAsync(owner, "Push A", ShareLinkTestHost.LocalAt(first.AddDays(12), 18),
            ShareLinkTestHost.LocalAt(first.AddDays(12), 19), null, (exercise, name, null, [("normal", 105m, 5, null), ("normal", 105m, 5, null)]));
        await host.SeedNutritionAsync(owner, first.AddDays(4),
            (MealType.Breakfast, "Skyr Natur", 250m, 160m, 30m, new TimeOnly(7, 30)));
        await host.SeedCheckInAsync(other, first.AddDays(3), 99.9m, null);
        (Guid otherExercise, string otherName) = await host.BaseExerciseAsync(other);
        await host.SeedWorkoutAsync(other, "Fremdtraining", ShareLinkTestHost.LocalAt(first.AddDays(5), 18),
            ShareLinkTestHost.LocalAt(first.AddDays(5), 19), null, (otherExercise, otherName, null, [("normal", 100m, 5, null)]));

        (Guid hiddenId, _) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.PeriodLink("month", first, meals: false));
        (Guid shownId, _) = await ShareLinkTestHost.CreatedLinkAsync(
            client, ShareLinkTestHost.PeriodLink("month", first, bodyWeight: true));

        using JsonDocument hidden = await host.SnapshotAsync(owner, hiddenId);
        string hiddenJson = hidden.RootElement.GetRawText();
        foreach (string secret in new[] { "81.7", "82.3", "99.9", "Skyr", "Fremd" })
        {
            Assert.DoesNotContain(secret, hiddenJson);
        }

        string monthName = ShareFormat.MonthName(first);
        Assert.AreEqual($"{monthName}: 2 Trainings", hidden.RootElement.GetProperty("headline").GetString());
        JsonElement month = hidden.RootElement.GetProperty("month");
        Assert.IsFalse(month.TryGetProperty("weight", out _));
        Assert.IsFalse(month.TryGetProperty("proteinSources", out _));
        Assert.AreEqual(2, month.GetProperty("workouts").GetInt32());
        JsonElement lift = month.GetProperty("lifts")[0];
        Assert.AreEqual(name, lift.GetProperty("exercise").GetString());
        Assert.AreEqual(5, lift.GetProperty("changePercent").GetInt32());
        Assert.AreEqual(2, month.GetProperty("calendar").GetArrayLength());

        using JsonDocument shown = await host.SnapshotAsync(owner, shownId);
        Assert.AreEqual($"{monthName}: 2 Trainings, 0,6 kg zugelegt", shown.RootElement.GetProperty("headline").GetString());
        JsonElement shownMonth = shown.RootElement.GetProperty("month");
        Assert.AreEqual(2, shownMonth.GetProperty("weight").GetProperty("points").GetArrayLength());
        Assert.AreEqual("Skyr Natur", shownMonth.GetProperty("proteinSources").GetProperty("items")[0].GetProperty("name").GetString());
        Assert.DoesNotContain("99.9", shown.RootElement.GetRawText());
    }

    [TestMethod]
    public async Task HeartRateIsSharedOnlyWithTheSwitchAndASeriesWhileSetSpacingAlwaysIs()
    {
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(TestContext.CancellationToken);
        (Guid owner, HttpClient client) = await host.SignedInAsync("owner@example.test");
        (Guid other, _) = await host.SignedInAsync("other@example.test");
        (Guid exercise, string name) = await host.BaseExerciseAsync(owner);
        Guid measured = await host.SeedWorkoutAsync(owner, "Push A", ShareLinkTestHost.YesterdayAt(18), ShareLinkTestHost.YesterdayAt(19, 5), null,
            (exercise, name, null, [("warmup", 40m, 10, null), ("normal", 80m, 8, null), ("normal", 82.5m, 8, null)]));
        Guid plain = await host.SeedWorkoutAsync(owner, "Beine", ShareLinkTestHost.YesterdayAt(8), ShareLinkTestHost.YesterdayAt(9), null,
            (exercise, name, null, [("normal", 100m, 5, null)]));
        await using (Gainer.Infrastructure.Persistence.AppDbContext context = host.Context(owner))
        {
            await ShareLinkTestHost.AddHeartRateAsync(context, measured, [(300, 110), (600, 150), (730, 171)]);
        }

        (Guid otherExercise, string otherName) = await host.BaseExerciseAsync(other);
        Guid foreign = await host.SeedWorkoutAsync(other, "Fremdtraining", ShareLinkTestHost.YesterdayAt(12), ShareLinkTestHost.YesterdayAt(13), null,
            (otherExercise, otherName, null, [("normal", 100m, 5, null)]));
        await using (Gainer.Infrastructure.Persistence.AppDbContext context = host.Context(other))
        {
            await ShareLinkTestHost.AddHeartRateAsync(context, foreign, [(600, 199)]);
        }

        (Guid onId, _) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.HeartRateLink(measured, null, heartRate: true));
        (Guid offId, _) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.HeartRateLink(measured, null, heartRate: false));
        (Guid withoutSeriesId, _) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.HeartRateLink(plain, null, heartRate: true));
        (Guid olderAppId, _) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.WorkoutLink(measured));
        (Guid dayId, _) = await ShareLinkTestHost.CreatedLinkAsync(
            client, ShareLinkTestHost.HeartRateLink(null, ShareLinkTestHost.Yesterday, heartRate: true));

        using (JsonDocument on = await host.SnapshotAsync(owner, onId))
        {
            Assert.IsTrue(on.RootElement.GetProperty("include").GetProperty("heartRate").GetBoolean());
            JsonElement workout = on.RootElement.GetProperty("workouts")[0];
            JsonElement heartRate = workout.GetProperty("heartRate");
            Assert.AreEqual(171, heartRate.GetProperty("maximumBpm").GetInt32());
            Assert.AreEqual("Polar H10", heartRate.GetProperty("sensorName").GetString());
            // 65 minutes of 5-s values are 780 values, more than 720: two become one.
            Assert.AreEqual(390, heartRate.GetProperty("curve").GetProperty("bpm").GetArrayLength());
            Assert.AreEqual(10, heartRate.GetProperty("curve").GetProperty("intervalSeconds").GetInt32());
            Assert.AreEqual(0, heartRate.GetProperty("peak").GetProperty("exercise").GetInt32());
            Assert.AreEqual(2, heartRate.GetProperty("peak").GetProperty("set").GetInt32());
            JsonElement sets = workout.GetProperty("exercises")[0].GetProperty("sets");
            Assert.IsFalse(sets[0].TryGetProperty("heartRate", out _), "warm-ups get no heart rate");
            Assert.AreEqual(171, sets[2].GetProperty("heartRate").GetProperty("peakBpm").GetInt32());
            Assert.AreEqual(27, sets[2].GetProperty("heartRate").GetProperty("window").GetArrayLength());
            Assert.AreEqual(130, workout.GetProperty("exercises")[0].GetProperty("setSpacingSeconds").GetInt32());
            Assert.IsFalse(workout.TryGetProperty("energy", out _), "the estimate would reveal the hidden body weight");
        }

        foreach (Guid id in new[] { offId, withoutSeriesId, olderAppId })
        {
            using JsonDocument off = await host.SnapshotAsync(owner, id);
            string json = off.RootElement.GetRawText();
            Assert.IsFalse(off.RootElement.GetProperty("include").GetProperty("heartRate").GetBoolean());
            Assert.DoesNotContain("\"heartRate\":{", json);
            Assert.DoesNotContain("Bpm", json);
            Assert.DoesNotContain("Polar", json);
        }

        using (JsonDocument off = await host.SnapshotAsync(owner, offId))
        {
            JsonElement workout = off.RootElement.GetProperty("workouts")[0];
            Assert.AreEqual(130, workout.GetProperty("exercises")[0].GetProperty("setSpacingSeconds").GetInt32());
        }

        using (JsonDocument day = await host.SnapshotAsync(owner, dayId))
        {
            Assert.IsTrue(day.RootElement.GetProperty("include").GetProperty("heartRate").GetBoolean());
            JsonElement[] workouts = day.RootElement.GetProperty("workouts").EnumerateArray().ToArray();
            Assert.AreSequenceEqual(["Beine", "Push A"], workouts.Select(item => item.GetProperty("title").GetString()).ToArray());
            Assert.IsFalse(workouts[0].TryGetProperty("heartRate", out _));
            Assert.AreEqual(171, workouts[1].GetProperty("heartRate").GetProperty("maximumBpm").GetInt32());
            Assert.DoesNotContain("Fremdtraining", day.RootElement.GetRawText());
        }

        await using Gainer.Infrastructure.Persistence.AppDbContext stored = host.Context(owner);
        Dictionary<Guid, bool> include = await stored.ShareLinks.ToDictionaryAsync(
            link => link.Id, link => link.IncludeHeartRate, TestContext.CancellationToken);
        Assert.IsTrue(include[onId]);
        Assert.IsFalse(include[offId]);
        Assert.IsFalse(include[withoutSeriesId], "the switch is stored as it takes effect: without a series it is off");
        Assert.IsFalse(include[olderAppId], "an app without the switch does not send it");
        Assert.IsTrue(include[dayId]);
    }

    [TestMethod]
    public async Task EstimatedEnergyIsSharedOnlyWithBodyWeightWhileMeasuredEnergyAlwaysIs()
    {
        // Strength energy estimated from duration and body weight reveals the weight: 2.5 · kg · h (#930).
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(TestContext.CancellationToken);
        (Guid owner, HttpClient client) = await host.SignedInAsync("owner@example.test");
        (Guid exercise, string name) = await host.BaseExerciseAsync(owner);
        Guid estimated = await host.SeedWorkoutAsync(owner, "Push A", ShareLinkTestHost.YesterdayAt(18), ShareLinkTestHost.YesterdayAt(19), null,
            (exercise, name, null, [("normal", 80m, 8, null)]));
        Guid measured = await host.SeedWorkoutAsync(owner, "Pull A", ShareLinkTestHost.YesterdayAt(8), ShareLinkTestHost.YesterdayAt(9), null,
            (exercise, name, null, [("normal", 80m, 8, null)]));
        await using (Gainer.Infrastructure.Persistence.AppDbContext context = host.Context(owner))
        {
            await ShareLinkTestHost.AddHeartRateAsync(context, estimated, [(300, 110)]);
            await ShareLinkTestHost.AddHeartRateAsync(context, measured, [(300, 110)], energyKcal: 412m, energyMethod: "watch");
        }

        (Guid hiddenId, string hiddenPath) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.WorkoutLink(estimated));
        (Guid shownId, _) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.WorkoutLink(estimated, bodyWeight: true));
        (Guid measuredId, string measuredPath) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.WorkoutLink(measured));
        (Guid dayId, string dayPath) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.DayLink(ShareLinkTestHost.Yesterday));

        using (JsonDocument hidden = await host.SnapshotAsync(owner, hiddenId))
        {
            JsonElement workout = hidden.RootElement.GetProperty("workouts")[0];
            Assert.IsFalse(workout.TryGetProperty("energy", out _));
            Assert.IsTrue(workout.GetProperty("energyHidden").GetBoolean());
            Assert.DoesNotContain("\"kcal\":", hidden.RootElement.GetRawText());
        }

        using (JsonDocument shown = await host.SnapshotAsync(owner, shownId))
        {
            JsonElement workout = shown.RootElement.GetProperty("workouts")[0];
            Assert.AreEqual(295m, workout.GetProperty("energy").GetProperty("kcal").GetDecimal());
            Assert.AreEqual("met", workout.GetProperty("energy").GetProperty("method").GetString());
            Assert.IsFalse(workout.GetProperty("energyHidden").GetBoolean());
        }

        using (JsonDocument kept = await host.SnapshotAsync(owner, measuredId))
        {
            JsonElement workout = kept.RootElement.GetProperty("workouts")[0];
            Assert.AreEqual(412m, workout.GetProperty("energy").GetProperty("kcal").GetDecimal());
            Assert.AreEqual("watch", workout.GetProperty("energy").GetProperty("method").GetString());
        }

        using (JsonDocument day = await host.SnapshotAsync(owner, dayId))
        {
            JsonElement[] workouts = day.RootElement.GetProperty("workouts").EnumerateArray().ToArray();
            Assert.AreSequenceEqual(["Pull A", "Push A"], workouts.Select(item => item.GetProperty("title").GetString()).ToArray());
            Assert.AreEqual(412m, workouts[0].GetProperty("energy").GetProperty("kcal").GetDecimal());
            Assert.IsFalse(workouts[1].TryGetProperty("energy", out _));
            Assert.IsTrue(workouts[1].GetProperty("energyHidden").GetBoolean());
        }

        using HttpClient anonymous = host.Client();
        string hiddenPage = await anonymous.GetStringAsync(hiddenPath, TestContext.CancellationToken);
        Assert.DoesNotContain("295 kcal", hiddenPage);
        Assert.Contains("Ausgeblendet: Notizen, Körpergewicht, geschätzte Energie</p>", hiddenPage);
        string measuredPage = await anonymous.GetStringAsync(measuredPath, TestContext.CancellationToken);
        Assert.Contains("<li><b>412 kcal</b><span>Energie, Apple Watch</span></li>", measuredPage);
        Assert.DoesNotContain("geschätzte Energie", measuredPage);
        string dayPage = await anonymous.GetStringAsync(dayPath, TestContext.CancellationToken);
        Assert.Contains("412 kcal", dayPage);
        Assert.DoesNotContain("295 kcal", dayPage);
        Assert.Contains("Körpergewicht, geschätzte Energie", dayPage);
    }

    [TestMethod]
    public async Task DaySnapshotLeavesOutTheMacroTargetsWithoutBodyWeight()
    {
        // 72 g fat are 0.8 g per kg at 90 kg, above 0.25 · 2,000 kcal / 9 ≈ 56 g: the fat target gives the body weight to
        // about 0.6 kg, and the carbohydrate target (2,000 − 4 · 180 − 9 · 72) / 4 = 158 g gives the fat (#931). A manual
        // target may be a calculated one changed only in kcal in the editor and keep that fat, so it hides them too (#935).
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(TestContext.CancellationToken);
        (Guid owner, HttpClient client) = await host.SignedInAsync("owner@example.test");
        (Guid other, HttpClient otherClient) = await host.SignedInAsync("other@example.test");
        DateOnly day = ShareLinkTestHost.Yesterday;
        await host.SeedTargetsAsync(owner, (day.AddDays(-7), null, NutritionTargetOrigin.Calculated, new(2000m, 180m, 158m, 72m)));
        await host.SeedNutritionAsync(owner, day, (MealType.Lunch, "Hähnchen Reis", 400m, 700m, 45m, new TimeOnly(12, 15)));
        await host.SeedTargetsAsync(other, (day.AddDays(-7), null, NutritionTargetOrigin.Manual, new(2500m, 160m, 300m, 70m)));
        await host.SeedNutritionAsync(other, day, (MealType.Lunch, "Nudeln", 300m, 900m, 30m, new TimeOnly(12, 0)));

        (Guid hiddenId, string hiddenPath) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.DayLink(day));
        (Guid shownId, string shownPath) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.DayLink(day, bodyWeight: true));
        (Guid manualId, string manualPath) = await ShareLinkTestHost.CreatedLinkAsync(otherClient, ShareLinkTestHost.DayLink(day));
        (Guid manualShownId, _) = await ShareLinkTestHost.CreatedLinkAsync(otherClient, ShareLinkTestHost.DayLink(day, bodyWeight: true));

        using (JsonDocument hidden = await host.SnapshotAsync(owner, hiddenId))
        {
            JsonElement hiddenDay = hidden.RootElement.GetProperty("day");
            JsonElement target = hiddenDay.GetProperty("target");
            Assert.AreEqual(2000m, target.GetProperty("kcal").GetDecimal());
            Assert.IsFalse(target.TryGetProperty("proteinGrams", out _));
            Assert.IsFalse(target.TryGetProperty("carbsGrams", out _));
            Assert.IsFalse(target.TryGetProperty("fatGrams", out _));
            Assert.IsTrue(hiddenDay.GetProperty("targetMacrosHidden").GetBoolean());
            Assert.AreEqual(45m, hiddenDay.GetProperty("totals").GetProperty("proteinGrams").GetDecimal());
        }

        using (JsonDocument shown = await host.SnapshotAsync(owner, shownId))
        {
            JsonElement shownDay = shown.RootElement.GetProperty("day");
            Assert.AreEqual(180m, shownDay.GetProperty("target").GetProperty("proteinGrams").GetDecimal());
            Assert.AreEqual(158m, shownDay.GetProperty("target").GetProperty("carbsGrams").GetDecimal());
            Assert.AreEqual(72m, shownDay.GetProperty("target").GetProperty("fatGrams").GetDecimal());
            Assert.IsFalse(shownDay.GetProperty("targetMacrosHidden").GetBoolean());
        }

        using (JsonDocument manual = await host.SnapshotAsync(other, manualId))
        {
            JsonElement manualDay = manual.RootElement.GetProperty("day");
            JsonElement target = manualDay.GetProperty("target");
            Assert.AreEqual(2500m, target.GetProperty("kcal").GetDecimal());
            Assert.IsFalse(target.TryGetProperty("proteinGrams", out _));
            Assert.IsFalse(target.TryGetProperty("carbsGrams", out _));
            Assert.IsFalse(target.TryGetProperty("fatGrams", out _));
            Assert.IsTrue(manualDay.GetProperty("targetMacrosHidden").GetBoolean());
            Assert.AreEqual(30m, manualDay.GetProperty("totals").GetProperty("proteinGrams").GetDecimal());
        }

        using (JsonDocument manualShown = await host.SnapshotAsync(other, manualShownId))
        {
            JsonElement manualDay = manualShown.RootElement.GetProperty("day");
            Assert.AreEqual(160m, manualDay.GetProperty("target").GetProperty("proteinGrams").GetDecimal());
            Assert.AreEqual(70m, manualDay.GetProperty("target").GetProperty("fatGrams").GetDecimal());
            Assert.IsFalse(manualDay.GetProperty("targetMacrosHidden").GetBoolean());
        }

        using HttpClient anonymous = host.Client();
        string hiddenPage = await anonymous.GetStringAsync(hiddenPath, TestContext.CancellationToken);
        Assert.Contains("<p><b>2.000 kcal</b></p>", hiddenPage);
        Assert.DoesNotContain("180 g", hiddenPage);
        Assert.DoesNotContain("158 g", hiddenPage);
        Assert.DoesNotContain("72 g", hiddenPage);
        Assert.Contains("Ausgeblendet: Notizen, Körpergewicht, Makroziele</p>", hiddenPage);
        string shownPage = await anonymous.GetStringAsync(shownPath, TestContext.CancellationToken);
        Assert.Contains("<p><b>2.000 kcal</b> · Eiweiß 180 g · Kohlenhydrate 158 g · Fett 72 g</p>", shownPage);
        Assert.DoesNotContain("Makroziele", shownPage);
        string manualPage = await anonymous.GetStringAsync(manualPath, TestContext.CancellationToken);
        Assert.DoesNotContain("160 g", manualPage);
        Assert.Contains("<p class=\"note\">Makroziele ausgeblendet, weil das Körpergewicht ausgeblendet ist.</p>", manualPage);
        Assert.Contains("Ausgeblendet: Notizen, Körpergewicht, Makroziele</p>", manualPage);
    }

    [TestMethod]
    public async Task WeekSnapshotWithoutBodyWeightKeepsOnlyKcalTargetsForManualAndCalculatedDays()
    {
        // Monday has a manual target, Tuesday a calculated one; shared without body weight both keep only kcal (#931, #935).
        await using ShareLinkTestHost host = await ShareLinkTestHost.StartAsync(TestContext.CancellationToken);
        (Guid owner, HttpClient client) = await host.SignedInAsync("owner@example.test");
        DateOnly monday = ShareLinkTestHost.LastWeekMonday;
        await host.SeedTargetsAsync(owner,
            (monday.AddDays(-7), monday, NutritionTargetOrigin.Manual, new(2500m, 160m, 300m, 70m)),
            (monday.AddDays(1), null, NutritionTargetOrigin.Calculated, new(2000m, 180m, 158m, 72m)));
        await host.SeedNutritionAsync(owner, monday, (MealType.Lunch, "Nudeln", 300m, 2400m, 130m, new TimeOnly(12, 0)));
        await host.SeedNutritionAsync(owner, monday.AddDays(1), (MealType.Lunch, "Reis", 300m, 2000m, 175m, new TimeOnly(12, 0)));

        (Guid hiddenId, string hiddenPath) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.PeriodLink("week", monday));
        (Guid shownId, _) = await ShareLinkTestHost.CreatedLinkAsync(client, ShareLinkTestHost.PeriodLink("week", monday, bodyWeight: true));

        using (JsonDocument hidden = await host.SnapshotAsync(owner, hiddenId))
        {
            JsonElement week = hidden.RootElement.GetProperty("week");
            JsonElement[] days = week.GetProperty("days").EnumerateArray().ToArray();
            Assert.AreEqual(2500m, days[0].GetProperty("target").GetProperty("kcal").GetDecimal());
            Assert.IsFalse(days[0].GetProperty("target").TryGetProperty("proteinGrams", out _));
            Assert.IsFalse(days[0].TryGetProperty("proteinHit", out _));
            Assert.AreEqual(2000m, days[1].GetProperty("target").GetProperty("kcal").GetDecimal());
            Assert.IsFalse(days[1].GetProperty("target").TryGetProperty("proteinGrams", out _));
            Assert.IsFalse(days[1].TryGetProperty("proteinHit", out _));
            JsonElement nutrition = week.GetProperty("nutrition");
            Assert.AreEqual(2250m, nutrition.GetProperty("averageTarget").GetProperty("kcal").GetDecimal());
            Assert.IsFalse(nutrition.GetProperty("averageTarget").TryGetProperty("proteinGrams", out _));
            Assert.IsTrue(nutrition.GetProperty("targetMacrosHidden").GetBoolean());
            Assert.AreEqual(0, nutrition.GetProperty("proteinTargetDays").GetInt32());
            Assert.IsFalse(week.GetProperty("explained").GetProperty("protein").TryGetProperty("averageTargetGrams", out _));
        }

        using (JsonDocument shown = await host.SnapshotAsync(owner, shownId))
        {
            JsonElement nutrition = shown.RootElement.GetProperty("week").GetProperty("nutrition");
            Assert.AreEqual(170m, nutrition.GetProperty("averageTarget").GetProperty("proteinGrams").GetDecimal());
            Assert.IsFalse(nutrition.GetProperty("targetMacrosHidden").GetBoolean());
            Assert.AreEqual(2, nutrition.GetProperty("proteinTargetDays").GetInt32());
        }

        using HttpClient anonymous = host.Client();
        string page = await anonymous.GetStringAsync(hiddenPath, TestContext.CancellationToken);
        Assert.Contains("Körpergewicht, Makroziele</p>", page);
        Assert.Contains("Ohne sichtbare Makroziele kein Strich.", page);
    }

    private static JsonElement Exercise(JsonElement workout, string name) => workout.GetProperty("exercises")
        .EnumerateArray()
        .Single(item => item.GetProperty("name").GetString() == name);
}
