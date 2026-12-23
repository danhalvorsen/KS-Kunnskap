namespace Platform.Security.Maskinporten.Authentication;

// Infrastructure port: implemented by the selected token acquisition adapter.
public interface IMaskinportenTokenSource
{
    Task<string> AcquireAsync(string scope, CancellationToken cancellationToken);
}
