using KS_Kunnskap.Configuration;
using Microsoft.Extensions.Options;
using Platform.Security.Maskinporten.Abstractions;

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
