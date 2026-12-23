namespace Platform.Security.Maskinporten.Configuration;

public sealed class MaskinportenOptions
{
    public const string SectionName = "Maskinporten";

    public bool UseStaticToken { get; set; }

    public bool IsProduction { get; set; }

    public string Issuer { get; set; } = string.Empty;

    public string CertificatePath { get; set; } = string.Empty;

    public string CertificatePassword { get; set; } = string.Empty;

    public string? StaticAccessToken { get; set; }
}
