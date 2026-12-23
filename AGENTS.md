# Repository agent instructions

Applies to all hand-written projects and tests. Follow `.github/copilot-instructions.md` as well.

- Target .NET 10 and keep source in feature-first folders. Do not edit generated `Libraries/Platform.Integrations.KsKunnskap/Kiota` files; regenerate from `Libraries/Platform.Integrations.KsKunnskap/OpenAPI/openapi.json` when the contract changes.
- Build HTTP API clients with Microsoft Kiota and configure them using `IOptions<T>` and `appsettings.json`. Register dependencies through each project's `IServiceCollection` extensions and use constructor injection; do not resolve services from `IServiceProvider` in application or test code.
- Run the console application through the Generic Host and `IHostedService`. Validate options at startup with registered FluentValidation `AbstractValidator<T>` implementations; never substitute DataAnnotations validation.
- For required values, prefer FluentValidation rules in the form `.NotNull().WithMessage("{PropertyName} is missing value: {PropertyValue}")`. Use the correctly spelled FluentValidation placeholders; never include token, password, certificate, or other secret values in validation messages.
- Keep Maskinporten TEST and production endpoints separate. Do not commit credentials or tokens; the live TEST exchange must remain opt-in. Prefer named constants, options, enums, and typed environment mappings over duplicated protocol strings.
- Maintain behavior coverage in both test projects. Build the solution and run relevant automated tests after changes; report any skipped live integration test honestly.
- Unit test conventions: use xUnit, AwesomeAssertions, and NSubstitute. Keep tests DRY with xUnit fixtures for shared setup.
- For validators, include explicit unit coverage per validated entity type (at least one focused test per entity validator).
- Place reusable and generic integration code under `Libraries/Platform.Integrations` (not under KS-specific folders) unless the implementation is explicitly KS-only.
- In `Platform.Integrations.Entity.Mappings`, use Mapster for property mapping (including differently named properties) and keep FluentValidation injected into mapper services through DI.
- Prefer explicit `IServiceCollection` extension methods per project for registration (for example `AddEntityMappings`, `AddKsKunnskapApiClient`) and keep composition roots in `Composition/`.
- Keep generated client and model namespaces stable; add `using` directives explicitly when cross-folder constants are referenced (for example `ServiceCollectionExtensions.HttpClientName`).
- When adding tests, validate both happy-path mapping and guard/validation behavior, and ensure tests run at project scope (`dotnet test <project>.csproj`) before reporting completion.
- Read the applicable `.agents/skills/*/SKILL.md` guidance before changing the associated feature.
