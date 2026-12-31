using System.Text.Json;

namespace Gainer.Core.Ai;

public interface IOpenAiResponsesProvider
{
    /// <param name="request">The Responses API request; the provider sets model, storage and limits itself.</param>
    /// <param name="maxOutputTokens">Limit for this request; without it the configured limit applies.</param>
    /// <param name="cancellationToken">Cancels the request.</param>
    Task<JsonElement> CreateResponseAsync(
        JsonElement request,
        int? maxOutputTokens = null,
        CancellationToken cancellationToken = default);
}

public sealed class OpenAiProviderException(
    string code,
    string message,
    int? statusCode = null,
    Exception? innerException = null) : Exception(message, innerException)
{
    public string Code { get; } = code;
    public int? StatusCode { get; } = statusCode;
}
