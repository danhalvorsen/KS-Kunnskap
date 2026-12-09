# KS Kunnskap

[KS Kunnskap API documentation](https://developers.fiks.ks.no/api/?spec=https%3A%2F%2Fdevelopers.fiks.ks.no%2Fapi%2Fkskunnskap-synkronisering-orgstruktur-api-v1.json)

## Configure and run

Add the required credentials and organization UUID to the Git-ignored
`KS-Kunnskap/Configuration/appsettings.Local.json`, then run:

```powershell
.\Run-KsKunnskap.ps1 -Environment Production
```

The script verifies the local JSON and .NET 10 SDK, sets `DOTNET_ENVIRONMENT`
for the child process, and returns the application's exit code. Use `-NoBuild`
after a successful build when no source files have changed.

## TODO tomorrow

- [ ] Obtain the Production Maskinporten issuer, PFX certificate, and certificate password.
- [ ] Obtain the Production Fiks integration ID and integration password.
- [ ] Obtain the actual Production Fiks organization UUID.
- [ ] Add the values to the Git-ignored `KS-Kunnskap/Configuration/appsettings.Local.json`.
- [ ] Replace the synthetic organization UUID with the actual Production UUID.
- [ ] Run `.\Run-KsKunnskap.ps1 -Environment Production`.
- [ ] Confirm configuration preflight succeeds.
- [ ] Run a department synchronization with an approved Production payload.
- [ ] Verify the response and application exit code without logging credentials or tokens.
