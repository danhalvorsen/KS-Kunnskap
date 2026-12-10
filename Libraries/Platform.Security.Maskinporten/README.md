# Platform.Security.Maskinporten

## Purpose

`Platform.Security.Maskinporten` provides a reusable, provider-independent authentication service for acquiring and managing access tokens from the Norwegian Maskinporten infrastructure.

The project establishes a common authentication layer that allows applications and integration services to consume Maskinporten access tokens without depending on a specific client library or token acquisition implementation.

It targets .NET 10.

## Architectural responsibilities

- Provide a common Maskinporten token provider.
- Orchestrate token acquisition through an interchangeable token source.
- Support certificate-based and static-token authentication.
- Validate authentication configuration using FluentValidation.
- Perform outbound JWT consistency checks.
- Enforce Maskinporten environment boundaries.
- Support cancellation and deterministic time-based testing.
- Provide explicit dependency injection registration.

## Architecture

```mermaid
flowchart TD
    A[Application / API Client]
    B[IMaskinportenTokenProvider]
    C[MaskinportenTokenProvider]
    D[IMaskinportenTokenSource]
    E[Maskinporten.AntiCorruptionLayer.Against.KS]
    F[External KS Client Library]
    G[Maskinporten]

    A --> B
    C -. Implements .-> B
    C --> D
    E -. Implements .-> D
    E --> F
    F --> G
```

The authentication service depends on internal contracts rather than external client libraries.

Concrete token acquisition implementations are registered through the application's composition root.

## Project structure

```text
Platform.Security.Maskinporten/
├── Authentication/
│   ├── IMaskinportenTokenSource.cs
│   ├── MaskinportenTokenProvider.cs
│   └── MaskinportenTokenChecks.cs
├── Configuration/
│   ├── MaskinportenOptions.cs
│   ├── MaskinportenOptionsValidator.cs
│   └── MaskinportenEnvironmentConfiguration.cs
├── Composition/
│   └── ServiceCollectionExtensions.cs
├── Platform.Security.Maskinporten.csproj
└── README.md
```

## Authentication contracts

### IMaskinportenTokenProvider

The consumer-facing contract is defined in `Platform.Security.Maskinporten.Abstractions`.

```csharp
public interface IMaskinportenTokenProvider
{
    Task<string> GetAccessTokenAsync(
        string scope,
        CancellationToken cancellationToken = default);
}
```

Consumers use this interface without knowledge of the underlying token acquisition implementation.

### IMaskinportenTokenSource

The infrastructure extension point is defined in this project.

```csharp
public interface IMaskinportenTokenSource
{
    Task<string> AcquireAsync(
        string scope,
        CancellationToken cancellationToken);
}
```

Alternative token acquisition implementations can be introduced by implementing this contract.

## Design principles

| Principle / Pattern | Application |
|---|---|
| Dependency Inversion | Consumers depend on authentication contracts. |
| Open/Closed Principle | New token sources can be introduced without modifying the token provider. |
| Single Responsibility | Token orchestration is separated from external protocol implementation. |
| Ports and Adapters | Token acquisition is delegated through an infrastructure port. |
| Options Pattern | Strongly typed authentication configuration. |
| Dependency Injection | Explicit registration and constructor injection. |
| Encapsulation | Concrete authentication orchestration and token checks remain internal. |

## Dependency Injection

Register the authentication service in the application's composition root:

```csharp
services.AddMaskinporten(configuration);
```

The composition root must also register:

- An implementation of `IMaskinportenTokenSource`.
- An implementation of `IMaskinportenEnvironment`.

For example, when using the KS adapter:

```csharp
services.AddMaskinporten(configuration);
services.AddKsMaskinportenAdapter();
```

The application is responsible for registering the appropriate environment implementation.

`IMaskinportenTokenProvider` is registered with singleton lifetime.

## Configuration

The authentication service uses `IOptions<MaskinportenOptions>` and FluentValidation.

### Configuration properties

| Property | Description |
|---|---|
| `Issuer` | Maskinporten client identifier. |
| `CertificatePath` | Path to the PFX certificate. |
| `CertificatePassword` | Password protecting the PFX certificate. |
| `UseStaticToken` | Enables explicitly configured static-token mode. |
| `StaticAccessToken` | Access token used in static-token mode. |
| `IsProduction` | Environment indicator configured from the registered environment. |

### Certificate-based authentication

```json
{
  "Maskinporten": {
    "Issuer": "",
    "CertificatePath": "",
    "CertificatePassword": "",
    "UseStaticToken": false
  }
}
```

Token acquisition is delegated to the registered `IMaskinportenTokenSource` implementation.

### Static-token authentication

```json
{
  "Maskinporten": {
    "UseStaticToken": true,
    "StaticAccessToken": ""
  }
}
```

Static-token mode is intended for controlled testing and troubleshooting. Static tokens are not automatically renewed.

All access tokens undergo the same outbound consistency checks, regardless of acquisition method.

## Supported environments

| Environment | Maskinporten endpoint |
|---|---|
| TEST | `https://test.maskinporten.no/` |
| PROD | `https://maskinporten.no/` |

The selected environment is provided through `IMaskinportenEnvironment`.

Unsupported environments are rejected.

## Token consistency checks

Before returning an access token to a consumer, the token provider checks:

- JWT structure.
- Presence of a signing algorithm other than `none`.
- Expected issuer.
- Expiration time (`exp`).
- Optional not-before time (`nbf`).
- Presence of all requested scopes.

Time-dependent checks use the injected .NET `TimeProvider`, enabling deterministic testing.

These checks are not cryptographic signature verification and do not establish the authenticity of the token. Signature and audience validation remain the responsibility of the receiving API.

## Dependency boundaries

| Project | Responsibility |
|---|---|
| `Platform.Security.Maskinporten.Abstractions` | Consumer-facing authentication contracts. |
| `Platform.Configuration.Options` | Reusable options validation infrastructure. |
| `Platform.Security.Maskinporten` | Authentication orchestration and token consistency checks. |
| `Maskinporten.AntiCorruptionLayer.Against.KS` | External KS client adapter. |
| `Platform.Security.KsFiks` | KS Fiks-specific authentication and integration credentials. |

This project must not directly depend on:

- `KS.Fiks.Maskinporten.Client`
- KS Fiks authentication implementations.
- Generated API clients.
- Application-specific business logic.

## Testing

The authentication architecture supports isolated testing through:

- Replaceable token source implementations.
- Synthetic access tokens.
- Configurable environment implementations.
- Injected `TimeProvider`.
- Configuration validation tests.
- Token boundary tests.

Existing authentication boundary tests can be executed using:

```powershell
dotnet test MaskinPortalen.Tests/MaskinPortalen.Tests.csproj `
    --filter FullyQualifiedName~MaskinportenBoundaryTests
```

Live token acquisition tests are separate integration tests and require explicitly configured TEST credentials.

## Security requirements

- Never log access tokens, passwords or private keys.
- Never commit credentials to source control.
- Never mix TEST and PROD authentication environments.
- Never bypass token consistency checks.
- Never introduce external client library types into consumer-facing contracts.

## Extensibility

New token acquisition providers can be introduced by implementing `IMaskinportenTokenSource` and registering the implementation through dependency injection.

The token provider and its consumers should remain unchanged.

The project owns the authentication orchestration, while infrastructure adapters own the concrete token acquisition implementation.