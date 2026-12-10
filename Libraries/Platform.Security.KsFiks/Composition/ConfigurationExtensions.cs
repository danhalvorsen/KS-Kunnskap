using Microsoft.Extensions.Configuration;

namespace Platform.Security.KsFiks;

public static class ConfigurationExtensions
{
    public static IConfigurationSection GetFiksIntegrationSection(this IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(configuration);
        return configuration.GetSection(FiksIntegrationOptions.SectionName);
    }
}
