using Microsoft.Extensions.Configuration;
using Platform.Security.KsFiks.Configuration;

namespace Platform.Security.KsFiks.Composition;

public static class ConfigurationExtensions
{
    public static IConfigurationSection GetFiksIntegrationSection(this IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(configuration);
        return configuration.GetSection(FiksIntegrationOptions.SectionName);
    }
}
