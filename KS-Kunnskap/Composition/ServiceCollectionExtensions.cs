using Platform.Security.KsFiks;
using Platform.Security.Maskinporten.Ks;
using Platform.Security.Maskinporten.Abstractions;
using KS_Kunnskap.Configuration;
using KS_Kunnskap.Organization;
using KS_Kunnskap.Tasks;
using Platform.Integrations.KsKunnskap;
using Libraries.OpenAPI.Generated.Models;
using Platform.Configuration.Options;
using Platform.Security.Maskinporten;
using Platform.DataHub;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Microsoft.Extensions.Options;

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
        //services.AddKsKunnskapServices(configuration);
        //services.AddKsKunnskapTaskRunner();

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

        services.TryAddSingleton<IOrganizationWriter, ConsoleOrganizationWriter>();
        services.TryAddEnumerable(
            ServiceDescriptor.Scoped<IApplicationTask, OrganizationReadTask>());
        services.TryAddEnumerable(
            ServiceDescriptor.Scoped<IApplicationTask, StructureSyncApplicationTask>());
        services.AddHostedService<ApplicationTaskHostedService>();
        return services;
    }
}
