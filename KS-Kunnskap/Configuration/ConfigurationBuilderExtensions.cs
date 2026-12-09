using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Hosting;

namespace KS_Kunnskap.Configuration;

public static class ConfigurationBuilderExtensions
{
    private const string DotnetEnvironmentVariable = "DOTNET_ENVIRONMENT";
    private const string EnvironmentVariablePrefix = "KS_KUNNSKAP_";
    private const string LocalSettingsFile = "appsettings.Local.json";

    public static IConfigurationBuilder AddKsKunnskapConfiguration(
        this IConfigurationBuilder builder,
        string? environmentName = null)
    {
        ArgumentNullException.ThrowIfNull(builder);

        environmentName ??= Environment.GetEnvironmentVariable(DotnetEnvironmentVariable)
            ?? Environments.Production;

        return builder
            .SetBasePath(AppContext.BaseDirectory)
            .AddJsonFile("appsettings.json", optional: false, reloadOnChange: false)
            .AddJsonFile(
                $"appsettings.{environmentName}.json",
                optional: false,
                reloadOnChange: false)
            .AddJsonFile(LocalSettingsFile, optional: true, reloadOnChange: false)
            .AddEnvironmentVariables(EnvironmentVariablePrefix);
    }
}
