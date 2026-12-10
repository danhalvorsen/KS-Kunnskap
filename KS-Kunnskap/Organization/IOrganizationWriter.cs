using Platform.Organization.Domain;

namespace KS_Kunnskap.Organization;

internal interface IOrganizationWriter
{
    void Write(Platform.Organization.Domain.Organization organization);
}
