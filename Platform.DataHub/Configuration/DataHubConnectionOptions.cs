namespace Platform.DataHub;

internal sealed class DataHubConnectionOptions
{
    public const string ConnectionStringName = "DataHub";

    public string ConnectionString { get; set; } = string.Empty;
}
