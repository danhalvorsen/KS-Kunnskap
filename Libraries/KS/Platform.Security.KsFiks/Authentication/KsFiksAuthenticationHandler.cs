using Platform.Security.KsFiks.Authorization;
using Platform.Security.KsFiks.Configuration;
using Platform.Security.KsFiks.Protocol;
using Platform.Security.Maskinporten.Abstractions;
using System.Net.Http.Headers;

namespace Platform.Security.KsFiks.Authentication;

internal sealed class KsFiksAuthenticationHandler(
    IMaskinportenTokenProvider tokens,
    IMaskinportenEnvironment environment,
    IFiksIntegrationCredentialsProvider credentials) : DelegatingHandler
{
    protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
    {
        var target = KsServiceEnvironment.ForMaskinporten(environment.Endpoint)?.Api;
        var uri = request.RequestUri;
        if (target is null || uri is not { IsAbsoluteUri: true }
            || uri.Scheme != Uri.UriSchemeHttps || uri.IdnHost != target.IdnHost
            || uri.Port != target.Port || !string.IsNullOrEmpty(uri.UserInfo))
            throw new InvalidOperationException("KS Fiks request target is outside the selected API environment.");
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer",
            await tokens.GetAccessTokenAsync(KsFiksScopes.Fiks, cancellationToken).ConfigureAwait(false));
        SetHeader(request, KsRequestHeaders.IntegrationId, credentials.IntegrationId);
        SetHeader(request, KsRequestHeaders.IntegrationPassword, credentials.IntegrationPassword);
        return await base.SendAsync(request, cancellationToken).ConfigureAwait(false);
    }

    private static void SetHeader(HttpRequestMessage request, string name, string value)
    {
        request.Headers.Remove(name);
        if (value.Any(char.IsControl) || !request.Headers.TryAddWithoutValidation(name, value))
            throw new InvalidOperationException("Invalid KS Fiks integration header.");
    }
}
