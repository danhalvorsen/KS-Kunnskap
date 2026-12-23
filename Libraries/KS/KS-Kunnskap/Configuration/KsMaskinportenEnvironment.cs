using Microsoft.Extensions.Options;
using Platform.Security.Maskinporten.Abstractions;

namespace KS_Kunnskap.Configuration;

internal sealed class KsMaskinportenEnvironment(IOptions<KsEnvironmentOptions> options)
    : IMaskinportenEnvironment
{
    public Uri Endpoint => options.Value.Maskinporten!;
}
