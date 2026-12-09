using KS_Kunnskap.Configuration;
using KS_Kunnskap.Tasks;
using Libraries.OpenAPI;
using Libraries.OpenAPI.Generated.Models;
using Libraries.Options;
using MaskinPortalen.Authentication;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;

namespace KS_Kunnskap.Composition;

public static class ServiceCollectionExtensions
{
    public static IServiceCollection AddKsKunnskapServices(
        this IServiceCollection services,
        IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(services);
        ArgumentNullException.ThrowIfNull(configuration);

        services
            .AddOptions<KsEnvironmentOptions>()
            .Bind(configuration.GetSection(KsEnvironmentOptions.SectionName))
            .ValidateOnStart();
        services.AddFluentOptionsValidation<KsEnvironmentOptions, KsEnvironmentOptionsValidator>();

        services
            .AddOptions<StructureSyncOptions>()
            .Bind(configuration.GetSection(StructureSyncOptions.SectionName))
            .ValidateOnStart();
        services.AddFluentOptionsValidation<StructureSyncOptions, StructureSyncOptionsValidator>();

        services.AddSingleton<IMaskinportenEnvironment, KsMaskinportenEnvironment>();
        services.AddMaskinportenServices(configuration);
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

        services.AddHostedService<StructureSyncHostedService>();
        return services;
    }
}
