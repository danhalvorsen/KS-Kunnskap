using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Http;
using System.Security.Claims;

namespace Security.Testing.Authentication;

public sealed class FakeAuthenticationService : IAuthenticationService
{
    public const string DefaultScheme = "Fake";

    private ClaimsPrincipal _principal;

    public FakeAuthenticationService()
    {
        _principal = CreatePrincipal([]);
    }

    public ClaimsPrincipal Principal => _principal;

    public int AuthenticateCallCount { get; private set; }

    public int ChallengeCallCount { get; private set; }

    public int ForbidCallCount { get; private set; }

    public int SignInCallCount { get; private set; }

    public int SignOutCallCount { get; private set; }

    public string? LastScheme { get; private set; }

    public AuthenticationProperties? LastProperties { get; private set; }

    public FakeAuthenticationService AddClaim(Claim claim)
    {
        ArgumentNullException.ThrowIfNull(claim);

        GetIdentity().AddClaim(claim);
        return this;
    }

    public FakeAuthenticationService AddClaim(string type, string value)
    {
        return AddClaim(new Claim(type, value));
    }

    public FakeAuthenticationService AddClaims(IEnumerable<Claim> claims)
    {
        ArgumentNullException.ThrowIfNull(claims);

        GetIdentity().AddClaims(claims);
        return this;
    }

    public FakeAuthenticationService SetClaims(IEnumerable<Claim> claims)
    {
        ArgumentNullException.ThrowIfNull(claims);

        _principal = CreatePrincipal(claims);
        return this;
    }

    public FakeAuthenticationService ClearClaims()
    {
        _principal = CreatePrincipal([]);
        return this;
    }

    public Task<AuthenticateResult> AuthenticateAsync(HttpContext context, string? scheme)
    {
        ArgumentNullException.ThrowIfNull(context);

        AuthenticateCallCount++;
        LastScheme = scheme;
        context.User = _principal;

        var ticket = new AuthenticationTicket(
            _principal,
            new AuthenticationProperties(),
            scheme ?? DefaultScheme);

        return Task.FromResult(AuthenticateResult.Success(ticket));
    }

    public Task ChallengeAsync(
        HttpContext context,
        string? scheme,
        AuthenticationProperties? properties)
    {
        ArgumentNullException.ThrowIfNull(context);

        ChallengeCallCount++;
        RecordCall(scheme, properties);
        context.Response.StatusCode = StatusCodes.Status401Unauthorized;
        return Task.CompletedTask;
    }

    public Task ForbidAsync(
        HttpContext context,
        string? scheme,
        AuthenticationProperties? properties)
    {
        ArgumentNullException.ThrowIfNull(context);

        ForbidCallCount++;
        RecordCall(scheme, properties);
        context.Response.StatusCode = StatusCodes.Status403Forbidden;
        return Task.CompletedTask;
    }

    public Task SignInAsync(
        HttpContext context,
        string? scheme,
        ClaimsPrincipal principal,
        AuthenticationProperties? properties)
    {
        ArgumentNullException.ThrowIfNull(context);
        ArgumentNullException.ThrowIfNull(principal);

        SignInCallCount++;
        RecordCall(scheme, properties);
        _principal = principal;
        context.User = principal;
        return Task.CompletedTask;
    }

    public Task SignOutAsync(
        HttpContext context,
        string? scheme,
        AuthenticationProperties? properties)
    {
        ArgumentNullException.ThrowIfNull(context);

        SignOutCallCount++;
        RecordCall(scheme, properties);
        _principal = new ClaimsPrincipal(new ClaimsIdentity());
        context.User = _principal;
        return Task.CompletedTask;
    }

    private static ClaimsPrincipal CreatePrincipal(IEnumerable<Claim> claims)
    {
        var identity = new ClaimsIdentity(
            claims,
            DefaultScheme,
            ClaimTypes.Name,
            ClaimTypes.Role);

        return new ClaimsPrincipal(identity);
    }

    private ClaimsIdentity GetIdentity()
    {
        return (ClaimsIdentity)_principal.Identity!;
    }

    private void RecordCall(string? scheme, AuthenticationProperties? properties)
    {
        LastScheme = scheme;
        LastProperties = properties;
    }
}
