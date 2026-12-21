namespace Platform.DPH_ORG.Configuration;

public sealed class DphOrgOptions
{
    public const string SectionName = "DphOrg";

    public string ConnectionString { get; set; } = string.Empty;
}
