namespace Libraries.OpenAPI;

public interface IKsKunnskapAccessTokenProvider
{
    Task<string> GetAccessTokenAsync(CancellationToken cancellationToken = default);
}

public interface IKsKunnskapIntegrationCredentialsProvider
{
    string IntegrationId { get; }

    string IntegrationPassword { get; }
}
