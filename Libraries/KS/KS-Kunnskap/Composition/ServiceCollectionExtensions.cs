using KS_Kunnskap.Configuration;
using KS_Kunnskap.Tasks;
using Libraries.OpenAPI.Generated.Models;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Microsoft.Extensions.Options;
using Platform.Configuration.Options;
using Platform.DPH_ORG.Composition;
using Platform.Integrations.KsKunnskap.Composition;
using Platform.Integrations.KsKunnskap.OpenAPI;
using Platform.Security.KsFiks.Composition;
using Platform.Security.Maskinporten.Abstractions;
using Platform.Security.Maskinporten.Composition;
using Platform.Security.Maskinporten.Ks.Composition;

namespace KS_Kunnskap.Composition;

public static class ServiceCollectionExtensions
{
    public static IServiceCollection AddKsKunnskapApplication(
        this IServiceCollection services,
        IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(services);
        ArgumentNullException.ThrowIfNull(configuration);

        services.AddDataHub(configuration);
        services.AddDataHubOrganizationReader(configuration);
        services.AddDphOrgDbContext(configuration);
        //services.AddKsKunnskapServices(configuration);
        services.AddKsKunnskapTaskRunner();

        return services;
    }

    public static IServiceCollection AddKsKunnskapServices(
        this IServiceCollection services,
        IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(services);
        ArgumentNullException.ThrowIfNull(configuration);

        services.AddValidatedOptions<KsEnvironmentOptions, KsEnvironmentOptionsValidator>(
            configuration.GetSection(KsEnvironmentOptions.SectionName));

        services.AddValidatedOptions<StructureSyncOptions, StructureSyncOptionsValidator>(
            configuration.GetSection(StructureSyncOptions.SectionName));

        services.AddSingleton<IMaskinportenEnvironment, KsMaskinportenEnvironment>();
        services.AddMaskinporten(configuration);
        services.AddKsMaskinportenAdapter();
        services.AddKsFiks(configuration);
        services.AddKsKunnskapApiClient(configuration);
        services
            .AddOptions<KsKunnskapApiOptions>()
            .Configure<IOptions<KsEnvironmentOptions>>((apiOptions, environmentOptions) =>
            {
                apiOptions.BaseUrl = environmentOptions.Value.Api!.AbsoluteUri;
            });

        services.AddTransient<ITask<SynkAvdelingerRespons?>, StructureSyncTask>();

        return services;
    }

    public static IServiceCollection AddKsKunnskapTaskRunner(this IServiceCollection services)
    {
        ArgumentNullException.ThrowIfNull(services);

        services.TryAddEnumerable(
            ServiceDescriptor.Scoped<IApplicationTask, DataFetcher>());
        services.AddHostedService<ApplicationTaskHostedService>();
        return services;
    }
}
