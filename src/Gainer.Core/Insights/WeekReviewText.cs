using System.Globalization;
using Gainer.Core.BodyTracking;
using Gainer.Core.Profile;

namespace Gainer.Core.Insights;

/// <summary>
/// The sentences of the week review (rules in contracts/fixtures/week-review.json); the app has the same texts in
/// <c>weekReviewSummary</c> (week_review.dart).
/// </summary>
public static class WeekReviewText
{
    private const string Minus = "−";

    /// <summary>Up to three sentences: training, nutrition, weight; a sentence without content is left out.</summary>
    public static IReadOnlyList<string> Summary(WeekReview review, ProfileWeightUnit unit)
    {
        ArgumentNullException.ThrowIfNull(review);
        var sentences = new List<string>(3);
        if (review.Training is { } training) sentences.Add(TrainingSentence(training));
        if (review.Nutrition is { } nutrition) sentences.Add(NutritionSentence(nutrition));
        if (review.Weight is { } weight && WeightSentence(weight, unit) is { } sentence) sentences.Add(sentence);
        return sentences;
    }

    private static string TrainingSentence(WeekReviewTraining training)
    {
        string days = training.WeeklyGoal is { } goal
            ? $"{training.TrainingDays} von {goal} {GoalDays(goal)}"
            : $"{training.TrainingDays} {TrainingDays(training.TrainingDays)}";
        string volume = training.VolumeChangePercent switch
        {
            null => string.Empty,
            0 => ", Volumen wie Vorwoche",
            > 0 and var up => $", Volumen +{up} %",
            var down => $", Volumen {Minus}{-down} %",
        };
        string records = training.Records.Count switch
        {
            0 => string.Empty,
            1 => ", 1 neuer Rekord",
            var count => $", {count} neue Rekorde",
        };
        return $"{days}{volume}{records}.";
    }

    private static string GoalDays(int goal) => goal == 1 ? "Trainingstag" : "Trainingstagen";

    private static string TrainingDays(int days) => days == 1 ? "Trainingstag" : "Trainingstage";

    private static string NutritionSentence(WeekReviewNutrition nutrition)
    {
        string calories = nutrition.CaloriesTargetDays > 0
            ? $"Kalorienziel an {nutrition.CaloriesHitDays} von {nutrition.CaloriesTargetDays} Tagen"
            : $"{nutrition.LoggedDays} von 7 Tagen erfasst";
        string protein = nutrition.ProteinTargetDays > 0
            ? $", Protein an {nutrition.ProteinHitDays} von {nutrition.ProteinTargetDays}"
            : string.Empty;
        return $"{calories}{protein}.";
    }

    private static string? WeightSentence(WeekReviewWeight weight, ProfileWeightUnit unit)
    {
        string? word = weight.Goal is { } goal ? StatusWord(goal) : null;
        if (weight.ChangeKg is not { } change)
        {
            return word is null ? null : $"Körperziel: {word}.";
        }

        decimal shown = decimal.Round(Math.Abs(ToUnit(change, unit)), 1, MidpointRounding.AwayFromZero);
        string sign = change > 0 ? "+" : Minus;
        string difference = shown == 0
            ? "Gewicht unverändert zur Vorwoche"
            : $"Gewicht {sign}{Number(shown)} {UnitLabel(unit)} zur Vorwoche";
        return word is null ? $"{difference}." : $"{difference}, {word}.";
    }

    /// <summary>The word of the goal display (body_goal_progress_view.dart).</summary>
    public static string StatusWord(WeekReviewGoalStatus goal)
    {
        ArgumentNullException.ThrowIfNull(goal);
        return goal.Status switch
        {
            BodyGoalPace.OnTrack => goal.Maintain ? "stabil" : "auf Kurs",
            BodyGoalPace.TooSlow => goal.HasTargetDate ? "zu langsam" : "kaum Bewegung",
            BodyGoalPace.WrongDirection => goal.Maintain ? "entfernt sich" : "falsche Richtung",
            BodyGoalPace.Reached => "Ziel erreicht",
            _ => "zu wenig Messungen",
        };
    }

    /// <summary>Kilograms in the account unit (1 kg = 2.2046226218 lb, as the app's body weights).</summary>
    public static decimal ToUnit(decimal kilograms, ProfileWeightUnit unit)
    {
        const decimal poundsPerKilogram = 2.2046226218m;
        return unit == ProfileWeightUnit.Lb ? kilograms * poundsPerKilogram : kilograms;
    }

    private static string UnitLabel(ProfileWeightUnit unit) => unit == ProfileWeightUnit.Lb ? "lbs" : "kg";

    private static string Number(decimal value) =>
        value.ToString("0.#", CultureInfo.InvariantCulture).Replace('.', ',');
}
