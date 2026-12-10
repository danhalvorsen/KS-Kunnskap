using Platform.Security.KsFiks;
using Platform.Security.Maskinporten.Abstractions;
using KS_Kunnskap.Configuration;
using Platform.Integrations.KsKunnskap;
using Platform.Security.Maskinporten;
using Microsoft.Extensions.Options;

namespace MaskinPortalen.Tests.Composition;

internal sealed class LiveTokenProbe(
    IOptions<KsEnvironmentOptions> environment,
    IOptions<MaskinportenOptions> options,
    IMaskinportenTokenProvider provider)
{
    public KsEnvironmentOptions Environment => environment.Value;
    public MaskinportenOptions Options => options.Value;
    public Task<string> GetTokenAsync() => provider.GetAccessTokenAsync(KsFiksScopes.Fiks);
}
