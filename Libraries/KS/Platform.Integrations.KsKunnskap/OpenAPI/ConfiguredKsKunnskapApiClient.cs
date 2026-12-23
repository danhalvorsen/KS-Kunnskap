using Libraries.OpenAPI.Generated;
using Microsoft.Extensions.Options;
using Microsoft.Kiota.Abstractions.Authentication;
using Microsoft.Kiota.Http.HttpClientLibrary;
using Platform.Integrations.KsKunnskap.Composition;

namespace Platform.Integrations.KsKunnskap.OpenAPI;

internal sealed class ConfiguredKsKunnskapApiClient : KsKunnskapApiClient
{
    public ConfiguredKsKunnskapApiClient(
        IHttpClientFactory httpClientFactory,
        IOptions<KsKunnskapApiOptions> options)
        : base(CreateAdapter(httpClientFactory, options.Value))
    {
    }

    private static HttpClientRequestAdapter CreateAdapter(
        IHttpClientFactory httpClientFactory,
        KsKunnskapApiOptions options)
    {
        return new HttpClientRequestAdapter(
            new AnonymousAuthenticationProvider(),
            httpClient: httpClientFactory.CreateClient(ServiceCollectionExtensions.HttpClientName))
        {
            BaseUrl = options.BaseUrl.TrimEnd('/')
        };
    }
}
