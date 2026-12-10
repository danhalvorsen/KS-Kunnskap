# Maskinporten / KS Fiks architecture

- Platform.Security.Maskinporten.Abstractions: application-facing token port and environment contract.
- Platform.Security.Maskinporten: options, startup validation, provider and outbound token checks.
- Platform.Security.Maskinporten.Ks: vendor adapter, certificate ownership, named token HTTP transport, SDK caching.
- Platform.Security.KsFiks: reusable outbound authentication, Fiks integration credentials, protocol constants, environment mapping and origin guard. KS enforces access permissions on the server.
- Platform.Integrations.KsKunnskap: generated Kiota SDK and named API transport with GET retry only among the supported API methods.
- Platform.Configuration.Options: shared FluentValidation options pipeline.

The application is the composition root. Only the vendor adapter directly references KS.Fiks.Maskinporten.Client. Generated Kiota namespaces remain unchanged. No automatic retries are applied to token exchange or synchronization writes. HTTP redirects are disabled on both clients. No JWT signing or token cache is implemented by application code. Token checks are not signature verification. The vendor SDK does not expose cancellation for token exchange; transport timeout bounds the exchange and cancellation is observed before/after it. Certificate rotation requires process restart. Existing config section names and local secrets are not changed.
