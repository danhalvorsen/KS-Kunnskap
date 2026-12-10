# Platform.Integrations.KsKunnskap

## Purpose

`Platform.Integrations.KsKunnskap` provides a strongly typed .NET client for the KS Kunnskap organization structure synchronization API.

The project enables municipalities and other organizations to synchronize organizational structures, departments, positions and organizational role assignments with KS Kunnskap.

The API client is generated from the official OpenAPI specification using Microsoft Kiota and integrated with the platform's reusable security and HTTP infrastructure.

The project targets .NET 10.

## Architectural responsibilities

- Provide strongly typed access to the KS Kunnskap API.
- Maintain the OpenAPI contract.
- Encapsulate HTTP transport configuration.
- Integrate with the platform's KS Fiks security infrastructure.
- Provide HTTP resilience through Polly.
- Validate API configuration using FluentValidation.
- Support asynchronous operations and cancellation.
- Provide explicit dependency injection registration.
- Separate generated API code from handwritten infrastructure.

## Architecture

```mermaid
flowchart TD
    A[Application / Composition Root]
    B[Platform.Integrations.KsKunnskap]
    C[Generated Kiota API Client]
    D[IHttpClientFactory]
    E[Platform.Security.KsFiks]
    F[HTTP Resilience / Polly]
    G[KS Kunnskap API]
    H[Platform.Security.Maskinporten.Abstractions]

    A --> B
    B --> C
    C --> D
    D --> E
    E --> H
    E --> F
    F --> G
```

The integration library consumes reusable security infrastructure rather than implementing authentication directly.

Applications interact with strongly typed API operations without manually constructing HTTP requests, serialization logic or authentication headers.

## Project structure

```text
Platform.Integrations.KsKunnskap/
├── Composition/
│   └── ServiceCollectionExtensions.cs
├── OpenAPI/
│   ├── ConfiguredKsKunnskapApiClient.cs
│   ├── KsApiClientNames.cs
│   ├── KsKunnskapApiOptions.cs
│   ├── KsKunnskapApiOptionsValidator.cs
│   ├── KsKunnskapHttpClientConfiguration.cs
│   └── openapi.json
├── Kiota/
│   ├── KsKunnskapApiClient.cs
│   ├── KskunnskapSynkronisering/
│   ├── Models/
│   └── kiota-lock.json
├── Platform.Integrations.KsKunnskap.csproj
└── README.md
```

## Domain context

KS Kunnskap supports organizational structures based on departments, positions and role assignments.

| Entity | Responsibility |
|---|---|
| Organization | Represents the organization registered in KS Fiks. |
| Department (`Avdeling`) | Represents an organizational unit. |
| Position (`Stilling`) | Associates a user with an organizational unit. |
| Role (`Rolle`) | Represents a role assigned to a position. |
| Role description (`RolleBeskrivelse`) | Describes an available organizational role. |

### Organizational relationships

```mermaid
erDiagram
    Organization ||--o{ Department : contains
    Department o|--o{ Department : parent
    Department ||--o{ Position : contains
    User ||--o{ Position : holds
    Position }o--o{ Role : assigns
```

Departments form a hierarchical structure through parent identifiers.

Positions associate existing users with departments. The user's identifier must correspond to the external identifier established through KS Fiks centralized user management.

The API does not itself provision these user identities.

## Supported API operations

The integration covers 13 operations defined by the OpenAPI contract.

### Departments

| Operation | HTTP method |
|---|---|
| Retrieve departments | GET |
| Full synchronization | POST |
| Add departments | POST |
| Update departments | POST |
| Delete departments | POST |
| Retrieve synchronization errors | GET |

### Positions

| Operation | HTTP method |
|---|---|
| Retrieve positions | GET |
| Full synchronization | POST |
| Add positions | POST |
| Update positions | POST |
| Delete positions | POST |
| Retrieve synchronization errors | GET |
| Retrieve available roles | GET |

All operations are scoped to a KS Fiks organization identifier (`fiksOrgId`).

Synchronization operations modify external organizational data and must be invoked intentionally.

## OpenAPI and Microsoft Kiota

The API contract is maintained in:

```text
OpenAPI/openapi.json
```

Microsoft Kiota generates:

- Strongly typed request builders.
- Request and response models.
- HTTP operation mappings.
- Serialization and deserialization.
- Error response mappings.
- The root API client.

### Generation policy

Generated source files must not be manually modified.

Changes to the external API contract should be handled by updating the OpenAPI specification and regenerating the client.

The current generator configuration uses:

| Property | Value |
|---|---|
| Generator | Microsoft Kiota |
| Generator version | 1.39.0 |
| Language | C# |
| Client class | `KsKunnskapApiClient` |
| Generated namespace | `Libraries.OpenAPI.Generated` |

The generated namespace is retained for compatibility with existing consumers.

Handwritten infrastructure uses the `Platform.Integrations.KsKunnskap` namespace.

## Dependency Injection

Register the integration through the application's composition root:

```csharp
services.AddKsKunnskapApiClient(configuration);
```

The complete authentication and integration composition is:

```csharp
services.AddMaskinporten(configuration);
services.AddKsMaskinportenAdapter();
services.AddKsFiks(configuration);
services.AddKsKunnskapApiClient(configuration);
```

The composition root must also register the appropriate `IMaskinportenEnvironment` implementation.

The integration library does not select or instantiate a concrete Maskinporten provider.

### Service lifetimes

| Component | Lifetime |
|---|---|
| `KsKunnskapApiClient` | Transient |
| `KsKunnskapHttpClientConfiguration` | Singleton |
| `KsKunnskapApiOptions` | IOptions-managed |
| HTTP message handlers | IHttpClientFactory-managed |

## HTTP client configuration

The API client uses a named HTTP client registered through `IHttpClientFactory`.

```csharp
public static class KsApiClientNames
{
    public const string Default = "KsKunnskapApi";
}
```

`ConfiguredKsKunnskapApiClient` connects the generated Kiota client to the platform's configured HTTP transport.

`KsKunnskapHttpClientConfiguration` provides the base address through the .NET Options infrastructure.

The Kiota request adapter delegates authentication to the registered HTTP message handler rather than implementing authentication independently.

## Configuration

The project uses `IOptions<KsKunnskapApiOptions>` and FluentValidation.

```json
{
  "KsKunnskapApi": {
    "BaseUrl": "https://api.fiks.test.ks.no/"
  }
}
```

### Supported environments

| Environment | Base URL |
|---|---|
| TEST | `https://api.fiks.test.ks.no/` |
| Production | `https://api.fiks.ks.no/` |

The base URL must be an absolute HTTPS URL.

In the existing console application, the composition root derives this value from `KsEnvironment:Api`, ensuring consistent environment configuration across the application.

The API environment must match the registered Maskinporten environment.

## Authentication and authorization

Authentication is delegated to `Platform.Security.KsFiks`.

Every authenticated API request requires:

| HTTP header | Responsibility |
|---|---|
| `Authorization` | Maskinporten Bearer token with the `ks:fiks` scope. |
| `IntegrasjonId` | KS Fiks integration identifier. |
| `IntegrasjonPassord` | KS Fiks integration password. |

The registered KS Fiks integration must have the following privilege:

```text
Service:   KSKUNNSKAP
Privilege: KSKUNNSKAP_ORGSTRUKTUR_UPDATE
```

Authorization is enforced by the receiving KS Fiks services.

The API client must not acquire tokens directly, access certificates or manage integration passwords.

## HTTP resilience

The integration uses `Microsoft.Extensions.Http.Resilience`, built on Polly.

The standard resilience pipeline provides:

- Retry.
- Circuit breaker.
- Attempt timeout.
- Total request timeout.
- Rate limiting.
- Retry jitter.

### Retry policy

| HTTP method | Automatic retry |
|---|---|
| GET | Enabled for supported transient failures |
| POST | Disabled |
| PUT | Disabled |
| PATCH | Disabled |
| DELETE | Disabled |
| HEAD | Disabled |
| OPTIONS | Disabled |
| CONNECT | Disabled |
| TRACE | Disabled |

The maximum number of retry attempts is two, in addition to the original request.

Synchronization requests must not be retried automatically because repeated execution may cause unintended modifications to external organizational data.

Retry decisions for failed synchronization operations belong to the application or workflow orchestration layer.

## Transport security

The configured HTTP transport applies the following controls:

- HTTPS endpoint validation.
- Disabled automatic redirects.
- Disabled cookie handling.
- Sensitive HTTP header redaction.
- Connection pooling.
- Five-minute pooled connection lifetime.
- Environment-specific destination validation through KS Fiks authentication.

Destination validation prevents Maskinporten tokens and integration credentials from being transmitted to unrelated API origins.

## Error handling

The KS Kunnskap API distinguishes between rejected requests and partially accepted synchronization operations.

| HTTP status | Meaning |
|---|---|
| 200 OK | Successful retrieval or operation, according to the endpoint contract. |
| 202 Accepted | Synchronization accepted; errors may still be present. |
| 400 Bad Request | Invalid request or organizational structure. |
| 401 Unauthorized | Authentication failed. |
| 403 Forbidden | Required permissions are missing. |

An HTTP 202 response must not automatically be interpreted as a fully successful synchronization.

The consuming application must inspect the synchronization response and process any reported errors.

Generated Kiota error mappings provide access to the error responses defined by the OpenAPI contract.

## Design principles

| Principle / Pattern | Application |
|---|---|
| Single Responsibility Principle | Encaps