using System.Text.Json;
using Gainer.Api.Errors;
using Gainer.Core.Access;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Gainer.Api.Security;

/// <summary>
/// Lets authenticated requests reach the endpoint without the health-data consent. Only for sign-in, sessions,
/// invitations, the consent itself, account management and the system status; every other endpoint needs consent.
/// </summary>
[AttributeUsage(AttributeTargets.Class | AttributeTargets.Method, Inherited = true)]
public sealed class AllowWithoutHealthConsentAttribute : Attribute;

/// <summary>How an endpoint relates to the health-data consent.</summary>
public enum HealthConsentRule
{
    /// <summary>The endpoint allows anonymous calls; there is no account to check.</summary>
    Anonymous,

    /// <summary>The endpoint is marked with <see cref="AllowWithoutHealthConsentAttribute" />.</summary>
    Exempt,

    /// <summary>An authenticated call needs the current consent.</summary>
    Enforced,
}

/// <summary>The single classification used by the middleware and the route guard test.</summary>
public static class HealthConsentEndpointRules
{
    /// <summary>
    /// Set on the request when the middleware refused it, so the MCP challenge does not ask for a new authorization:
    /// a new token would not help without consent in the app.
    /// </summary>
    public const string RefusedItem = "Gainer.HealthConsentRefused";

    public static HealthConsentRule Classify(Endpoint endpoint)
    {
        ArgumentNullException.ThrowIfNull(endpoint);
        if (endpoint.Metadata.GetMetadata<AllowWithoutHealthConsentAttribute>() is not null)
        {
            return HealthConsentRule.Exempt;
        }

        return endpoint.Metadata.GetMetadata<IAllowAnonymous>() is not null
            ? HealthConsentRule.Anonymous
            : HealthConsentRule.Enforced;
    }
}

/// <summary>
/// Answers 403 <c>health_consent_required</c> for every authenticated request to an enforced endpoint, MCP included,
/// while the account has not agreed to the current notice. Runs after authorization and before model binding, so no
/// domain service sees the request. New endpoints are enforced unless they opt out.
/// </summary>
internal sealed class HealthConsentEnforcementMiddleware(RequestDelegate next)
{
    private static readonly JsonSerializerOptions ProblemJsonOptions = new(JsonSerializerDefaults.Web);

    public async Task InvokeAsync(HttpContext context)
    {
        Endpoint? endpoint = context.GetEndpoint();
        if (endpoint is null
            || context.User.Identity?.IsAuthenticated != true
            || HealthConsentEndpointRules.Classify(endpoint) != HealthConsentRule.Enforced)
        {
            await next(context);
            return;
        }

        IHealthConsents consents = context.RequestServices.GetRequiredService<IHealthConsents>();
        HealthConsentStatus status = await consents.GetAsync(context.RequestAborted);
        if (status.IsGranted)
        {
            await next(context);
            return;
        }

        // Written directly: the problem-details service would replace the stable code with the generic one.
        ProblemDetails problem = HealthConsentProblems.Required(context);
        context.Items[HealthConsentEndpointRules.RefusedItem] = true;
        context.Response.StatusCode = StatusCodes.Status403Forbidden;
        await context.Response.WriteAsJsonAsync(problem, ProblemJsonOptions, "application/problem+json", context.RequestAborted);
    }
}
