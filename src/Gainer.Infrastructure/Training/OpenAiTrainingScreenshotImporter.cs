using System.Text.Json;
using Gainer.Core.Ai;
using Gainer.Core.Insights;
using Gainer.Core.Nutrition;
using Gainer.Core.Security;
using Gainer.Core.Training;

namespace Gainer.Infrastructure.Training;

/// <summary>Reads plans and last workouts from screenshots with one request for all images.</summary>
public sealed class OpenAiTrainingScreenshotImporter(
    IOpenAiResponsesProvider provider,
    IMealImageSanitizer sanitizer,
    ITrainingImportQuota quota,
    IUserContext userContext,
    TimeProvider timeProvider) : ITrainingScreenshotImporter
{
    /// <summary>Ten screenshots with all sets need more than the configured limit of the other AI functions.</summary>
    internal const int MaximumOutputTokens = 8_000;

    public async Task<TrainingImportDraft> ImportAsync(
        IReadOnlyList<MealImageInput> images,
        CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(images);
        Guid userId = userContext.UserId ?? throw new UnauthorizedAccessException("An authenticated user is required.");
        if (images.Count == 0)
            throw new TrainingImportException("invalid_input", "At least one screenshot is required.");
        if (images.Count > TrainingImportLimits.MaximumImages)
            throw new TrainingImportException("too_many_images", "At most 10 screenshots can be read at once.");

        var sanitized = new List<SanitizedMealImage>(images.Count);
        try
        {
            await SanitizeAsync(images, sanitized, cancellationToken);
            // Only a request that reaches the provider counts, so a broken image costs no import.
            await using IAsyncDisposable lease = await quota.AcquireAsync(userId, cancellationToken);
            (IReadOnlyList<ImportedPlan> plans, IReadOnlyList<int> unassigned) = await ReadAsync(sanitized, cancellationToken);
            if (plans.Count == 0)
                throw new TrainingImportException("no_training_found", "The screenshots show no training plan.", 422);
            return new TrainingImportDraft(plans, unassigned, quota.Remaining(userId));
        }
        finally
        {
            foreach (SanitizedMealImage image in sanitized) Array.Clear(image.Bytes);
        }
    }

    private async Task SanitizeAsync(
        IReadOnlyList<MealImageInput> images,
        List<SanitizedMealImage> sanitized,
        CancellationToken cancellationToken)
    {
        try
        {
            foreach (MealImageInput image in images)
                sanitized.Add(await sanitizer.SanitizeAsync(image, cancellationToken));
        }
        catch (MealEstimationException exception)
        {
            throw new TrainingImportException(exception.Code, exception.Message, exception.StatusCode, exception);
        }
    }

    private async Task<(IReadOnlyList<ImportedPlan> Plans, IReadOnlyList<int> UnassignedImages)> ReadAsync(
        List<SanitizedMealImage> images,
        CancellationToken cancellationToken)
    {
        try
        {
            JsonElement response = await provider.CreateResponseAsync(
                TrainingImportPrompt.Build(images), MaximumOutputTokens, cancellationToken);
            return TrainingImportReply.Parse(response, images.Count, timeProvider.Today(LocalDays.Default));
        }
        catch (OpenAiProviderException exception)
        {
            // 429 is reserved for the user's own daily budget; a busy provider is an outage for the app.
            int status = exception.Code switch
            {
                "provider_timeout" => 504,
                "invalid_provider_response" => 502,
                _ => 503,
            };
            throw new TrainingImportException(exception.Code, "The screenshot import is temporarily unavailable.", status, exception);
        }
        catch (JsonException exception)
        {
            throw new TrainingImportException("invalid_provider_response", "The AI provider returned an invalid answer.", 502, exception);
        }
    }
}
