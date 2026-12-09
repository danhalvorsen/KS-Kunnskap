namespace Libraries.OpenAPI;

public sealed record KsServiceEnvironment(Uri Maskinporten, Uri Api, Uri FiksForvaltning)
{
    public static KsServiceEnvironment Test { get; } = new(
        new Uri("https://test.maskinporten.no/"),
        new Uri("https://api.fiks.test.ks.no/"),
        new Uri("https://forvaltning.fiks.test.ks.no/"));

    public static KsServiceEnvironment Production { get; } = new(
        new Uri("https://maskinporten.no/"),
        new Uri("https://api.fiks.ks.no/"),
        new Uri("https://forvaltning.fiks.ks.no/"));

    public static KsServiceEnvironment? ForMaskinporten(Uri endpoint)
    {
        return endpoint == Test.Maskinporten ? Test
            : endpoint == Production.Maskinporten ? Production
            : null;
    }
}
