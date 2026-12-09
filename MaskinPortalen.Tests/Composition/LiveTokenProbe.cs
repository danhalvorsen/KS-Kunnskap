using KS_Kunnskap.Configuration;
using Libraries.OpenAPI;
using MaskinPortalen.Authentication;
using Microsoft.Extensions.Options;

namespace MaskinPortalen.Tests.Composition;

internal sealed class LiveTokenProbe(
    IOptions<KsEnvironmentOptions> environment,
    IOptions<MaskinportenOptions> options,
    IKsKunnskapAccessTokenProvider provider)
{
    public KsEnvironmentOptions Environment => environment.Value;
    public MaskinportenOptions Options => options.Value;
    public Task<string> GetTokenAsync() => provider.GetAccessTokenAsync();
}
