using Libraries.OpenAPI.Generated.Models;
using Microsoft.Extensions.Logging;

namespace KS_Kunnskap.Tasks;

internal sealed class StructureSyncApplicationTask(
    ITask<SynkAvdelingerRespons?> task,
    ILogger<StructureSyncApplicationTask> logger) : IApplicationTask
{
    public async Task<int> ExecuteAsync(CancellationToken cancellationToken)
    {
        var result = await task.RunAsync(cancellationToken);
        if (result is null)
        {
            logger.LogError("KS department synchronization returned no response.");
            return 1;
        }

        logger.LogInformation(
            "KS department synchronization accepted {Count} departments.",
            result.AntallAkseptert);
        return 0;
    }
}
