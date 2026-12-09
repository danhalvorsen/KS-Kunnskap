using Libraries.OpenAPI.Generated.Models;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

namespace KS_Kunnskap.Tasks;

public sealed class StructureSyncHostedService(
    ITask<SynkAvdelingerRespons?> task,
    IHostApplicationLifetime lifetime,
    ILogger<StructureSyncHostedService> logger) : IHostedService
{
    private Task? _execution;

    public Task StartAsync(CancellationToken cancellationToken)
    {
        _execution = Task.Run(ExecuteAsync, cancellationToken);
        return Task.CompletedTask;
    }

    public async Task StopAsync(CancellationToken cancellationToken)
    {
        if (_execution is not null)
        {
            await _execution.WaitAsync(cancellationToken);
        }
    }

    private async Task ExecuteAsync()
    {
        try
        {
            var result = await task.RunAsync(lifetime.ApplicationStopping);
            Environment.ExitCode = result is null ? 1 : 0;
            if (result is null)
            {
                logger.LogError("KS department synchronization returned no response.");
            }
            else
            {
                logger.LogInformation("KS department synchronization accepted {Count} departments.", result.AntallAkseptert);
            }
        }
        catch (OperationCanceledException) when (lifetime.ApplicationStopping.IsCancellationRequested)
        {
            Environment.ExitCode = 130;
        }
        catch (Exception exception)
        {
            Environment.ExitCode = 1;
            logger.LogError(exception, "KS department synchronization failed.");
        }
        finally
        {
            lifetime.StopApplication();
        }
    }
}
