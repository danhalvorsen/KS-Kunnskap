using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Options;
using Platform.DPH_ORG.Composition;

namespace Platform.DPH_ORG.Tests.Composition;

internal static class DphOrgTestHost
{
    public static IConfiguration BuildLocalConfiguration()
    {
        return new ConfigurationBuilder()
            .SetBasePath(AppContext.BaseDirectory)
            .AddJsonFile("appsettings.json", optional: false, reloadOnChange: false)
            .AddJsonFile("appsettings.Development.json", optional: true, reloadOnChange: false)
            .AddJsonFile("appsettings.Local.json", optional: true, reloadOnChange: false)
            .AddEnvironmentVariables("KS_KUNNSKAP_")
            .Build();
    }

    public static async Task RunWithServiceAsync<TService>(
        IConfiguration configuration,
        Func<TService, CancellationToken, Task> inspect)
        where TService : class
    {
        using var host = new HostBuilder()
            .ConfigureServices(services =>
            {
                services.AddDphOrgDbContext(configuration);
                services.AddSingleton(inspect);
                services.AddHostedService<ScopedServiceProbe<TService>>();
            })
            .Build();

        await host.StartAsync();
        await host.StopAsync();
    }

    public static async Task InspectOptionsAsync<TOptions>(
        IConfiguration configuration,
        Action<TOptions> inspect)
        where TOptions : class
    {
        using var host = new HostBuilder()
            .ConfigureServices(services =>
            {
                services.AddDphOrgDbContext(configuration);
                services.AddSingleton(inspect);
                services.AddHostedService<OptionsProbe<TOptions>>();
            })
            .Build();

        await host.StartAsync();
        await host.StopAsync();
    }

    private sealed class ScopedServiceProbe<TService>(
        IServiceScopeFactory scopeFactory,
        Func<TService, CancellationToken, Task> inspect) : IHostedService
        where TService : class
    {
        public async Task StartAsync(CancellationToken cancellationToken)
        {
            await using var scope = scopeFactory.CreateAsyncScope();
            var service = scope.ServiceProvider.GetRequiredService<TService>();
            await inspect(service, cancellationToken);
        }

        public Task StopAsync(CancellationToken cancellationToken) => Task.CompletedTask;
    }

    private sealed class OptionsProbe<TOptions>(
        IOptions<TOptions> options,
        Action<TOptions> inspect) : IHostedService
        where TOptions : class
    {
        public Task StartAsync(CancellationToken cancellationToken)
        {
            inspect(options.Value);
            return Task.CompletedTask;
        }

        public Task StopAsync(CancellationToken cancellationToken) => Task.CompletedTask;
    }
}
