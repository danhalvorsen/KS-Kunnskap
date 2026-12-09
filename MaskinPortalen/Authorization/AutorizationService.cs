using Libraries.OpenAPI;
using Microsoft.Extensions.Options;

namespace MaskinPortalen.Authorization;

public sealed class AutorizationService(IOptions<FiksIntegrationOptions> options)
    : IKsKunnskapIntegrationCredentialsProvider
{
    public string IntegrationId => options.Value.IntegrationId;

    public string IntegrationPassword => options.Value.IntegrationPassword;
}
