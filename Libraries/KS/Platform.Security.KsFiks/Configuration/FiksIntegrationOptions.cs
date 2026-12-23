namespace Platform.Security.KsFiks.Configuration;

public sealed class FiksIntegrationOptions
{
    public const string SectionName = "FiksIntegration";

    public string IntegrationId { get; set; } = string.Empty;

    public string IntegrationPassword { get; set; } = string.Empty;
}
