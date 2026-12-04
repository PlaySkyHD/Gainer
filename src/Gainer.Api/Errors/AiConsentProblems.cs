using Microsoft.AspNetCore.Mvc;

namespace Gainer.Api.Errors;

/// <summary>Problem responses with a stable <c>code</c> for the AI consent.</summary>
internal static class AiConsentProblems
{
    public const string RequiredCode = "ai_consent_required";

    /// <summary>The account has not agreed to the current notice; nothing reached the provider.</summary>
    public static ObjectResult Required(HttpContext httpContext) =>
        Create(httpContext, StatusCodes.Status403Forbidden, "AI consent is required.", RequiredCode);

    /// <summary>The client agreed to a notice version other than the current one.</summary>
    public static ObjectResult VersionMismatch(HttpContext httpContext, string code) =>
        Create(httpContext, StatusCodes.Status422UnprocessableEntity, "The consent version is not current.", code);

    private static ObjectResult Create(HttpContext httpContext, int status, string title, string code)
    {
        var problemDetails = new ProblemDetails
        {
            Status = status,
            Title = title,
            Type = ProblemDetailsConfiguration.GetTypeUri(status),
        };
        ProblemDetailsConfiguration.AddStableExtensions(httpContext, problemDetails);
        problemDetails.Extensions["code"] = code;
        return new ObjectResult(problemDetails)
        {
            StatusCode = status,
            ContentTypes = { "application/problem+json" },
        };
    }
}
