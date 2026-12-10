using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Microsoft.Extensions.Options;
using Platform.Configuration.Options;
using Platform.Security.Maskinporten.Abstractions;

namespace Platform.Security.Maskinporten;

public static class ServiceCollectionExtensions
{
    public static IServiceCollection AddMaskinporten(this IServiceCollection services, IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(services);
        ArgumentNullException.ThrowIfNull(configuration);
        services.AddValidatedOptions<MaskinportenOptions, MaskinportenOptionsValidator>(
            configuration.GetSection(MaskinportenOptions.SectionName));
        services.TryAddEnumerable(ServiceDescriptor.Singleton<IConfigureOptions<MaskinportenOptions>, MaskinportenEnvironmentConfiguration>());
        services.TryAddSingleton<TimeProvider>(TimeProvider.System);
        services.TryAddSingleton<IMaskinportenTokenProvider, MaskinportenTokenProvider>();
        return services;
    }
}
