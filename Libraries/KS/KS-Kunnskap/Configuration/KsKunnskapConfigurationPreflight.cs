using KS_Kunnskap.Tasks;
using Microsoft.Extensions.Configuration;
using Platform.Configuration.Options;
using Platform.Integrations.KsKunnskap.OpenAPI;
using Platform.Security.KsFiks.Composition;
using Platform.Security.KsFiks.Configuration;
using Platform.Security.Maskinporten.Configuration;

namespace KS_Kunnskap.Configuration;

public static class KsKunnskapConfigurationPreflight
{
    public static IReadOnlyList<string> Validate(IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(configuration);

        var failures = new List<string>();
        failures.AddRange(OptionsConfigurationValidation.Validate<
            KsEnvironmentOptions,
            KsEnvironmentOptionsValidator>(configuration.GetSection(KsEnvironmentOptions.SectionName)));
        failures.AddRange(OptionsConfigurationValidation.Validate<
            KsKunnskapApiOptions,
            KsKunnskapApiOptionsValidator>(
            configuration.GetSection(KsKunnskapApiOptions.SectionName),
            options => options.BaseUrl = configuration[$"{KsEnvironmentOptions.SectionName}:Api"]
                ?? string.Empty));
        failures.AddRange(OptionsConfigurationValidation.Validate<
            MaskinportenOptions,
            MaskinportenOptionsValidator>(configuration.GetSection(MaskinportenOptions.SectionName)));
        failures.AddRange(OptionsConfigurationValidation.Validate<
            FiksIntegrationOptions,
            FiksIntegrationOptionsValidator>(configuration.GetFiksIntegrationSection()));
        failures.AddRange(OptionsConfigurationValidation.Validate<
            StructureSyncOptions,
            StructureSyncOptionsValidator>(configuration.GetSection(StructureSyncOptions.SectionName)));

        return failures.Distinct(StringComparer.Ordinal).ToArray();
    }
}
