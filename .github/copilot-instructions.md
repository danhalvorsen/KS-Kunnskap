# Copilot Instructions

## Project Guidelines
- For generated HTTP API clients, use Microsoft Kiota and configure them through the IOptions pattern with appsettings.json.
- Prefer KS_KUNNSKAP Maskinporten, FiksIntegration, and StructureSync configuration to be supplied through JSON configuration rather than environment variables.
- Register FluentValidation validators in IServiceCollection and inject them through the IOptions validation pipeline; replace Microsoft.Extensions.Options.DataAnnotations / ValidateDataAnnotations entirely.
- For application startup configuration, prefer a non-throwing preflight validation that reports invalid settings and exits before starting the host, while retaining ValidateOnStart as a defensive backstop.
- Remove all execution modes and mode arguments from this application; do not implement DryRun, DataHubOnly, ExecutionMode, or mode-dependent service registration.
- Configure operation settings/concepts using the Microsoft IOptions<T> pattern.
- Create and configure HttpClient instances through IHttpClientFactory (IServiceCollection.AddHttpClient) rather than instantiating HttpClient directly.

## Logging Guidelines
- Use Microsoft.Extensions.Logging.ILogger<T> for operational logging, registered through IServiceCollection and constructor-injected into classes.