using Microsoft.Extensions.Hosting;

namespace MaskinPortalen.Tests.Composition;

internal sealed class ServiceProbe<TService>(TService service, Func<TService, Task> inspect) : IHostedService
    where TService : class
{
    public Task StartAsync(CancellationToken cancellationToken) => inspect(service);

    public Task StopAsync(CancellationToken cancellationToken) => System.Threading.Tasks.Task.CompletedTask;
}
