namespace Platform.Security.Maskinporten.Abstractions;

public static class MaskinportenEndpoints
{
    public static Uri Test { get; } = new("https://test.maskinporten.no/");
    public static Uri Production { get; } = new("https://maskinporten.no/");
}
