namespace Platform.Security.KsFiks;

internal interface IFiksIntegrationCredentialsProvider
{
    string IntegrationId { get; }
    string IntegrationPassword { get; }
}
