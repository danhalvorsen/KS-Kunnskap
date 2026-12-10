namespace Platform.DataHub;

internal sealed class DataHubOrganizationOptions
{
    public const string SectionName = "DataHub";

    public string OrganizationClient { get; set; } = string.Empty;

    public string EmploymentCompany { get; set; } = string.Empty;

    public string UserIdSource { get; set; } = string.Empty;
}
