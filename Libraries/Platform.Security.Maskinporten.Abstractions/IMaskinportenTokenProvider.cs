namespace Platform.Security.Maskinporten.Abstractions;

public interface IMaskinportenTokenProvider
{
    Task<string> GetAccessTokenAsync(string scope, CancellationToken cancellationToken = default);
}
