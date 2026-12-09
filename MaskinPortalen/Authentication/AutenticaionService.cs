using Ks.Fiks.Maskinporten.Client;
using Libraries.OpenAPI;
using Microsoft.Extensions.Options;
using System.Security.Cryptography.X509Certificates;

namespace MaskinPortalen.Authentication;

public sealed class AutenticaionService(IOptions<MaskinportenOptions> options)
    : IKsKunnskapAccessTokenProvider
{
    private const string KsFiksScope = "ks:fiks";
    private readonly Lazy<MaskinportenClient> _client = new(() => CreateClient(options.Value));

    public async Task<string> GetAccessTokenAsync(CancellationToken cancellationToken = default)
    {
        cancellationToken.ThrowIfCancellationRequested();

        if (options.Value.UseStaticToken)
        {
            return options.Value.StaticAccessToken!;
        }

        var accessToken = await _client.Value.GetAccessToken(KsFiksScope);
        cancellationToken.ThrowIfCancellationRequested();
        return accessToken.Token;
    }

    private static MaskinportenClient CreateClient(MaskinportenOptions options)
    {
        var certificate = X509CertificateLoader.LoadPkcs12FromFile(
            options.CertificatePath,
            options.CertificatePassword,
            X509KeyStorageFlags.EphemeralKeySet);

        var configuration = options.IsProduction
            ? MaskinportenClientConfigurationFactory.CreateProdConfiguration(options.Issuer, certificate)
            : MaskinportenClientConfigurationFactory.CreateTestConfiguration(options.Issuer, certificate);

        return new MaskinportenClient(configuration);
    }
}
