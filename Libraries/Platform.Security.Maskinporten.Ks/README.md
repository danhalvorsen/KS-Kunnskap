Jeg ville gjort README-filen mer arkitekturorientert, slik at den forklarer **hvorfor prosjektet eksisterer, hvilket ansvar det har, hvilke avhengigheter det isolerer, og hvordan det konfigureres og testes**.

# Maskinporten.AntiCorruptionLayer.Against.KS

## Purpose

This project implements an **Anti-Corruption Layer (ACL)** between the platform's Maskinporten abstraction and the external [KS.Fiks.Maskinporten.Client](https://www.nuget.org/packages/KS.Fiks.Maskinporten.Client) library.

Its primary purpose is to protect the platform's internal architecture, contracts, and authentication services from external implementation details and dependencies.

The KS client library is treated as a replaceable infrastructure dependency rather than an architectural foundation.

## Architectural responsibilities

This project is responsible for:

- Adapting the KS Maskinporten client to the platform's internal contracts.
- Translating internal configuration into KS-specific configuration.
- Loading and managing X.509 certificates.
- Delegating token acquisition to the KS client library.
- Translating external exceptions into platform-defined exceptions.
- Encapsulating KS-specific types and implementation details.
- Managing the lifecycle of the underlying client.

No KS-specific types should be exposed through the platform's public authentication contracts.

## Architecture

The project is part of a layered authentication architecture:

| Project                                       | Responsibility                                                        |
| --------------------------------------------- | --------------------------------------------------------------------- |
| `Platform.Security.Maskinporten.Abstractions` | Provider-independent authentication contracts.                        |
| `Platform.Security.Maskinporten`              | Token management, validation and authentication orchestration.        |
| `Maskinporten.AntiCorruptionLayer.Against.KS` | Adapter and isolation boundary against the KS client library.         |
| `Platform.Security.KsFiks`                    | KS-specific authentication, integration credentials and HTTP headers. |
| `Platform.Integrations.KsKunnskap`            | KS Kunnskap API integration.                                          |

This project is the only project permitted to reference `KS.Fiks.Maskinporten.Client` directly.

## Design principles

The implementation follows:

- **Anti-Corruption Layer:** Protects internal contracts from external library semantics.
- **Adapter Pattern:** Translates between internal and external interfaces.
- **Dependency Inversion Principle:** Authentication services depend on abstractions rather than the KS implementation.
- **Open/Closed Principle:** Alternative Maskinporten implementations can be introduced without modifying the authentication consumers.
- **Single Responsibility Principle:** Separates token acquisition from API-specific authentication and authorization.

## Dependency Injection

The adapter is registered through an explicit composition root:

```
services.AddMaskinporten(configuration);
services.AddKsMaskinportenAdapter();
```

Consumers depend on the platform's authentication abstractions and must not instantiate the KS client directly.

## Responsibility boundaries

This project does not handle:

- KS Fiks integration credentials.
- API-specific HTTP authentication handlers.
- Business authorization policies.
- Organization structure synchronization.
- Generated API clients.
- Application-specific business logic.

KS Fiks authentication and integration credentials are handled by `Platform.Security.KsFiks`.

## Configuration

The application uses the .NET Options Pattern with FluentValidation.

Configuration is loaded in the following order:

1. `appsettings.json`
2. `appsettings.{Environment}.json`
3. `appsettings.Local.json`

The environment is selected through `DOTNET_ENVIRONMENT`, defaulting to `Production`.

### Supported environments

| Application environment | Maskinporten environment | Endpoint                        |
| ----------------------- | ------------------------ | ------------------------------- |
| Development             | TEST                     | `https://test.maskinporten.no/` |
| Test                    | TEST                     | `https://test.maskinporten.no/` |
| Production              | PROD                     | `https://maskinporten.no/`      |

Maskinporten and KS service endpoints must belong to the same environment.

### Local configuration

Copy:

```
KS-Kunnskap/Configuration/appsettings.Local.example.json
```

To:

```
KS-Kunnskap/Configuration/appsettings.Local.json
```

Configure the appropriate Maskinporten issuer, certificate path and certificate password.

The application-level configuration also contains KS Fiks integration credentials and the organization identifier. These are outside the responsibility of this adapter.

The local configuration file is excluded from source control.

### Authentication modes

#### Certificate-based authentication

Certificate-based authentication is the default mode.

The KS client library performs the signing and token exchange required to acquire access tokens from Maskinporten.

The platform delegates token acquisition and renewal to the configured client implementation.

#### Static-token authentication

Static-token authentication is explicitly enabled through:

```
{
  "Maskinporten": {
    "UseStaticToken": true,
    "StaticAccessToken": ""
  }
}
```

Static-token authentication is intended for controlled testing and troubleshooting.

Static tokens expire and are not automatically renewed.

## Security considerations

The platform checks acquired and statically configured JWT access tokens for:

- Expected issuer.
- Expiration time.
- Required scope, such as `ks:fiks`.

These checks are outbound token consistency checks, not cryptographic signature verification.

Certificates, private keys, passwords and access tokens must never be committed to source control or included in application logs.

## Integration testing

The live integration test `LiveMaskinportenIssuesKsFiksJwt` verifies the adapter against the actual Maskinporten TEST environment.

The test verifies:

- Certificate-based authentication.
- JWT signing and token exchange.
- Successful access token acquisition.
- Presence of the `ks:fiks` scope.
- Valid token expiration.

The test does not invoke the KS API, transmit business data or print access tokens.

Live integration testing is disabled by default.

To enable it, configure valid TEST credentials in `appsettings.Local.json` and execute:

```
$env:KS_KUNNSKAP_RUN_LIVE_MASKINPORTEN_TESTS = "true"

dotnet test MaskinPortalen.Tests/MaskinPortalen.Tests.csproj `
    --filter FullyQualifiedName~LiveMaskinportenIssuesKsFiksJwt
```

The test refuses static-token authentication and uses the Maskinporten TEST environment exclusively.

## Replaceability

If the KS client library is discontinued, becomes incompatible, or no longer satisfies the platform's security requirements, an alternative adapter can be implemented against the existing internal contracts.

Replacing the external library should require changes to the infrastructure implementation and composition root only.

Neither KS Fiks authentication services nor API integration consumers should require modification.

## External dependency

- **Package:** `KS.Fiks.Maskinporten.Client`
- **Version:** `2.1.0`
- **Provider:** KS
- **Package repository:** [NuGet](https://www.nuget.org/packages/KS.Fiks.Maskinporten.Client)

The external dependency must remain encapsulated within this Anti-Corruption Layer.

Jeg har beholdt eksisterende konfigurasjonsnøkler, DI-metoder og testreferanser. Den vesentlige endringen er at dokumentasjonen beskriver **prosjektets arkitektoniske funksjon og isolasjonsgrense**, fremfor bare å være en konfigurasjonsveiledning.