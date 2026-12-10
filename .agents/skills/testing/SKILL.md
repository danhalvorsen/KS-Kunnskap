---
name: testing
description: Validate generated API operations, options, and security behavior without real credentials.
---
# Testing

- Use the in-process test API for the four Kiota department operations and verify outbound headers, payloads, and endpoint paths.
- Check options validation through host startup and ensure invalid settings fail early; keep tests isolated and avoid direct service-provider construction or lookup.
- Keep authentication and authorization fake coverage in `Security.Testing.Tests`; preserve per-scope behavior.
- Keep `LiveMaskinportenIssuesKsFiksJwt` opt-in: it runs only with `KS_KUNNSKAP_RUN_LIVE_MASKINPORTEN_TESTS=true` and TEST issuer/PFX settings from `Libraries/Platform.Security.Maskinporten.Ks/README.md`. Load `appsettings.Test.json`, reject static-token mode, and verify the configured TEST endpoints before contacting Maskinporten. Do not call the KS API or print the token.
- For a real TEST exchange, assert a JWT with `ks:fiks` scope and future expiry. This test is skipped by default; report a skip separately from a successful exchange. Use synthetic static tokens and an in-process handler for ordinary outbound-header and generated-operation tests.
