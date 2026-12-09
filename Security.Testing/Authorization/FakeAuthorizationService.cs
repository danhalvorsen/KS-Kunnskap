using Microsoft.AspNetCore.Authorization;
using System.Security.Claims;

namespace Security.Testing.Authorization;

public sealed class FakeAuthorizationService : IAuthorizationService
{
    public bool IsAuthorized { get; private set; } = true;

    public int AuthorizeCallCount { get; private set; }

    public ClaimsPrincipal? LastUser { get; private set; }

    public object? LastResource { get; private set; }

    public IReadOnlyList<IAuthorizationRequirement> LastRequirements { get; private set; } = [];

    public string? LastPolicyName { get; private set; }

    public FakeAuthorizationService Allow()
    {
        IsAuthorized = true;
        return this;
    }

    public FakeAuthorizationService Deny()
    {
        IsAuthorized = false;
        return this;
    }

    public FakeAuthorizationService SetAuthorized(bool isAuthorized)
    {
        IsAuthorized = isAuthorized;
        return this;
    }

    public Task<AuthorizationResult> AuthorizeAsync(
        ClaimsPrincipal user,
        object? resource,
        IEnumerable<IAuthorizationRequirement> requirements)
    {
        ArgumentNullException.ThrowIfNull(user);
        ArgumentNullException.ThrowIfNull(requirements);

        RecordCall(user, resource);
        LastRequirements = requirements.ToArray();
        LastPolicyName = null;

        return Task.FromResult(CreateResult());
    }

    public Task<AuthorizationResult> AuthorizeAsync(
        ClaimsPrincipal user,
        object? resource,
        string policyName)
    {
        ArgumentNullException.ThrowIfNull(user);
        ArgumentException.ThrowIfNullOrWhiteSpace(policyName);

        RecordCall(user, resource);
        LastRequirements = [];
        LastPolicyName = policyName;

        return Task.FromResult(CreateResult());
    }

    private AuthorizationResult CreateResult()
    {
        return IsAuthorized
            ? AuthorizationResult.Success()
            : AuthorizationResult.Failed();
    }

    private void RecordCall(ClaimsPrincipal user, object? resource)
    {
        AuthorizeCallCount++;
        LastUser = user;
        LastResource = resource;
    }
}
