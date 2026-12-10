using System.Text.Json;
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

    private static JsonElement Exercise(JsonElement workout, string name) => workout.GetProperty("exercises")
        .EnumerateArray()
        .Single(item => item.GetProperty("name").GetString() == name);
}
