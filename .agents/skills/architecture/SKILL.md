---
name: architecture
description: Maintain feature-first .NET 10 projects, service registrations, and hosted task execution.
---
# Architecture

- Keep hand-written source and tests organized by feature; keep generated Kiota source unchanged.
- Register services in the owning project's `IServiceCollection` extension and inject collaborators through constructors. Do not use direct `IServiceProvider` lookups or `BuildServiceProvider` in application and test code.
- Run console tasks through the Generic Host and `IHostedService`; preserve cancellation and exit codes.
- Centralize shared protocol names and endpoint mappings in typed, reusable contracts instead of scattering literal strings.
