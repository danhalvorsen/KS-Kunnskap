namespace KS_Kunnskap.Configuration;

public sealed class KsEnvironmentOptions
{
    public const string SectionName = "KsEnvironment";

    public Uri? Api { get; set; }

    public Uri? FiksForvaltning { get; set; }

    public Uri? Maskinporten { get; set; }
}
