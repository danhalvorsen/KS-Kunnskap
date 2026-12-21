using Microsoft.Extensions.Configuration;
using Platform.DPH_ORG.Configuration;

namespace Platform.DPH_ORG.Composition;

public static class ConfigurationExtensions
{
    public static IConfigurationSection GetDphOrgSection(this IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(configuration);
        return configuration.GetSection(DphOrgOptions.SectionName);
    }
}
