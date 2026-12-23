using KS_Kunnskap.Configuration;
using Microsoft.Extensions.Options;

namespace MaskinPortalen.Tests.Composition;

internal sealed class EnvironmentProbe(
    IOptions<KsEnvironmentOptions> environment,
    IOptions<MaskinportenOptions> maskinporten,
    IOptions<KsKunnskapApiOptions> api)
{
    public KsEnvironmentOptions Environment => environment.Value;
    public MaskinportenOptions Maskinporten => maskinporten.Value;
    public KsKunnskapApiOptions Api => api.Value;
}
