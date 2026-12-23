using KS_Kunnskap.Composition;
using KS_Kunnskap.Configuration;
using Microsoft.Extensions.Hosting;

var builder = Host.CreateApplicationBuilder(args);

builder.Configuration.AddKsKunnskapConfiguration(
    builder.Environment.EnvironmentName);

builder.Services.AddKsKunnskapApplication(builder.Configuration);

using var host = builder.Build();

await host.RunAsync();

return Environment.ExitCode;
