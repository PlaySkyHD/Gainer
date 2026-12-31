using System.Globalization;
using System.Text.Json;
using System.Text.RegularExpressions;
using Gainer.Core.Training;
using Gainer.Infrastructure.Ai;

namespace Gainer.Infrastructure.Training;

/// <summary>
/// Checks the answer of the screenshot import. A value out of range becomes <see langword="null"/> instead of
/// rejecting the whole answer; the user fills it in the review.
/// </summary>
internal static partial class TrainingImportReply
{
    private const int MaximumNameLength = 160;
    private const int MaximumWeight = 10_000;
    private const int MaximumRepetitions = 10_000;

    /// <exception cref="JsonException">The answer is incomplete or does not match the schema.</exception>
    public static (IReadOnlyList<ImportedPlan> Plans, IReadOnlyList<int> UnassignedImages) Parse(
        JsonElement response,
        int imageCount,
        DateOnly today)
    {
        if (response.ValueKind != JsonValueKind.Object ||
            !response.TryGetProperty("status", out JsonElement status) ||
            status.ValueKind != JsonValueKind.String ||
            status.GetString() != "completed")
            throw new JsonException("The response is not completed.");
        ProviderReply reply = JsonSerializer.Deserialize<ProviderReply>(OpenAiOutputText.Read(response), JsonOptions)
            ?? throw new JsonException("The import payload is missing.");
        // The serializer checks members but not the elements of lists.
        if (HasNull(reply.Images) || HasNull(reply.Plans) ||
            reply.Plans.Any(plan => HasNull(plan.Exercises) || plan.Exercises.Any(exercise => HasNull(exercise.LastSets))))
            throw new JsonException("The import contains a null element.");

        ImportedPlan[] plans = reply.Plans
            .Take(TrainingImportLimits.MaximumPlans)
            .Select(plan => PlanOf(plan, today))
            .Where(plan => plan.Exercises.Count > 0)
            .ToArray();
        return (plans, UnassignedImages(reply.Images, plans, imageCount));
    }

    private static bool HasNull<T>(IReadOnlyList<T> items) where T : class => items.Any(item => item is null);

    private static ImportedPlan PlanOf(ProviderPlan plan, DateOnly today) => new(
        Shorten(plan.Name),
        DateOf(plan.LastWorkoutDateText, plan.LastWorkoutDate, today),
        plan.Exercises
            .Take(TrainingPlanValidation.MaximumEntries)
            .Select(ExerciseOf)
            .Where(exercise => exercise.NameInImage.Length > 0 || exercise.ExerciseId is not null)
            .ToArray());

    private static ImportedExercise ExerciseOf(ProviderExercise exercise) => new(
        Shorten(exercise.NameAsShown),
        TrainingImportPrompt.ExerciseOf(exercise.CatalogNumber),
        IntegerIn(exercise.SupersetGroup, 1, TrainingPlanValidation.MaximumEntries),
        IntegerIn(exercise.PlannedSets, 1, WorkoutValidation.MaximumSetsPerExercise),
        exercise.LastSets.Take(WorkoutValidation.MaximumSetsPerExercise).Select(SetOf).ToArray());

    private static ImportedSet SetOf(ProviderSet set)
    {
        decimal? weight = set.Weight is >= 0 and <= MaximumWeight
            ? Math.Round((decimal)set.Weight.Value, 2, MidpointRounding.AwayFromZero)
            : null;
        return new ImportedSet(
            WorkoutSetTypes.ToStorageValue(WorkoutSetTypes.ParseOrNormal(set.Type)),
            weight,
            weight is not null && set.WeightUnit is "kg" or "lb" ? set.WeightUnit : null,
            IntegerIn(set.Repetitions, 0, MaximumRepetitions),
            IntegerIn(set.DurationSeconds, 1, WorkoutValidation.MaximumSetDurationSeconds));
    }

    private static int? IntegerIn(double? value, int minimum, int maximum) =>
        value is { } number && double.IsInteger(number) && number >= minimum && number <= maximum ? (int)number : null;

    /// <summary>
    /// The model sometimes completes "Yesterday" or a date without a year, so the text in the image has to show the
    /// year of the date.
    /// </summary>
    private static DateOnly? DateOf(string? shown, string? value, DateOnly today) =>
        shown is not null &&
        DateOnly.TryParseExact(value, "yyyy-MM-dd", CultureInfo.InvariantCulture, DateTimeStyles.None, out DateOnly date) &&
        date <= today &&
        FourDigitYear().Matches(shown).Any(year => year.Value == date.Year.ToString("0000", CultureInfo.InvariantCulture))
            ? date
            : null;

    /// <summary>
    /// Every uploaded image has to lead to a returned plan, and an image with performed sets to a plan with sets.
    /// Anything else, also an image the model left out, is named to the user instead of vanishing.
    /// </summary>
    private static int[] UnassignedImages(
        IReadOnlyList<ProviderImage> images,
        IReadOnlyList<ImportedPlan> plans,
        int imageCount) =>
        Enumerable.Range(1, imageCount)
            .Where(number => !images.Any(image => image.Image is { } shown && shown.Equals(number) && IsCovered(image, plans)))
            .ToArray();

    private static bool IsCovered(ProviderImage image, IReadOnlyList<ImportedPlan> plans)
    {
        if (image.PlanName is null || image.Kind is not ("plan" or "workout" or "both")) return false;
        string name = Shorten(image.PlanName);
        return plans.Any(plan =>
            string.Equals(plan.Name, name, StringComparison.OrdinalIgnoreCase) &&
            (image.Kind == "plan" || plan.Exercises.Any(exercise => exercise.Sets.Count > 0)));
    }

    private static string Shorten(string value)
    {
        string trimmed = value.Trim();
        if (trimmed.Length <= MaximumNameLength) return trimmed;
        int length = char.IsHighSurrogate(trimmed[MaximumNameLength - 1]) ? MaximumNameLength - 1 : MaximumNameLength;
        return trimmed[..length].TrimEnd();
    }

    [GeneratedRegex("(?<![0-9])[0-9]{4}(?![0-9])", RegexOptions.CultureInvariant)]
    private static partial Regex FourDigitYear();

    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web)
    {
        RespectNullableAnnotations = true,
        RespectRequiredConstructorParameters = true,
    };

    private sealed record ProviderReply(IReadOnlyList<ProviderImage> Images, IReadOnlyList<ProviderPlan> Plans);

    private sealed record ProviderImage(double? Image, string Kind, string? PlanName);

    private sealed record ProviderPlan(
        string Name,
        string? LastWorkoutDateText,
        string? LastWorkoutDate,
        IReadOnlyList<ProviderExercise> Exercises);

    // Numbers are read as double so that an absurd value becomes an empty field instead of a failed import.
    private sealed record ProviderExercise(
        string NameAsShown,
        double? CatalogNumber,
        double? SupersetGroup,
        double? PlannedSets,
        IReadOnlyList<ProviderSet> LastSets);

    private sealed record ProviderSet(
        string Type,
        double? Weight,
        string? WeightUnit,
        double? Repetitions,
        double? DurationSeconds);
}
