namespace MaskinPortalen.Tests.Composition;

internal static class TestKsData
{
    public const string EnvironmentTest = "Test";
    public const string JsonMediaType = "application/json";
    public const string EmptyDepartments = "{\"avdelinger\":[]}";
    public const string DepartmentProperty = "avdelinger";
    public const string Token = "test-token";
    public const string IntegrationId = "test-integration";
    public const string IntegrationPassword = "test-password";
    public const string BearerToken = "Bearer " + Token;
    public const string FullSyncPath = "/kskunnskap-synkronisering/api/v1/organisasjon/00000000-0000-0000-0000-000000000001/avdelinger/full-synk";
    public const string OrganizationId = "00000000-0000-0000-0000-000000000001";
    public const string SyntheticId = "synthetic-id";
    public const string FullSyncRoute = "full-synk";
    public const string AddRoute = "legg-til-nye-avdelinger";
    public const string UpdateRoute = "endre-avdelinger";
    public const string DeleteRoute = "slett-avdelinger";
    public const string DeletedDepartments = "{\"avdelinger\":[\"synthetic-id\"]}";
    public const string DepartmentsPath = "/kskunnskap-synkronisering/api/v1/organisasjon/";
}
