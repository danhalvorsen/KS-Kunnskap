using KS_Kunnskap.Composition;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;

namespace MaskinPortalen.Tests.Composition;

internal static class TestHost
{
    public static async Task StartApplicationAsync(IConfiguration configuration)
    {
        using var host = new HostBuilder()
            .ConfigureServices(services => services.AddKsKunnskapServices(configuration))
            .Build();
        await host.StartAsync();
        await host.StopAsync();
    }

    public static async Task RunAsync<TService>(
        Action<IServiceCollection> register,
        Func<TService, Task> inspect)
        where TService : class
    {
        using var host = new HostBuilder()
            .ConfigureServices(services =>
            {
                register(services);
                services.AddSingleton(inspect);
                services.AddHostedService<ServiceProbe<TService>>();
            })
            .Build();
        await host.StartAsync();
        await host.StopAsync();
    }

    public static async Task InspectOptionsAsync<TOptions>(
        IConfiguration configuration,
        Action<IServiceCollection> register,
        Action<TOptions> inspect)
        where TOptions : class
    {
        using var host = new HostBuilder()
            .ConfigureServices(services =>
            {
                register(services);
                services.AddSingleton(inspect);
                services.AddHostedService<OptionsProbe<TOptions>>();
            })
            .Build();
        await host.StartAsync();
        await host.StopAsync();
    }
}
