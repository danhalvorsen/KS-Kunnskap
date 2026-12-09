using Libraries.OpenAPI;
using Microsoft.Extensions.Options;

namespace MaskinPortalen.Authentication;

internal sealed class MaskinportenEnvironmentConfiguration(IMaskinportenEnvironment environment)
    : IConfigureOptions<MaskinportenOptions>
{
    public void Configure(MaskinportenOptions options)
    {
        var selected = KsServiceEnvironment.ForMaskinporten(environment.Endpoint)
            ?? throw new InvalidOperationException("Unsupported Maskinporten environment endpoint.");
        options.IsProduction = selected == KsServiceEnvironment.Production;
    }
}
