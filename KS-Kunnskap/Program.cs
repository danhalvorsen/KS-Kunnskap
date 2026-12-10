using Microsoft.Extensions.Hosting;
using KS_Kunnskap.Configuration;
using KS_Kunnskap.Composition;

var builder = Host.CreateApplicationBuilder(args);

builder.Configuration.AddKsKunnskapConfiguration(
    builder.Environment.EnvironmentName);

builder.Services.AddKsKunnskapApplication(builder.Configuration);

using var host = builder.Build();

await host.RunAsync();

return Environment.ExitCode;
