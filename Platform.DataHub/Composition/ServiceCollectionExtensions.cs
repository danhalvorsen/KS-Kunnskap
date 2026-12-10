using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Platform.Configuration.Options;
using Platform.Organization.Domain;

namespace Platform.DataHub;

public static class ServiceCollectionExtensions
{
    public static IServiceCollection AddDataHub(
        this IServiceCollection services,
        IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(services);
        ArgumentNullException.ThrowIfNull(configuration);

        var connectionString = configuration.GetConnectionString(
            DataHubConnectionOptions.ConnectionStringName) ?? string.Empty;

        services
            .AddOptions<DataHubConnectionOptions>()
            .Configure(options => options.ConnectionString = connectionString)
            .ValidateOnStart();
        services.AddFluentOptionsValidation<
            DataHubConnectionOptions,
            DataHubConnectionOptionsValidator>();

        services.AddDbContext<DataHubDbContext>(builder =>
        {
            builder.UseSqlServer(connectionString);
            builder.UseQueryTrackingBehavior(QueryTrackingBehavior.NoTracking);
        });

        return services;
    }

    public static IServiceCollection AddDataHubOrganizationReader(
        this IServiceCollection services,
        IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(services);
        ArgumentNullException.ThrowIfNull(configuration);

        services.AddValidatedOptions<
            DataHubOrganizationOptions,
            DataHubOrganizationOptionsValidator>(
            configuration.GetSection(DataHubOrganizationOptions.SectionName));

        services.TryAddSingleton<TimeProvider>(TimeProvider.System);
        services.TryAddScoped<IDataHubMembershipMapper, DataHubMembershipMapper>();
        services.TryAddScoped<IOrganizationReader, SqlOrganizationReader>();

        return services;
    }
}
