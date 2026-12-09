using Libraries.OpenAPI;
using MaskinPortalen.Authorization;
using Libraries.Options;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;

namespace MaskinPortalen.Authentication;

public static class ServiceCollectionExtensions
{
    public static IServiceCollection AddMaskinportenServices(
        this IServiceCollection services,
        IConfiguration configuration,
        Uri maskinportenEndpoint)
    {
        ArgumentNullException.ThrowIfNull(maskinportenEndpoint);

        if (KsServiceEnvironment.ForMaskinporten(maskinportenEndpoint) is null)
        {
            throw new ArgumentException("Unsupported Maskinporten environment endpoint.", nameof(maskinportenEndpoint));
        }

        services.AddSingleton<IMaskinportenEnvironment>(new FixedMaskinportenEnvironment(maskinportenEndpoint));
        return services.AddMaskinportenServices(configuration);
    }

    public static IServiceCollection AddMaskinportenServices(
        this IServiceCollection services,
        IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(services);
        ArgumentNullException.ThrowIfNull(configuration);

        services.AddOptions<MaskinportenOptions>()
            .Bind(configuration.GetSection(MaskinportenOptions.SectionName))
            .ValidateOnStart();
        services.AddSingleton<IConfigureOptions<MaskinportenOptions>, MaskinportenEnvironmentConfiguration>();
        services.AddFluentOptionsValidation<MaskinportenOptions, MaskinportenOptionsValidator>();

        services.AddOptions<FiksIntegrationOptions>()
            .Bind(configuration.GetSection(FiksIntegrationOptions.SectionName))
            .ValidateOnStart();
        services.AddFluentOptionsValidation<FiksIntegrationOptions, FiksIntegrationOptionsValidator>();

        services.AddSingleton<IKsKunnskapAccessTokenProvider, AutenticaionService>();
        services.AddSingleton<IKsKunnskapIntegrationCredentialsProvider, AutorizationService>();

        return services;
    }

    private sealed record FixedMaskinportenEnvironment(Uri Endpoint) : IMaskinportenEnvironment;
}
