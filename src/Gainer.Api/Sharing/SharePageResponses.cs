using Microsoft.Net.Http.Headers;

namespace Gainer.Api.Sharing;

/// <summary>Headers and fixed documents of every response under <c>/s/</c>, the rate limiter's 429 page included.</summary>
public static class SharePageResponses
{
    public const string PathPrefix = "/s";
    public const string HtmlContentType = "text/html; charset=utf-8";

    private static readonly Lazy<byte[]> ImageBytes = new(() =>
    {
        using Stream stream = typeof(SharePageResponses).Assembly.GetManifestResourceStream("Gainer.Api.Sharing.og.png")
            ?? throw new InvalidOperationException("The share preview image is missing.");
        using var memory = new MemoryStream();
        stream.CopyTo(memory);
        return memory.ToArray();
    });

    /// <summary>The fixed preview image without personal data.</summary>
    public static byte[] Image => ImageBytes.Value;

    /// <summary>
    /// No search engines, no referrer, no sniffing, no framing and the hash-based policy. Pages are never stored; only the
    /// fixed image may be cached for a day.
    /// </summary>
    public static void Apply(HttpResponse response, bool cacheable)
    {
        ArgumentNullException.ThrowIfNull(response);
        IHeaderDictionary headers = response.Headers;
        headers.ContentSecurityPolicy = SharePage.ContentSecurityPolicy;
        headers["X-Robots-Tag"] = "noindex, nofollow, noarchive";
        headers["Referrer-Policy"] = "no-referrer";
        headers.XContentTypeOptions = "nosniff";
        headers.XFrameOptions = "DENY";
        headers.CacheControl = cacheable ? "public, max-age=86400" : "no-store";
        if (!cacheable)
        {
            headers.Pragma = "no-cache";
        }
    }

    /// <summary>True for <c>/s</c> and every path below it.</summary>
    public static bool IsSharePath(HttpContext context)
    {
        ArgumentNullException.ThrowIfNull(context);
        return context.Request.Path.StartsWithSegments(PathPrefix);
    }

    /// <summary>The fixed 429 page; the rate limiter calls it instead of ProblemDetails for share pages.</summary>
    public static async ValueTask WriteTooManyAsync(HttpContext context, CancellationToken cancellationToken)
    {
        ArgumentNullException.ThrowIfNull(context);
        HttpResponse response = context.Response;
        response.StatusCode = StatusCodes.Status429TooManyRequests;
        Apply(response, cacheable: false);
        response.Headers[HeaderNames.RetryAfter] = "60";
        response.ContentType = HtmlContentType;
        await response.WriteAsync(SharePage.TooMany, cancellationToken);
    }
}
