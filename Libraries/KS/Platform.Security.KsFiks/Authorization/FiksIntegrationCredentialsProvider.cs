using Microsoft.Extensions.Options;
using Platform.Security.KsFiks.Configuration;

namespace Platform.Security.KsFiks.Authorization;

internal sealed class FiksIntegrationCredentialsProvider(IOptions<FiksIntegrationOptions> options)
    : IFiksIntegrationCredentialsProvider
{
    public string IntegrationId => options.Value.IntegrationId;

    public string IntegrationPassword => options.Value.IntegrationPassword;
}
