---
name: authentication
description: Preserve safe outbound Maskinporten tokens and isolated fake inbound security.
---
# Authentication

- Follow `Libraries/Platform.Security.Maskinporten.Ks/README.md` for credential setup and the live TEST procedure. Acquire outbound `ks:fiks` tokens with `KS.Fiks.Maskinporten.Client`: load the configured PFX with `X509CertificateLoader` and ephemeral key storage, then select `CreateTestConfiguration` or `CreateProdConfiguration` for the matching environment. Do not hand-roll token signing or exchange.
- Use `KS_KUNNSKAP_Maskinporten__Issuer`, `__CertificatePath`, and `__CertificatePassword` through the application's configuration binding. In explicit static-token mode, require `UseStaticToken=true` and a matching-environment `StaticAccessToken` instead of issuer/PFX credentials; static tokens expire.
- Development and Test use `https://test.maskinporten.no/`; Production uses `https://maskinporten.no/`. Match the KS API and Fiks endpoints to the selected Maskinporten environment; never fall back from one environment to another.
- Apply the access token as an outbound Bearer authorization header and Fiks integration ID/password as the named `IntegrasjonId`/`IntegrasjonPassord` headers. The Fiks integration credentials are distinct from the Digdir issuer and PFX credentials.
- Never log, print, check in, or include tokens, certificate contents, passwords, or other credentials in validation messages. Keep inbound ASP.NET fake authentication and authorization scoped, configurable, and separate from outbound Maskinporten authentication.
