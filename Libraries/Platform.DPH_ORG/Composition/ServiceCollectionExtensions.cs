using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;
using Platform.Configuration.Options;
using Platform.DPH_ORG.Configuration;
using Platform.DPH_ORG.Persistence;

namespace Platform.DPH_ORG.Composition;

public static class ServiceCollectionExtensions
{
    public static IServiceCollection AddDphOrgDbContext(
        this IServiceCollection services,
        IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(services);
        ArgumentNullException.ThrowIfNull(configuration);

        services.AddValidatedOptions<DphOrgOptions, DphOrgOptionsValidator>(
            configuration.GetDphOrgSection());

        services.AddDbContext<DphOrgDbContext>((serviceProvider, builder) =>
        {
            var options = serviceProvider.GetRequiredService<IOptions<DphOrgOptions>>().Value;
            builder.UseSqlServer(
                options.ConnectionString,
                sqlOptions => sqlOptions.UseQuerySplittingBehavior(QuerySplittingBehavior.SplitQuery));
            builder.UseQueryTrackingBehavior(QueryTrackingBehavior.NoTracking);
        });

        return services;
    }
}
