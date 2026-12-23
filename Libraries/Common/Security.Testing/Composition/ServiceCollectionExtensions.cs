using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authorization;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Security.Testing.Authentication;
using Security.Testing.Authorization;

namespace Security.Testing.Composition;

public static class ServiceCollectionExtensions
{
    public static IServiceCollection AddFakeSecurity(
        this IServiceCollection services,
        Action<FakeAuthenticationService>? configureAuthentication = null,
        Action<FakeAuthorizationService>? configureAuthorization = null)
    {
        ArgumentNullException.ThrowIfNull(services);

        services.AddAuthentication();
        services.AddAuthorization();

        services.RemoveAll<IAuthenticationService>();
        services.RemoveAll<IAuthorizationService>();

        services.AddScoped(_ =>
        {
            var service = new FakeAuthenticationService();
            configureAuthentication?.Invoke(service);
            return service;
        });

        services.AddScoped(_ =>
        {
            var service = new FakeAuthorizationService();
            configureAuthorization?.Invoke(service);
            return service;
        });

        services.AddScoped<IAuthenticationService>(serviceProvider =>
            serviceProvider.GetRequiredService<FakeAuthenticationService>());
        services.AddScoped<IAuthorizationService>(serviceProvider =>
            serviceProvider.GetRequiredService<FakeAuthorizationService>());

        return services;
    }
}
