---
name: configuration
description: Bind environment configuration and validate options consistently.
---
# Configuration

- Use `appsettings.json` plus environment-specific JSON and `KS_KUNNSKAP_` environment variable overrides; never store real credentials in source.
- Bind settings with `IOptions<T>` through project-level service registration.
- Validate all options with registered FluentValidation `AbstractValidator<T>` implementations and fail on host startup via `ValidateOnStart`.
- For non-sensitive required properties, prefer `.NotNull().WithMessage("{PropertyName} is missing value: {PropertyValue}")`; `{PropertyName}` is the correctly spelled FluentValidation placeholder. For secrets such as tokens, passwords, and certificate data, omit `{PropertyValue}` so validation errors cannot disclose credentials.
- Keep production and TEST service endpoints matched using `KsServiceEnvironment`; Development and Test use Maskinporten TEST.
- Select `appsettings.Development.json`, `appsettings.Test.json`, or `appsettings.Production.json` using `DOTNET_ENVIRONMENT` (default: Production). Bind the `KS_KUNNSKAP_` overrides listed in `MaskinPortalen/README.md`; use double underscores for nested keys, including `Maskinporten__Issuer`, `Maskinporten__CertificatePath`, `Maskinporten__CertificatePassword`, `FiksIntegration__IntegrationId`, `FiksIntegration__IntegrationPassword`, and `StructureSync__FiksOrgId`.
- Require certificate settings for PFX-backed tokens, or a token for explicit static-token mode. Validate endpoint consistency so TEST Maskinporten cannot be paired with production KS API or Fiks services. Do not place real secrets in JSON files.
