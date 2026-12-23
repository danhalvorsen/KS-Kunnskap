using Microsoft.Extensions.Options;
using Platform.Security.Maskinporten.Abstractions;

namespace Platform.Security.Maskinporten.Configuration;

internal sealed class MaskinportenEnvironmentConfiguration(IMaskinportenEnvironment environment)
    : IConfigureOptions<MaskinportenOptions>
{
    public void Configure(MaskinportenOptions options)
    {
        if (environment.Endpoint == MaskinportenEndpoints.Production)
            options.IsProduction = true;
        else if (environment.Endpoint == MaskinportenEndpoints.Test)
            options.IsProduction = false;
        // Unknown environments are rejected by application environment validation and the token adapter.
    }
}
