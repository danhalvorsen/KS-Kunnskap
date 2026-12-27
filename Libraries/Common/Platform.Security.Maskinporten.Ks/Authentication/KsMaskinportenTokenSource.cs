using Ks.Fiks.Maskinporten.Client;
using Microsoft.Extensions.Options;
using Platform.Security.Maskinporten.Abstractions;
using Platform.Security.Maskinporten.Authentication;
using Platform.Security.Maskinporten.Configuration;
using Platform.Security.Maskinporten.Ks.Composition;
using System.Security.Cryptography.X509Certificates;

namespace Platform.Security.Maskinporten.Ks.Authentication;

internal sealed class KsMaskinportenTokenSource(
    IOptions<MaskinportenOptions> options,
    IMaskinportenEnvironment environment,
    IHttpClientFactory clients) : IMaskinportenTokenSource, IDisposable
{
    private readonly SemaphoreSlim gate = new(1, 1);
    private MaskinportenClient? client;
    private HttpClient? http;
    private X509Certificate2? certificate;

    public async Task<string> AcquireAsync(string scope, CancellationToken cancellationToken)
    {
        await gate.WaitAsync(cancellationToken).ConfigureAwait(false);
        try
        {
            cancellationToken.ThrowIfCancellationRequested();
            var sdk = client ??= CreateClient();
            // The SDK owns token caching and does not accept a CancellationToken.
            // Do not abandon an in-flight exchange or release the gate while it is running.
            var result = await sdk.GetAccessToken(scope).ConfigureAwait(false);
            cancellationToken.ThrowIfCancellationRequested();
            return result.Token;
        }
        catch (OperationCanceledException) when (cancellationToken.IsCancellationRequested) { throw; }
        catch (Exception exception) when (exception is not OutOfMemoryException)
        {
            cancellationToken.ThrowIfCancellationRequested();
            // Never propagate vendor response bodies, credentials or token contents.
            throw new MaskinportenTokenException("Maskinporten token acquisition failed.");
        }
        finally { gate.Release(); }
    }

    private MaskinportenClient CreateClient()
    {
        var settings = options.Value;
        var endpoint = environment.Endpoint;
        if (endpoint != MaskinportenEndpoints.Test && endpoint != MaskinportenEndpoints.Production)
            throw new MaskinportenTokenException("Unsupported Maskinporten environment.");
        var loaded = X509CertificateLoader.LoadPkcs12FromFile(settings.CertificatePath,
            settings.CertificatePassword, X509KeyStorageFlags.EphemeralKeySet);
        HttpClient? transport = null;
        try
        {
            if (!loaded.HasPrivateKey) throw new MaskinportenTokenException("Maskinporten certificate has no private key.");
            var configuration = endpoint == MaskinportenEndpoints.Production
                ? MaskinportenClientConfigurationFactory.CreateProdConfiguration(settings.Issuer, loaded)
                : MaskinportenClientConfigurationFactory.CreateTestConfiguration(settings.Issuer, loaded);
            transport = clients.CreateClient(KsMaskinportenHttpClient.Name);
            var sdk = new MaskinportenClient(configuration, transport);
            certificate = loaded;
            http = transport;
            return sdk;
        }
        catch
        {
            transport?.Dispose();
            loaded.Dispose();
            throw;
        }
    }

    public void Dispose()
    {
        http?.Dispose();
        certificate?.Dispose();
        gate.Dispose();
    }
}
