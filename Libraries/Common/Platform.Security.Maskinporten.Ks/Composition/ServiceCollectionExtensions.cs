using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Platform.Security.Maskinporten.Authentication;
using Platform.Security.Maskinporten.Ks.Authentication;

namespace Platform.Security.Maskinporten.Ks.Composition;

internal static class KsMaskinportenHttpClient
{
    public const string Name = "Maskinporten.Ks.Token";
}

public static class ServiceCollectionExtensions
{
    public static IServiceCollection AddKsMaskinportenAdapter(this IServiceCollection services)
    {
        ArgumentNullException.ThrowIfNull(services);
        services.AddHttpClient(KsMaskinportenHttpClient.Name, client => client.Timeout = TimeSpan.FromSeconds(30))
            .ConfigurePrimaryHttpMessageHandler(() => new SocketsHttpHandler
            {
                AllowAutoRedirect = false,
                UseCookies = false,
                PooledConnectionLifetime = TimeSpan.FromMinutes(5)
            })
            .RedactLoggedHeaders(_ => true);
        services.TryAddSingleton<IMaskinportenTokenSource, KsMaskinportenTokenSource>();
        return services;
    }
}
