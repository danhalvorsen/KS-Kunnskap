# Platform.Security.KsFiks

## Purpose

`Platform.Security.KsFiks` provides a reusable security integration layer for consuming KS Fiks APIs.

The project combines Maskinporten access tokens with KS Fiks-specific integration credentials through a standardized HTTP authentication pipeline.

It separates security concerns from API clients, allowing multiple KS Fiks integrations to reuse the same authentication mechanisms without duplicating implementation or depending on a specific Maskinporten client library.

The project targets .NET 10.

## Architectural responsibilities

- Provide KS Fiks-specific outbound HTTP authentication.
- Acquire Maskinporten access tokens through provider-independent contracts.
- Apply KS Fiks integration credentials to outgoing HTTP requests.
- Centralize security-related protocol constants.
- Validate integration credential configuration using FluentValidation.
- Enforce isolation between TEST and Production environments.
- Prevent credentials from being transmitted to unauthorized HTTP destinations.
- Provide reusable dependency injection and HTTP client extensions.

## Architecture

```mermaid
flowchart TD
    A[KS Fiks API Clients]
    B[Platform.Security.KsFiks]
    C[Platform.Security.Maskinporten.Abstractions]
    D[Platform.Security.Maskinporten]
    E[Maskinporten.AntiCorruptionLayer.Against.KS]
    F[KS.Fiks.Maskinporten.Client]
    G[Digdir Maskinporten]

    A --> B
    B --> C
    D -. Implements .-> C
    D --> E
    E --> F
    F --> G
```

`Platform.Security.KsFiks` depends exclusively on the Maskinporten authentication contracts for token acquisition.

The concrete Maskinporten implementation is selected through the application's composition root.

## Project structure

```text
Platform.Security.KsFiks/
├── Authentication/
│   └── KsFiksAuthenticationHandler.cs
├── Authorization/
│   ├── IFiksIntegrationCredentialsProvider.cs
│   └── FiksIntegrationCredentialsProvider.cs
├── Configuration/
│   ├── FiksIntegrationOptions.cs
│   ├── FiksIntegrationOptionsValidator.cs
│   └── KsServiceEnvironment.cs
├── Protocol/
│   ├── KsRequestHeaders.cs
│   └── KsFiksScopes.cs
├── Composition/
│   ├── ConfigurationExtensions.cs
│   └── ServiceCollectionExtensions.cs
├── Platform.Security.KsFiks.csproj
└── README.md
```

## Authentication and authorization

KS Fiks integration security consists of two complementary mechanisms.

| Mechanism | Responsibility |
|---|---|
| Maskinporten | Machine-to-machine authentication and scoped access tokens. |
| KS Fiks integration credentials | Identification and authentication of the registered KS Fiks integration. |

The project supplies the credentials required by these mechanisms.

Actual authorization decisions and integration permissions are enforced by the receiving KS Fiks services, not by this library.

## HTTP authentication pipeline

`KsFiksAuthenticationHandler` implements the .NET `DelegatingHandler` abstraction.

For every outgoing request, the handler:

1. Resolves the expected KS Fiks API environment.
2. Validates the destination URI.
3. Requests a Maskinporten access token with the required scope.
4. Applies the Bearer authorization header.
5. Applies the KS Fiks integration credentials.
6. Delegates the request to the next HTTP handler.

```mermaid
sequenceDiagram
    participant API as API Client
    participant Handler as KsFiksAuthenticationHandler
    participant Token as IMaskinportenTokenProvider
    participant Credentials as CredentialsProvider
    participant KS as KS Fiks API

    API->>Handler: HTTP request
    Handler->>Handler: Validate destination
    Handler->>Token: GetAccessTokenAsync
    Token-->>Handler: Access token
    Handler->>Credentials: Read credentials
    Credentials-->>Handler: Integration credentials
    Handler->>KS: Authenticated HTTP request
    KS-->>Handler: HTTP response
    Handler-->>API: HTTP response
```

## Protocol constants

Security-related protocol values are centralized to prevent duplicated magic strings across API clients.

### HTTP headers

| Header | Value |
|---|---|
| `Authorization` | Bearer access token |
| `IntegrasjonId` | Registered integration identifier |
| `IntegrasjonPassord` | Integration password |

```csharp
public static class KsRequestHeaders
{
    public const string IntegrationId = "IntegrasjonId";
    public const string IntegrationPassword = "IntegrasjonPassord";
}
```

### Maskinporten scopes

```csharp
public static class KsFiksScopes
{
    public const string Fiks = "ks:fiks";
}
```

## Dependency Injection

Register the security services through the application's composition root:

```csharp
services.AddKsFiks(configuration);
```

Attach KS Fiks authentication to an HTTP client:

```csharp
services.AddHttpClient("KsApi")
    .ConfigurePrimaryHttpMessageHandler(() =>
        new SocketsHttpHandler
        {
            AllowAutoRedirect = false,
            UseCookies = false
        })
    .RedactLoggedHeaders(_ => true)
    .AddKsFiksAuthentication();
```

The composition root must also register implementations of:

- `IMaskinportenTokenProvider`
- `IMaskinportenEnvironment`

The API client does not need to manage access tokens or integration credentials directly.

### Service lifetimes

| Component | Lifetime |
|---|---|
| `IFiksIntegrationCredentialsProvider` | Singleton |
| `KsFiksAuthenticationHandler` | Transient registration, managed by IHttpClientFactory |
| `FiksIntegrationOptions` | IOptions-managed |

Concrete security implementations remain internal to the project.

## Configuration

Configuration uses the .NET Options Pattern with FluentValidation.

The configuration section is named `FiksIntegration`.

```json
{
  "FiksIntegration": {
    "IntegrationId": "",
    "IntegrationPassword": ""
  }
}
```

### Configuration properties

| Property | Description |
|---|---|
| `IntegrationId` | Identifier of the registered KS Fiks integration. |
| `IntegrationPassword` | Password associated with the integration. |

Both properties are mandatory.

Invalid configuration prevents successful application startup through the registered options validation pipeline.

Validation messages must never expose credential values.

### Configuration extension

The project provides a reusable configuration extension:

```csharp
configuration.GetFiksIntegrationSection();
```

This centralizes access to the configuration section and avoids duplicated section-name literals.

## Environment isolation

`KsServiceEnvironment` defines the supported environment mappings.

| Service | TEST | Production |
|---|---|---|
| Maskinporten | `test.maskinporten.no` | `maskinporten.no` |
| KS Fiks API | `api.fiks.test.ks.no` | `api.fiks.ks.no` |
| Fiks Forvaltning | `forvaltning.fiks.test.ks.no` | `forvaltning.fiks.ks.no` |

The environment is resolved from the registered Maskinporten environment.

The authentication handler verifies that outgoing requests target the corresponding KS Fiks API origin before acquiring or attaching credentials.

The current handler accepts the configured API origin only. Fiks Forvaltning endpoints are defined in the environment model but are not authenticated by this handler.

## Security controls

The authentication handler enforces the following controls:

- HTTPS-only requests.
- Absolute destination URIs.
- Matching destination hostname and port.
- Matching Maskinporten and KS Fiks environments.
- Rejection of URI-embedded user credentials.
- Rejection of control characters in integration header values.
- Replacement of existing integration credential headers.

HTTP clients using this security library must additionally disable automatic redirects and ensure that sensitive headers are redacted from logs.

These transport-level controls are configured by the consuming HTTP client registration.

## Design principles

| Principle / Pattern | Application |
|---|---|
| Single Responsibility Principle | Isolates KS Fiks-specific security concerns. |
| Dependency Inversion Principle | Depends on Maskinporten abstractions rather than concrete providers. |
| Open/Closed Principle | Supports additional API clients without modifying security orchestration. |
| Decorator Pattern | Extends HTTP communication through DelegatingHandler. |
| Options Pattern | Provides strongly typed security configuration. |
| Dependency Injection | Enables explicit registration and constructor injection. |
| Encapsulation | Prevents direct consumer access to credential providers. |
| Separation of Concerns | Separates security, transport and business integration. |

## Dependency boundaries

### Allowed project dependencies

- `Platform.Security.Maskinporten.Abstractions`
- `Platform.Configuration.Options`

### Prohibited direct dependencies

- `KS.Fiks.Maskinporten.Client`
- `Maskinporten.AntiCorruptionLayer.Against.KS`
- `Platform.Integrations.KsKunnskap`
- Generated Kiota API clients.
- Application-specific business logic.

The security library must remain reusable across independent KS Fiks integrations.

## Responsibility boundaries

This project does not implement:

- JWT signing or cryptographic token validation.
- Maskinporten token acquisition protocols.
- Certificate lifecycle management.
- Token caching or renewal.
- HTTP resilience and retry policies.
- Business authorization decisions.
- KS Fiks API operations.
- Organization structure synchronization.

These responsibilities belong to other components in the integration architecture.

## Testing

The security integration supports isolated testing through replaceable Maskinporten providers and in-process HTTP message handlers.

Relevant test scenarios include:

- Required integration credentials.
- Invalid configuration rejection.
- Correct Bearer authorization headers.
- Correct KS Fiks integration headers.
- TEST and Production environment consistency.
- Rejection of unauthorized HTTP destinations.
- Rejection of invalid access tokens through the token provider.

Run the existing security boundary tests:

```powershell
dotnet test MaskinPortalen.Tests/MaskinPortalen.Tests.csproj `
    --filter FullyQualifiedName~MaskinportenBoundaryTests
```

Run configuration validation tests:

```powershell
dotnet test MaskinPortalen.Tests/MaskinPortalen.Tests.csproj `
    --filter FullyQualifiedName~OptionsValidationTests
```

Ordinary security tests must not require real certificates, credentials or external network access.

## Extensibility

New KS Fiks API clients can reuse this security library by attaching the authentication handler to their HTTP client registration.

No changes to the underlying Maskinporten provider or Anti-Corruption Layer should be required.

The architectural objective is a single, reusable KS Fiks security implementation with independent API integrations and replaceable Maskinporten infrastructure.