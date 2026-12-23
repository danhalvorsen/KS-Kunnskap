using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Platform.Configuration.Options;
using Platform.Security.KsFiks.Authentication;
using Platform.Security.KsFiks.Authorization;
using Platform.Security.KsFiks.Configuration;

namespace Platform.Security.KsFiks.Composition;

public static class ServiceCollectionExtensions
{
    public static IServiceCollection AddKsFiks(this IServiceCollection services, IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(services);
        ArgumentNullException.ThrowIfNull(configuration);
        services.AddValidatedOptions<FiksIntegrationOptions, FiksIntegrationOptionsValidator>(
            configuration.GetFiksIntegrationSection());
        services.TryAddSingleton<IFiksIntegrationCredentialsProvider, FiksIntegrationCredentialsProvider>();
        services.TryAddTransient<KsFiksAuthenticationHandler>();
        return services;
    }

    public static IHttpClientBuilder AddKsFiksAuthentication(this IHttpClientBuilder builder)
    {
        ArgumentNullException.ThrowIfNull(builder);
        return builder.AddHttpMessageHandler<KsFiksAuthenticationHandler>();
    }
}
