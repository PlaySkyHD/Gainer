using System.Text.Json;
using Gainer.Api.Sharing;
using Gainer.Core.Nutrition;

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

    private static JsonElement Exercise(JsonElement workout, string name) => workout.GetProperty("exercises")
        .EnumerateArray()
        .Single(item => item.GetProperty("name").GetString() == name);
}
