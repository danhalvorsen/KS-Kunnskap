using KS_Kunnskap.Tasks;
using Platform.Organization.Domain;

namespace KS_Kunnskap.Organization;

internal sealed class OrganizationReadTask(
    IOrganizationReader reader,
    IOrganizationWriter writer) : IApplicationTask
{
    public async Task<int> ExecuteAsync(CancellationToken cancellationToken)
    {
        var organization = await reader.ReadAsync(cancellationToken);
        writer.Write(organization);
        return 0;
    }
}
