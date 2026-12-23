namespace Platform.Security.KsFiks.Authorization;

internal interface IFiksIntegrationCredentialsProvider
{
    string IntegrationId { get; }
    string IntegrationPassword { get; }
}
