# Maskinporten configuration

The console application loads `appsettings.json` followed by
`appsettings.Development.json`, `appsettings.Test.json`, or
`appsettings.Production.json` according to `DOTNET_ENVIRONMENT` (default:
`Production`). Development and Test use Maskinporten TEST; Production uses
Maskinporten PROD. The API and Fiks endpoints must match the Maskinporten
environment. See the [Maskinporten client](https://www.nuget.org/packages/KS.Fiks.Maskinporten.Client).

Copy `KS-Kunnskap/Configuration/appsettings.Local.example.json` to
`KS-Kunnskap/Configuration/appsettings.Local.json` and configure the selected
environment's Maskinporten credentials, Fiks credentials, and organization
GUID there. The local file is loaded after the environment-specific JSON file
and is excluded from source control. Never add real credentials to a committed
appsettings file.

For explicitly configured static-token mode, set `Maskinporten:UseStaticToken`
to `true` and configure `Maskinporten:StaticAccessToken` in
`appsettings.Local.json` instead of the issuer/PFX settings. The access token
must be issued for the matching environment with
scope `ks:fiks`. Static tokens expire; the default PFX-backed Maskinporten
mode refreshes tokens using the client library. Never commit certificates,
passwords, tokens, or real production data to test environments.

## Live Maskinporten TEST integration test

The xUnit test `LiveMaskinportenIssuesKsFiksJwt` checks the real PFX signing
and token exchange against `https://test.maskinporten.no/`. It does **not**
send data to the KS API and does not print the token. It skips during ordinary
test runs. To run it, configure the TEST issuer, certificate path and PFX
password in `appsettings.Local.json`, and set
`KS_KUNNSKAP_RUN_LIVE_MASKINPORTEN_TESTS=true`. Then run
`dotnet test MaskinPortalen.Tests/MaskinPortalen.Tests.csproj --filter FullyQualifiedName~LiveMaskinportenIssuesKsFiksJwt`.
The test always loads `appsettings.Test.json`, refuses static-token mode, and
checks that the issued JWT contains the `ks:fiks` scope and a future expiry.
Use only a TEST Maskinporten client and TEST PFX for this test; no Fiks
integration ID or KS API access is needed for token acquisition.
