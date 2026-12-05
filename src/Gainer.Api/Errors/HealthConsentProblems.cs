using Microsoft.AspNetCore.Mvc;

namespace Gainer.Api.Errors;

/// <summary>Problem responses with a stable <c>code</c> for the health-data consent.</summary>
internal static class HealthConsentProblems
{
    public const string RequiredCode = "health_consent_required";

    /// <summary>The account has not agreed to the current notice; no domain service ran.</summary>
    public static ProblemDetails Required(HttpContext httpContext) =>
        Create(httpContext, StatusCodes.Status403Forbidden, "Health data consent is required.", RequiredCode);

    /// <summary>The client agreed to a notice version other than the current one.</summary>
    public static ObjectResult VersionMismatch(HttpContext httpContext, string code) =>
        ToResult(Create(
            httpContext,
            StatusCodes.Status422UnprocessableEntity,
            "The consent version is not current.",
            code));

    private static ObjectResult ToResult(ProblemDetails problemDetails) => new(problemDetails)
    {
        StatusCode = problemDetails.Status,
        ContentTypes = { "application/problem+json" },
    };

    private static ProblemDetails Create(HttpContext httpContext, int status, string title, string code)
    {
        var problemDetails = new ProblemDetails
        {
            Status = status,
            Title = title,
            Type = ProblemDetailsConfiguration.GetTypeUri(status),
        };
        ProblemDetailsConfiguration.AddStableExtensions(httpContext, problemDetails);
        problemDetails.Extensions["code"] = code;
        return problemDetails;
    }
}
