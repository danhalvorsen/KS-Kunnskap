using Microsoft.Extensions.Http;
using Microsoft.Extensions.Options;

namespace Platform.Integrations.KsKunnskap;

internal sealed class KsKunnskapHttpClientConfiguration(IOptions<KsKunnskapApiOptions> options)
    : IConfigureNamedOptions<HttpClientFactoryOptions>
{
    public void Configure(string? name, HttpClientFactoryOptions factoryOptions)
    {
        if (name == ServiceCollectionExtensions.HttpClientName)
        {
            factoryOptions.HttpClientActions.Add(client =>
                client.BaseAddress = new Uri(options.Value.BaseUrl, UriKind.Absolute));
        }
    }

    public void Configure(HttpClientFactoryOptions factoryOptions)
    {
        Configure(Microsoft.Extensions.Options.Options.DefaultName, factoryOptions);
    }
}
