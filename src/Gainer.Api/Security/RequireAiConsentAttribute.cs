using Gainer.Api.Errors;
using Gainer.Core.Ai;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Filters;

namespace Gainer.Api.Security;

/// <summary>
/// Rejects the action with 403 <c>ai_consent_required</c> unless the account agreed to the current AI notice.
/// Runs before model binding, so without consent neither the upload is read nor quota or provider are touched.
/// </summary>
[AttributeUsage(AttributeTargets.Method | AttributeTargets.Class, Inherited = true)]
public sealed class RequireAiConsentAttribute() : TypeFilterAttribute(typeof(RequireAiConsentFilter));

internal sealed class RequireAiConsentFilter(IAiConsents consents) : IAsyncResourceFilter
{
    public async Task OnResourceExecutionAsync(ResourceExecutingContext context, ResourceExecutionDelegate next)
    {
        AiConsentStatus status = await consents.GetAsync(context.HttpContext.RequestAborted);
        if (!status.IsGranted)
        {
            context.Result = AiConsentProblems.Required(context.HttpContext);
            return;
        }

        await next();
    }
}
