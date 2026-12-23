using Libraries.OpenAPI.Generated;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Http;
using Microsoft.Extensions.Http.Resilience;
using Microsoft.Extensions.Options;
using Platform.Configuration.Options;
using Platform.Integrations.KsKunnskap.OpenAPI;
using Platform.Security.KsFiks.Composition;

namespace Platform.Integrations.KsKunnskap.Composition;

public static class ServiceCollectionExtensions
{
    internal const string HttpClientName = KsApiClientNames.Default;

    public static IServiceCollection AddKsKunnskapApiClient(this IServiceCollection services, IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(services);
        ArgumentNullException.ThrowIfNull(configuration);
        services.AddValidatedOptions<KsKunnskapApiOptions, KsKunnskapApiOptionsValidator>(
            configuration.GetSection(KsKunnskapApiOptions.SectionName));
        services.AddSingleton<IConfigureOptions<HttpClientFactoryOptions>, KsKunnskapHttpClientConfiguration>();
        services.AddHttpClient(HttpClientName, client => client.Timeout = Timeout.InfiniteTimeSpan)
            .ConfigurePrimaryHttpMessageHandler(() => new SocketsHttpHandler
            {
                AllowAutoRedirect = false,
                UseCookies = false,
                PooledConnectionLifetime = TimeSpan.FromMinutes(5)
            })
            .RedactLoggedHeaders(_ => true)
            .AddKsFiksAuthentication()
            .AddStandardResilienceHandler(options =>
            {
                options.Retry.DisableFor(HttpMethod.Post, HttpMethod.Put, HttpMethod.Patch,
                    HttpMethod.Delete, HttpMethod.Connect, HttpMethod.Head, HttpMethod.Options, HttpMethod.Trace);
                options.Retry.MaxRetryAttempts = 2;
                options.Retry.UseJitter = true;
            });
        services.AddTransient<KsKunnskapApiClient, ConfiguredKsKunnskapApiClient>();
        return services;
    }
}
