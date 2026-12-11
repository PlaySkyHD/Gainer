using System.Globalization;
using Gainer.Api.Composition;
using Gainer.Contracts.Sync;
using Gainer.Core.Feedback;
using Gainer.Core.Sharing;
using Gainer.Contracts.Sharing;
using Gainer.Core.Memory;
using Gainer.Core.Sync;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace Gainer.Api.Controllers;

[ApiController]
[Authorize]
[EnableRateLimiting(ApiConstants.AccountExportRateLimitPolicy)]
[Route(ApiConstants.Version1Route + "/account/export")]
[ResponseCache(Location = ResponseCacheLocation.None, NoStore = true)]
public sealed class AccountExportController(IAccountDataExport export, TimeProvider timeProvider) : ControllerBase
{
    [HttpGet]
    [ProducesResponseType<AccountExportResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType<ProblemDetails>(StatusCodes.Status429TooManyRequests)]
    public async Task<ActionResult<AccountExportResponse>> Get(CancellationToken cancellationToken)
    {
        DateTimeOffset now = timeProvider.GetUtcNow();
        AccountDataExport data = await export.ExportAsync(cancellationToken);
        string fileName = $"gainer-export-{now.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture)}.json";
        Response.Headers.ContentDisposition = $"attachment; filename=\"{fileName}\"";
        return Ok(new AccountExportResponse(
            AccountExportFormat.Name,
            AccountExportFormat.SchemaVersion,
            SyncProtocol.CurrentVersion,
            now,
            data.AsOfRevision,
            data.Resources.Select(item => new AccountExportResourceResponse(
                item.ResourceType,
                item.ResourceId,
                item.Version,
                item.Snapshot)).ToList(),
            data.UserMemories.Select(item => new UserMemoryExportResponse(
                item.Id,
                UserMemoryRules.ToWire(item.Category),
                item.Text,
                item.CreatedAtUtc,
                item.UpdatedAtUtc,
                item.Version)).ToList(),
            data.Feedback.Select(item => new FeedbackExportResponse(
                FeedbackRules.ToWire(item.Category),
                item.Area,
                FeedbackRules.ToWire(item.Source),
                item.Text,
                FeedbackRules.ToWire(item.Status),
                item.CreatedAtUtc)).ToList(),
            data.CardioTracks.Select(item => new CardioTrackExportResponse(
                item.SessionId,
                item.OffsetsMs,
                item.LatitudesE6,
                item.LongitudesE6,
                item.AltitudesDm)).ToList())
        {
            ShareLinks = data.ShareLinks.Select(item => new ShareLinkExportResponse
            {
                Kind = ShareLinkRules.ToWire(item.Target.Kind),
                WorkoutId = item.Target.WorkoutId,
                LocalDate = item.Target.LocalDate,
                CardioSessionId = item.Target.CardioSessionId,
                Title = item.Title,
                IncludeNotes = item.Include.Notes,
                IncludeBodyWeight = item.Include.BodyWeight,
                IncludeMeals = item.Include.Meals,
                IncludeHeartRate = item.Include.HeartRate,
                DisplayName = item.DisplayName,
                CreatedAt = item.CreatedAtUtc,
                ExpiresAt = item.ExpiresAtUtc,
            }).ToList(),
        });
    }
}
