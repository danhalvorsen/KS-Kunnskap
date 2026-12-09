using System.Net.Http.Headers;

namespace Libraries.OpenAPI;

internal sealed class KsKunnskapAuthenticationHandler(
    IKsKunnskapAccessTokenProvider tokenProvider,
    IKsKunnskapIntegrationCredentialsProvider credentialsProvider) : DelegatingHandler
{
    protected override async Task<HttpResponseMessage> SendAsync(
        HttpRequestMessage request,
        CancellationToken cancellationToken)
    {
        var token = await tokenProvider.GetAccessTokenAsync(cancellationToken);
        if (string.IsNullOrWhiteSpace(token))
        {
            throw new InvalidOperationException("The KS access token provider returned an empty token.");
        }

        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        SetHeader(request, KsRequestHeaders.IntegrationId, credentialsProvider.IntegrationId);
        SetHeader(request, KsRequestHeaders.IntegrationPassword, credentialsProvider.IntegrationPassword);

        return await base.SendAsync(request, cancellationToken);
    }

    private static void SetHeader(HttpRequestMessage request, string name, string value)
    {
        request.Headers.Remove(name);
        request.Headers.TryAddWithoutValidation(name, value);
    }
}
