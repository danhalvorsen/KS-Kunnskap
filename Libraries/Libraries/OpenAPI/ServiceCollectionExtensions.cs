using Libraries.OpenAPI.Generated;
using Libraries.Options;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Http;
using Microsoft.Extensions.Options;

namespace Libraries.OpenAPI;

public static class ServiceCollectionExtensions
{
    internal const string HttpClientName = KsApiClientNames.Default;

    public static IServiceCollection AddKsKunnskapApiClient(
        this IServiceCollection services,
        IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(services);
        ArgumentNullException.ThrowIfNull(configuration);

        return services.AddKsKunnskapApiClient(
            configuration.GetSection(KsKunnskapApiOptions.SectionName));
    }

    public static IServiceCollection AddKsKunnskapApiClient(
        this IServiceCollection services,
        IConfigurationSection configurationSection)
    {
        ArgumentNullException.ThrowIfNull(services);
        ArgumentNullException.ThrowIfNull(configurationSection);

        services
            .AddOptions<KsKunnskapApiOptions>()
            .Bind(configurationSection)
            .ValidateOnStart();
        services.AddFluentOptionsValidation<KsKunnskapApiOptions, KsKunnskapApiOptionsValidator>();

        services.AddTransient<KsKunnskapAuthenticationHandler>();
        services.AddSingleton<IConfigureOptions<HttpClientFactoryOptions>, KsKunnskapHttpClientConfiguration>();

        services
            .AddHttpClient(HttpClientName)
            .AddHttpMessageHandler<KsKunnskapAuthenticationHandler>();

        services.AddTransient<KsKunnskapApiClient, ConfiguredKsKunnskapApiClient>();

        return services;
    }
}
