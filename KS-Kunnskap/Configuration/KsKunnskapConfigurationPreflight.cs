using FluentValidation;
using Libraries.OpenAPI;
using MaskinPortalen.Authentication;
using MaskinPortalen.Authorization;
using Microsoft.Extensions.Configuration;
using KS_Kunnskap.Tasks;

namespace KS_Kunnskap.Configuration;

public static class KsKunnskapConfigurationPreflight
{
    public static IReadOnlyList<string> Validate(IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(configuration);

        var failures = new List<string>();
        var environment = Bind<KsEnvironmentOptions>(
            configuration,
            KsEnvironmentOptions.SectionName,
            failures);
        var maskinporten = Bind<MaskinportenOptions>(
            configuration,
            MaskinportenOptions.SectionName,
            failures);
        var fiksIntegration = Bind<FiksIntegrationOptions>(
            configuration,
            FiksIntegrationOptions.SectionName,
            failures);
        var structureSync = Bind<StructureSyncOptions>(
            configuration,
            StructureSyncOptions.SectionName,
            failures);
        var api = Bind<KsKunnskapApiOptions>(
            configuration,
            KsKunnskapApiOptions.SectionName,
            failures);

        api.BaseUrl = environment.Api?.AbsoluteUri ?? string.Empty;
        if (environment.Maskinporten is not null
            && KsServiceEnvironment.ForMaskinporten(environment.Maskinporten) is { } selectedEnvironment)
        {
            maskinporten.IsProduction = selectedEnvironment == KsServiceEnvironment.Production;
        }

        Validate(environment, new KsEnvironmentOptionsValidator(), failures);
        Validate(api, new KsKunnskapApiOptionsValidator(), failures);
        Validate(maskinporten, new MaskinportenOptionsValidator(), failures);
        Validate(fiksIntegration, new FiksIntegrationOptionsValidator(), failures);
        Validate(structureSync, new StructureSyncOptionsValidator(), failures);

        return failures.Distinct(StringComparer.Ordinal).ToArray();
    }

    private static TOptions Bind<TOptions>(
        IConfiguration configuration,
        string sectionName,
        ICollection<string> failures)
        where TOptions : new()
    {
        try
        {
            return configuration.GetSection(sectionName).Get<TOptions>() ?? new TOptions();
        }
        catch (InvalidOperationException)
        {
            failures.Add($"{sectionName}: contains a value with an invalid format.");
            return new TOptions();
        }
    }

    private static void Validate<TOptions>(
        TOptions options,
        IValidator<TOptions> validator,
        ICollection<string> failures)
    {
        foreach (var error in validator.Validate(options).Errors)
        {
            failures.Add(string.IsNullOrWhiteSpace(error.PropertyName)
                ? error.ErrorMessage
                : $"{error.PropertyName}: {error.ErrorMessage}");
        }
    }
}
