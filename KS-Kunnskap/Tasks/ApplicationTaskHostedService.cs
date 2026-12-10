using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using Platform.DataHub;

namespace KS_Kunnskap.Tasks;

internal sealed class ApplicationTaskHostedService(
    IServiceScopeFactory scopeFactory,
    IHostApplicationLifetime lifetime,
    ILogger<ApplicationTaskHostedService> logger) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        try
        {
            await using var scope = scopeFactory.CreateAsyncScope();
            var tasks = scope.ServiceProvider.GetServices<IApplicationTask>();

            foreach (var task in tasks)
            {
                var exitCode = await task.ExecuteAsync(stoppingToken);
                if (exitCode != 0)
                {
                    Environment.ExitCode = exitCode;
                    return;
                }
            }

            Environment.ExitCode = 0;
        }
        catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
        {
            Environment.ExitCode = 130;
        }
        catch (DataHubIntegrityException exception)
        {
            Environment.ExitCode = 3;
            logger.LogError(exception, "Organization validation failed.");
        }
        catch (Exception exception)
        {
            Environment.ExitCode = 1;
            logger.LogError(exception, "Application execution failed.");
        }
        finally
        {
            lifetime.StopApplication();
        }
    }
}
