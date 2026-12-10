using Gainer.Api.Composition;
using Gainer.Api.Sharing;
using Gainer.Core.Sharing;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.Extensions.Options;

namespace Gainer.Api.Controllers;

/// <summary>
/// The public read-only page of a share link. Anonymous by design (exception in the security rules): 128 bits of
/// random token, 60 calls per minute and IP, and one byte-identical 404 page for every invalid case. Nothing here logs
/// the token; logs and traces carry only the route template.
/// </summary>
[AllowAnonymous]
[Route("s")]
[ApiExplorerSettings(IgnoreApi = true)]
[EnableRateLimiting(ApiConstants.SharePageRateLimitPolicy)]
public sealed class SharePageController(ISharedPageLookup lookup, IOptions<IdentityPasskeyOptions> passkeys) : ControllerBase
{
    [HttpGet("og.png")]
    public IActionResult Image()
    {
        SharePageResponses.Apply(Response, cacheable: true);
        return File(SharePageResponses.Image, "image/png");
    }

    [HttpGet("{token}")]
    public async Task<IActionResult> Page(string token, CancellationToken cancellationToken)
    {
        SharePageResponses.Apply(Response, cacheable: false);
        SharedPage? page = await lookup.FindAsync(token, cancellationToken);
        ShareSnapshot? snapshot = page is null ? null : Read(page.Snapshot);
        if (page is null || snapshot is null)
        {
            return Html(SharePage.NotFound, StatusCodes.Status404NotFound);
        }

        string origin = passkeys.Value.ServerDomain is { Length: > 0 } domain ? "https://" + domain : string.Empty;
        return Html(SharePage.Render(snapshot, page, origin), StatusCodes.Status200OK);
    }

    private static ShareSnapshot? Read(string json)
    {
        try
        {
            return ShareSnapshot.Deserialize(json);
        }
        catch (System.Text.Json.JsonException)
        {
            return null;
        }
    }

    private static ContentResult Html(string body, int statusCode) =>
        new() { Content = body, ContentType = SharePageResponses.HtmlContentType, StatusCode = statusCode };
}
