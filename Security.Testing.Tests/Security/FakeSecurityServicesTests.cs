using Microsoft.AspNetCore.Authentication;
using Security.Testing.Authentication;
using Security.Testing.Authorization;
using Security.Testing.Composition;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http;
using Microsoft.Extensions.DependencyInjection;
using System.Security.Claims;

namespace Security.Testing.Tests.Security;

[TestClass]
public sealed class FakeSecurityServicesTests
{
    [TestMethod]
    public async Task AuthenticateAsyncReturnsConfiguredClaims()
    {
        var service = new FakeAuthenticationService()
            .AddClaim(ClaimTypes.NameIdentifier, "user-123")
            .AddClaims([
                new Claim(ClaimTypes.Name, "Test User"),
                new Claim(ClaimTypes.Role, "Administrator")
            ]);
        var context = new DefaultHttpContext();

        var result = await service.AuthenticateAsync(context, null);

        Assert.IsTrue(result.Succeeded);
        Assert.IsTrue(result.Principal!.Identity!.IsAuthenticated);
        Assert.AreEqual("user-123", result.Principal.FindFirstValue(ClaimTypes.NameIdentifier));
        Assert.IsTrue(result.Principal.IsInRole("Administrator"));
        Assert.AreSame(result.Principal, context.User);
    }

    [TestMethod]
    public async Task ChallengeAndForbidSetExpectedStatusCodes()
    {
        var service = new FakeAuthenticationService();
        var challengeContext = new DefaultHttpContext();
        var forbidContext = new DefaultHttpContext();

        await service.ChallengeAsync(challengeContext, null, null);
        await service.ForbidAsync(forbidContext, null, null);

        Assert.AreEqual(StatusCodes.Status401Unauthorized, challengeContext.Response.StatusCode);
        Assert.AreEqual(StatusCodes.Status403Forbidden, forbidContext.Response.StatusCode);
        Assert.AreEqual(1, service.ChallengeCallCount);
        Assert.AreEqual(1, service.ForbidCallCount);
    }

    [TestMethod]
    public async Task AuthorizationCanBeConfiguredToAllowOrDeny()
    {
        var service = new FakeAuthorizationService();
        var user = new ClaimsPrincipal(new ClaimsIdentity("Test"));
        var resource = new object();

        var allowed = await service.AuthorizeAsync(user, resource, "Read");
        var denied = await service.Deny().AuthorizeAsync(user, resource, [new TestRequirement()]);

        Assert.IsTrue(allowed.Succeeded);
        Assert.IsFalse(denied.Succeeded);
        Assert.AreEqual(2, service.AuthorizeCallCount);
        Assert.AreSame(resource, service.LastResource);
        Assert.HasCount(1, service.LastRequirements);
    }

    [TestMethod]
    public void RegistrationUsesOneFakePerScopeForBothInterfaces()
    {
        var services = new ServiceCollection();
        services.AddFakeSecurity(
            authentication => authentication.AddClaim("scope", "configured"),
            authorization => authorization.Deny());
        using var provider = services.BuildServiceProvider();

        using var firstScope = provider.CreateScope();
        var firstAuthentication = firstScope.ServiceProvider.GetRequiredService<FakeAuthenticationService>();
        var authenticationInterface = firstScope.ServiceProvider.GetRequiredService<IAuthenticationService>();
        var firstAuthorization = firstScope.ServiceProvider.GetRequiredService<FakeAuthorizationService>();
        var authorizationInterface = firstScope.ServiceProvider.GetRequiredService<IAuthorizationService>();

        using var secondScope = provider.CreateScope();
        var secondAuthentication = secondScope.ServiceProvider.GetRequiredService<FakeAuthenticationService>();

        Assert.AreSame(firstAuthentication, authenticationInterface);
        Assert.AreSame(firstAuthorization, authorizationInterface);
        Assert.AreNotSame(firstAuthentication, secondAuthentication);
        Assert.AreEqual("configured", firstAuthentication.Principal.FindFirstValue("scope"));
        Assert.IsFalse(firstAuthorization.IsAuthorized);
    }

    private sealed class TestRequirement : IAuthorizationRequirement;
}
