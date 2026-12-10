# KS-Kunnskap Updater Application

## Purpose

`KS-Kunnskap-Updator-App` is a .NET 10 console application responsible for synchronizing organizational structures with KS Kunnskap through the KS Fiks API.

The application acts as the **Composition Root** and execution entry point for the underlying integration and security libraries.

Its primary responsibility is application orchestration, configuration and task execution rather than authentication, HTTP communication or external protocol implementation.

## Architectural responsibilities

- Configure the application environment.
- Register services through dependency injection.
- Validate application and integration configuration.
- Select and execute synchronization tasks.
- Load synchronization data from JSON files.
- Invoke strongly typed KS Kunnskap API operations.
- Manage application lifecycle and cancellation.
- Report execution status and exit codes.

## Architecture

```mermaid
flowchart TD
    A[KS-Kunnskap Updater Application]
    B[StructureSyncHostedService]
    C[ITask]
    D[StructureSyncTask]
    E[Platform.Integrations.KsKunnskap]
    F[Platform.Security.KsFiks]
    G[Platform.Security.Maskinporten.Abstractions]
    H[Platform.Security.Maskinporten]
    I[Maskinporten.AntiCorruptionLayer.Against.KS]
    J[KS.Fiks.Maskinporten.Client]
    K[Maskinporten]
    L[KS Kunnskap API]

    A --> B
    B --> C
    D -. Implements .-> C
    D --> E
    E --> F
    E --> L
    F --> G
    H -. Implements .-> G
    H --> I
    I --> J
    J --> K
```

The application composes independent libraries into a complete executable integration solution.

Authentication, transport, external API contracts and token acquisition remain encapsulated within their respective libraries.

## Project structure

```text
KS-Kunnskap/
├── Composition/
│   └── ServiceCollectionExtensions.cs
├── Configuration/
│   ├── ConfigurationBuilderExtensions.cs
│   ├── KsEnvironmentOptions.cs
│   ├── KsEnvironmentOptionsValidator.cs
│   ├── KsKunnskapConfigurationPreflight.cs
│   ├── KsMaskinportenEnvironment.cs
│   ├── appsettings.json
│   ├── appsettings.Development.json
│   ├── appsettings.Test.json
│   ├── appsettings.Production.json
│   └── appsettings.Local.example.json
├── Tasks/
│   ├── ITask.cs
│   ├── StructureSyncTask.cs
│   ├── StructureSyncHostedService.cs
│   ├── StructureSyncOptions.cs
│   ├── StructureSyncOptionsValidator.cs
│   └── structure-sync.json
├── Properties/
│   └── launchSettings.json
├── Program.cs
├── KS-Kunnskap-Updator-App.csproj
└── README.md
```

## Composition Root

The application uses the .NET Generic Host as its execution infrastructure.

`Program.cs` is responsible for configuration, preflight validation, service registration and host lifecycle.

Service registration is centralized through:

```csharp
builder.Services
    .AddKsKunnskapServices(builder.Configuration)
    .AddKsKunnskapTaskRunner();
```

The application composes the underlying libraries through their respective dependency injection extensions:

```csharp
services.AddSingleton<
    IMaskinportenEnvironment,
    KsMaskinportenEnvironment>();

services.AddMaskinporten(configuration);
services.AddKsMaskinportenAdapter();
services.AddKsFiks(configuration);
services.AddKsKunnskapApiClient(configuration);
```

Application-specific task registrations are kept separate from reusable infrastructure registrations.

```csharp
services.AddTransient<
    ITask<SynkAvdelingerRespons?>,
    StructureSyncTask>();

services.AddHostedService<StructureSyncHostedService>();
```

No external client implementations should be instantiated directly by application tasks.

## Application execution lifecycle

```mermaid
flowchart TD
    A[Start application]
    B[Load configuration]
    C[Preflight validation]
    D{Valid configuration?}
    E[Register services]
    F[Build and start host]
    G[Execute hosted service]
    H[Read synchronization payload]
    I[Execute configured operation]
    J[Process API response]
    K[Set exit code]
    L[Stop application]
    M[Report configuration errors]

    A --> B --> C --> D
    D -->|Yes| E --> F --> G --> H --> I --> J --> K --> L
    D -->|No| M --> L
```

The application executes a synchronization task once and terminates when the operation completes.

It is not a continuously running background synchronization service.

## Task abstraction

Application tasks implement a common asynchronous contract:

```csharp
public interface ITask<TResult>
{
    Task<TResult> RunAsync(
        CancellationToken cancellationToken = default);
}
```

This contract separates task execution from hosting and lifecycle management.

### StructureSyncTask

`StructureSyncTask` is responsible for:

- Reading the configured synchronization input file.
- Deserializing the operation-specific request model.
- Selecting the configured department synchronization operation.
- Invoking the corresponding KS Kunnskap API operation.
- Returning the synchronization response.

### StructureSyncHostedService

The hosted service is responsible for:

- Executing the registered synchronization task.
- Propagating application cancellation.
- Logging execution results.
- Setting the application exit code.
- Requesting application shutdown.

The hosted service does not implement authentication or API communication.

## Supported synchronization operations

The application currently supports department synchronization.

| Operation | Description | Request model |
|---|---|---|
| `FullSync` | Full department synchronization. | `FullSynkAvdelingerRequest` |
| `Add` | Add new departments. | `LeggTilAvdelingerRequest` |
| `Update` | Update existing departments. | `EndreAvdelingerRequest` |
| `Delete` | Delete departments by identifier. | `SlettAvdelingerRequest` |

The underlying KS Kunnskap integration library also exposes position and role-related API operations.

These operations are not currently implemented as executable application tasks.

## Configuration

The application uses the .NET Options Pattern with FluentValidation.

### Configuration loading order

Configuration is applied in the following order, with subsequent sources overriding earlier values:

1. `appsettings.json`
2. `appsettings.{Environment}.json`
3. `appsettings.Local.json`
4. Environment variables prefixed with `KS_KUNNSKAP_`

The application's custom JSON configuration sources are resolved relative to `AppContext.BaseDirectory`.

Configuration is loaded at application startup without automatic reload.

### Supported environments

| Application environment | Maskinporten | KS Fiks |
|---|---|---|
| Development | TEST | TEST |
| Test | TEST | TEST |
| Production | PROD | PROD |

The environment is selected through `DOTNET_ENVIRONMENT`.

The default environment is Production.

### Environment configuration

Example TEST configuration:

```json
{
  "KsEnvironment": {
    "Api": "https://api.fiks.test.ks.no/",
    "FiksForvaltning": "https://forvaltning.fiks.test.ks.no/",
    "Maskinporten": "https://test.maskinporten.no/"
  }
}
```

All service endpoints must belong to the same environment.

The KS Kunnskap API base address is derived from `KsEnvironment:Api`.

### Maskinporten configuration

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

Maskinporten authentication is delegated to the registered token provider and its infrastructure adapter.

### KS Fiks configuration

```json
{
  "FiksIntegration": {
    "IntegrationId": "",
    "IntegrationPassword": ""
  }
}
```

These credentials identify the registered KS Fiks integration and are distinct from the Maskinporten client credentials.

### Synchronization configuration

```json
{
  "StructureSync": {
    "FiksOrgId": "",
    "InputFilePath": "structure-sync.json",
    "Operation": "FullSync"
  }
}
```

| Property | Description |
|---|---|
| `FiksOrgId` | Non-empty GUID identifying the organization registered in KS Fiks. |
| `InputFilePath` | Path to the synchronization payload. |
| `Operation` | Department synchronization operation. |

Relative input file paths are resolved against the application's executable directory, not the current working directory.

The organization identifier must be replaced with a valid KS Fiks organization GUID.

## Local configuration

From the repository root, create a local configuration file:

```powershell
Copy-Item `
    .\KS-Kunnskap\Configuration\appsettings.Local.example.json `
    .\KS-Kunnskap\Configuration\appsettings.Local.json
```

Configure the appropriate:

- Maskinporten client identifier.
- PFX certificate path.
- Certificate password.
- KS Fiks integration identifier.
- KS Fiks integration password.
- KS Fiks organization identifier.

`appsettings.Local.json` is excluded from source control.

Configuration values can also be supplied through prefixed environment variables, for example:

```text
KS_KUNNSKAP_Maskinporten__Issuer
KS_KUNNSKAP_Maskinporten__CertificatePath
KS_KUNNSKAP_Maskinporten__CertificatePassword
KS_KUNNSKAP_FiksIntegration__IntegrationId
KS_KUNNSKAP_FiksIntegration__IntegrationPassword
KS_KUNNSKAP_StructureSync__FiksOrgId
KS_KUNNSKAP_StructureSync__InputFilePath
KS_KUNNSKAP_StructureSync__Operation
```

## Configuration validation

The application validates configuration before starting the host through `KsKunnskapConfigurationPreflight`.

Validation covers:

| Options | Validation responsibility |
|---|---|
| `KsEnvironmentOptions` | Supported and consistent service environments. |
| `MaskinportenOptions` | Authentication configuration. |
| `FiksIntegrationOptions` | Required integration credentials. |
| `KsKunnskapApiOptions` | Valid API endpoint configuration. |
| `StructureSyncOptions` | Organization identifier, input path and operation. |

The registered options validation pipeline additionally uses `ValidateOnStart` as a defensive validation mechanism.

Invalid configuration prevents synchronization from starting.

Configuration validation does not guarantee that the input payload satisfies all external API business rules.

## Synchronization input

The synchronization payload is read from a JSON file and deserialized into the generated Kiota request model corresponding to the selected operation.

For `FullSync`, `Add` and `Update`, the payload contains department objects.

For `Delete`, the payload contains department identifiers:

```json
{
  "avdelinger": [
    "department-id-to-delete"
  ]
}
```

The payload must comply with the KS Kunnskap OpenAPI contract.

**Warning:** Full synchronization and deletion operations modify external organizational data. The supplied empty `structure-sync.json` file is a placeholder and must not be treated as a safe production synchronization payload.

The current application does not implement a dry-run mechanism or an explicit confirmation step.

## Building the application

From the repository root:

```powershell
dotnet restore .\KS-Kunnskap.slnx

dotnet build .\KS-Kunnskap.slnx --no-restore
```

## Running the application

### TEST environment

```powershell
dotnet run `
    --project .\KS-Kunnskap\KS-Kunnskap-Updator-App.csproj `
    --launch-profile Test
```

### Development environment

```powershell
dotnet run `
    --project .\KS-Kunnskap\KS-Kunnskap-Updator-App.csproj `
    --launch-profile Development
```

### Production environment

```powershell
dotnet run `
    --project .\KS-Kunnskap\KS-Kunnskap-Updator-App.csproj `
    --launch-profile Production
```

Running the application executes the configured synchronization operation against the selected external environment.

Always verify the environment, organization identifier, operation and input payload before execution.

## Exit codes

| Exit code | Current meaning |
|---|---|
| `0` | A non-null synchronization response was received. |
| `1` | Synchronization failed or returned no response. |
| `2` | Configuration validation failed. |
| `130` | Synchronization was cancelled during application shutdown. |

### Synchronization result semantics

A successful HTTP request does not necessarily mean that every department was synchronized successfully.

The generated response model includes:

- `AntallAkseptert`
- `AntallFeil`
- `Feil`

The current hosted service logs the accepted department count and treats a non-null response as successful execution.

Consequently, exit code `0` does not guarantee that all departments were successfully synchronized.

Applications requiring strict synchronization guarantees must also evaluate the reported synchronization errors.

## Project dependencies

| Project | Responsibility |
|---|---|
| `Platform.Configuration.Options` | Reusable options validation infrastructure. |
| `Platform.Security.Maskinporten.Abstractions` | Maskinporten authentication contracts. |
| `Platform.Security.Maskinporten` | Token management and orchestration. |
| `Maskinporten.AntiCorruptionLayer.Against.KS` | Isolation of the external KS Maskinporten client. |
| `Platform.Security.KsFiks` | KS Fiks authentication and integration security. |
| `Platform.Integrations.KsKunnskap` | Strongly typed KS Kunnskap API integration. |

The application is the highest-level composition layer.

Reusable libraries must never depend on this application.

## Design principles

| Principle / Pattern | Application |
|---|---|
| Composition Root | Centralizes assembly of the application. |
| Dependency Injection | Provides explicit service registration and constructor injection. |
| Dependency Inversion | Separates task execution from hosting and authentication implementations. |
| Single Responsibility Principle | Separates configuration, task execution and lifecycle management. |
| Options Pattern | Provides strongly typed configuration. |
| Anti-Corruption Layer | Isolates the external Maskinporten client. |
| Separation of Concerns | Separates application orchestration from reusable infrastructure. |
| Generic Host | Provides application lifecycle and hosted execution. |

## Testing

Run the solution's automated tests:

```powershell
dotnet test .\KS-Kunnskap.slnx
```

The test infrastructure supports:

- Configuration validation.
- Authentication boundary tests.
- Synthetic Maskinporten tokens.
- In-process KS API integration tests.
- Request payload verification.
- HTTP authentication header verification.
- Environment isolation.

Live Maskinporten TEST integration tests are explicitly enabled and are disabled during ordinary test execution.

## Security requirements

- Never commit certificates, passwords or access tokens.
- Never mix TEST and Production credentials.
- Never transmit credentials through unvalidated HTTP destinations.
- Never execute production synchronization using unverified input.
- Never automatically retry state-changing synchronization requests without an explicit execution policy.
- Keep authentication and authorization responsibilities within the dedicated security libraries.

## Current limitations and extension points

The current application is a file-based department synchronization executor.

Potential extensions include:

- Position synchronization tasks.
- Strategy-based synchronization operation dispatch.
- Dry-run and synchronization simulation.
- Canonical Data Model mapping.
- Input payload schema validation.
- Synchronization result classification.
- Persistent execution history.
- Scheduled workflow execution.
- Alternative synchronization data sources.

New capabilities should be introduced through dedicated contracts and implementations rather than expanding the responsibilities of `Program.cs` or the hosted service.

## Architectural objective

Maintain a thin, explicitly composed application that orchestrates synchronization through independent, reusable and testable integration components.

The application owns execution and configuration. The underlying libraries own their respective technical capabilities.