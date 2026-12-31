using Gainer.Api.Composition;
using Gainer.Api.Security;
using Gainer.Contracts.Training;
using Gainer.Core.Nutrition;
using Gainer.Core.Training;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Gainer.Api.Controllers;

[ApiController]
[Authorize]
[Route(ApiConstants.Version1Route + "/training")]
[ResponseCache(Location = ResponseCacheLocation.None, NoStore = true)]
public sealed class TrainingScreenshotImportsController(ITrainingScreenshotImporter importer) : ControllerBase
{
    // The app sends up to ten images of at most 2 MB each.
    private const int MaximumRequestBytes = 24 * 1024 * 1024;

    /// <summary>
    /// Reads training plans and their last workout from 1 to 10 screenshots. The draft is returned for review and
    /// neither the images nor the draft are stored.
    /// </summary>
    [HttpPost("screenshot-imports")]
    [RequireAiConsent]
    [Consumes("multipart/form-data")]
    [RequestSizeLimit(MaximumRequestBytes)]
#pragma warning disable S5693 // Ten images need more than the 8 MB the rule allows; sign-in, consent and a daily quota apply.
    [RequestFormLimits(MultipartBodyLengthLimit = MaximumRequestBytes)]
#pragma warning restore S5693
    [ProducesResponseType<TrainingScreenshotImportResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status400BadRequest)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status403Forbidden)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status422UnprocessableEntity)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status429TooManyRequests)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status502BadGateway)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status503ServiceUnavailable)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status504GatewayTimeout)]
    public async Task<ActionResult<TrainingScreenshotImportResponse>> ImportScreenshots(
        [FromForm] IReadOnlyList<IFormFile>? images,
        CancellationToken cancellationToken = default)
    {
        var uploaded = new List<MealImageInput>();
        try
        {
            // The importer rejects a wrong count; more images than allowed are not even copied.
            foreach (IFormFile image in (images ?? []).Take(TrainingImportLimits.MaximumImages + 1))
                uploaded.Add(await ReadAsync(image, cancellationToken));
            TrainingImportDraft draft = await importer.ImportAsync(uploaded, cancellationToken);
            Response.Headers.CacheControl = "no-store, private";
            return Ok(ToResponse(draft));
        }
        catch (TrainingImportException exception)
        {
            var problem = new ProblemDetails
            {
                Status = exception.StatusCode,
                Title = "Screenshot import failed",
                Detail = exception.Message,
            };
            problem.Extensions["code"] = exception.Code;
            return StatusCode(exception.StatusCode, problem);
        }
        finally
        {
            foreach (MealImageInput image in uploaded) Array.Clear(image.Bytes);
        }
    }

    private static async Task<MealImageInput> ReadAsync(IFormFile image, CancellationToken cancellationToken)
    {
        byte[] bytes = new byte[checked((int)image.Length)];
        await using Stream stream = image.OpenReadStream();
        await stream.ReadExactlyAsync(bytes, cancellationToken);
        return new MealImageInput(bytes, image.ContentType);
    }

    private static TrainingScreenshotImportResponse ToResponse(TrainingImportDraft draft) => new(
        draft.Plans.Select(plan => new ImportedPlanResponse(
            plan.Name,
            plan.LastWorkoutDate,
            plan.Exercises.Select(exercise => new ImportedExerciseResponse(
                exercise.NameInImage,
                exercise.ExerciseId,
                exercise.SupersetGroup,
                exercise.PlannedSets,
                exercise.Sets.Select(set => new ImportedSetResponse(
                    set.Type,
                    set.Weight,
                    set.WeightUnit,
                    set.Repetitions,
                    set.DurationSeconds)).ToArray())).ToArray())).ToArray(),
        draft.UnassignedImages,
        draft.RemainingToday);
}
