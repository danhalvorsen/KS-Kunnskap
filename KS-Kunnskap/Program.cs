using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Options;
using KS_Kunnskap.Configuration;
using KS_Kunnskap.Composition;

var builder = Host.CreateApplicationBuilder(args);
builder.Configuration.AddKsKunnskapConfiguration(builder.Environment.EnvironmentName);

var configurationFailures = KsKunnskapConfigurationPreflight.Validate(builder.Configuration);
if (configurationFailures.Count > 0)
{
    WriteConfigurationErrors(configurationFailures);
    return 2;
}

builder.Services.AddKsKunnskapServices(builder.Configuration).AddKsKunnskapTaskRunner();

using var host = builder.Build();

try
{
    await host.RunAsync();
    return Environment.ExitCode;
}
catch (OptionsValidationException exception)
{
    WriteConfigurationErrors(exception.Failures);
    return 2;
}
catch (AggregateException exception) when (
    exception.Flatten().InnerExceptions.All(inner => inner is OptionsValidationException))
{
    WriteConfigurationErrors(
        exception.Flatten().InnerExceptions
            .Cast<OptionsValidationException>()
            .SelectMany(inner => inner.Failures));
    return 2;
}

static void WriteConfigurationErrors(IEnumerable<string> failures)
{
    Console.Error.WriteLine("Configuration validation failed:");

    foreach (var failure in failures.Distinct(StringComparer.Ordinal))
    {
        Console.Error.WriteLine($"- {failure}");
    }
}
