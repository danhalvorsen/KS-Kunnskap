using Microsoft.Extensions.Options;

namespace Platform.Security.KsFiks;

internal sealed class FiksIntegrationCredentialsProvider(IOptions<FiksIntegrationOptions> options)
    : IFiksIntegrationCredentialsProvider
{
    public string IntegrationId => options.Value.IntegrationId;

    public string IntegrationPassword => options.Value.IntegrationPassword;
}
