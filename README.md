# KS Kunnskap

[KS Kunnskap API documentation](https://developers.fiks.ks.no/api/?spec=https%3A%2F%2Fdevelopers.fiks.ks.no%2Fapi%2Fkskunnskap-synkronisering-orgstruktur-api-v1.json)

## Configure and run

Add the required credentials and organization UUID to the Git-ignored
`KS-Kunnskap/Configuration/appsettings.Local.json`.

In Visual Studio, set `KS-Kunnskap` as the startup project, select the
`Development`, `Test`, or `Production` launch profile, and start the project.
The profiles are defined in `KS-Kunnskap/Properties/launchSettings.json`.

From the .NET CLI, select the same JSON launch profile explicitly:

```text
dotnet run --project KS-Kunnskap/KS-Kunnskap.csproj --launch-profile Production
```

## TODO tomorrow

- [ ] Obtain the Production Maskinporten issuer, PFX certificate, and certificate password.
- [ ] Obtain the Production Fiks integration ID and integration password.
- [ ] Obtain the actual Production Fiks organization UUID.
- [ ] Add the values to the Git-ignored `KS-Kunnskap/Configuration/appsettings.Local.json`.
- [ ] Replace the synthetic organization UUID with the actual Production UUID.
- [ ] Select the `Production` JSON launch profile and start `KS-Kunnskap`.
- [ ] Confirm configuration preflight succeeds.
- [ ] Run a department synchronization with an approved Production payload.
- [ ] Verify the response and application exit code without logging credentials or tokens.
