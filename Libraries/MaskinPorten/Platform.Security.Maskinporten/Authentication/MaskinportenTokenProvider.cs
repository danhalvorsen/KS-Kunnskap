using Microsoft.Extensions.Options;
using Platform.Security.Maskinporten.Configuration;
using Platform.Security.Maskinporten.Abstractions;

namespace Platform.Security.Maskinporten.Authentication;

internal sealed class MaskinportenTokenProvider(
    IOptions<MaskinportenOptions> options,
    IMaskinportenTokenSource source,
    IMaskinportenEnvironment environment,
    TimeProvider clock) : IMaskinportenTokenProvider
{
    public async Task<string> GetAccessTokenAsync(string scope, CancellationToken cancellationToken = default)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(scope);
        cancellationToken.ThrowIfCancellationRequested();
        if (environment.Endpoint != MaskinportenEndpoints.Test && environment.Endpoint != MaskinportenEndpoints.Production)
            throw new MaskinportenTokenException("Unsupported Maskinporten environment.");
        var token = options.Value.UseStaticToken
            ? options.Value.StaticAccessToken!
            : await source.AcquireAsync(scope, cancellationToken).ConfigureAwait(false);
        cancellationToken.ThrowIfCancellationRequested();
        MaskinportenTokenChecks.EnsureUsable(token, scope, environment.Endpoint, clock.GetUtcNow());
        return token;
    }
}
