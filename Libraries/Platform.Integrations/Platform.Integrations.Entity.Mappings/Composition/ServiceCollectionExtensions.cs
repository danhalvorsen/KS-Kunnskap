using FluentValidation;
using Microsoft.Extensions.DependencyInjection;
using KS_DomainModel.DphOrg;
using Platform.Integrations.Entity.Mappings.Validators;

namespace Platform.Integrations.Entity.Mappings.Composition;

public static class ServiceCollectionExtensions
{
    public static IServiceCollection AddEntityMappings(this IServiceCollection services)
    {
        ArgumentNullException.ThrowIfNull(services);

        services.AddScoped<IValidator<Department>, DepartmentValidator>();
        services.AddScoped<IValidator<DepartmentRoleAssignment>, DepartmentRoleAssignmentValidator>();
        services.AddScoped<IEntityMapper, EntityMapper>();

        return services;
    }
}
