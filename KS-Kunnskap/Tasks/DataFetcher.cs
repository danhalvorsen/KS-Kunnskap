using Microsoft.Extensions.Logging;
using Platform.Organization.Domain;

namespace KS_Kunnskap.Tasks;

internal sealed class DataFetcher(
    IOrganizationReader organizationReader,
    ILogger<DataFetcher> logger) : IApplicationTask
{
    public async Task<int> ExecuteAsync(CancellationToken cancellationToken)
    {
        logger.LogInformation("Fetching organization data from DataHub.");

        var organization = await organizationReader.ReadAsync(cancellationToken);

        logger.LogInformation(
            "Fetched organization data with {RootDepartmentCount} root departments.",
            organization.Departments.Length);

        return 0;
    }
}
