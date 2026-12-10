using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Options;
using KS_Kunnskap.Configuration;
using KS_Kunnskap.Composition;
using Platform.DataHub;
using Platform.Organization.Domain;

const string dryRunArgument = "--dry-run";
const string dataHubOnlyArgument = "--datahub-only";

var comparer = StringComparer.OrdinalIgnoreCase;

var dryRun = args.Contains(dryRunArgument, comparer);
var dataHubOnly = args.Contains(dataHubOnlyArgument, comparer);

if (dryRun && dataHubOnly)
{
    Console.Error.WriteLine(
        "Select either --dry-run or --datahub-only.");

    return 2;
}

var hostArguments = args
    .Where(arg =>
        !comparer.Equals(arg, dryRunArgument) &&
        !comparer.Equals(arg, dataHubOnlyArgument))
    .ToArray();

try
{
    var builder = Host.CreateApplicationBuilder(hostArguments);

    builder.Configuration.AddKsKunnskapConfiguration(
        builder.Environment.EnvironmentName);

    var configuration = builder.Configuration;

    Console.WriteLine(
        $"Environment: {builder.Environment.EnvironmentName}");

    var failures = new List<string>();

    if (!dataHubOnly)
    {
        failures.AddRange(
            KsKunnskapConfigurationPreflight.Validate(configuration));
    }

    // DataHub configuration

    var connectionString = ReadRequiredValue(
        configuration,
        "ConnectionStrings:DataHub",
        failures);

    var organizationClient = ReadRequiredValue(
        configuration,
        "DataHub:OrganizationClient",
        failures);

    var employmentCompany = ReadRequiredValue(
        configuration,
        "DataHub:EmploymentCompany",
        failures);

    var configuredUserIdSource =
        configuration["DataHub:UserIdSource"];

    if (!Enum.TryParse<DataHubUserIdSource>(
            configuredUserIdSource,
            ignoreCase: true,
            out var userIdSource)
        || !Enum.IsDefined(userIdSource))
    {
        failures.Add(
            "DataHub:UserIdSource must be UserName or InternalId.");
    }

    // Dry run

    if (dryRun)
    {
        Console.WriteLine("Execution mode: DryRun");

        WriteConfigurationMessages(failures, isWarning: true);

        Console.WriteLine(
            "Dry run completed. No external systems contacted.");

        return 0;
    }

    // Configuration validation

    if (failures.Count > 0)
    {
        WriteConfigurationMessages(failures);
        return 2;
    }

    // Composition root

    builder.Services.AddDataHub(
        connectionString,
        new DataHubOptions(
            organizationClient,
            employmentCompany,
            userIdSource));

    if (!dataHubOnly)
    {
        builder.Services
            .AddKsKunnskapServices(configuration)
            .AddKsKunnskapTaskRunner();
    }

    using var host = builder.Build();

    // Populate organization model

    await using (var scope = host.Services.CreateAsyncScope())
    {
        var reader = scope.ServiceProvider
            .GetRequiredService<IOrganizationReader>();

        var organization = await reader.ReadAsync(
            CancellationToken.None);

        var departmentCount = 0;
        var membershipCount = 0;

        var pending = new Stack<Department>(
            organization.Departments);

        while (pending.TryPop(out var department))
        {
            departmentCount++;
            membershipCount += department.Employees.Length;

            foreach (var child in department.Departments)
            {
                pending.Push(child);
            }
        }

        Console.WriteLine("Organization loaded:");

        Console.WriteLine(
            $"Root departments: {organization.Departments.Length}");

        Console.WriteLine(
            $"Total departments: {departmentCount}");

        Console.WriteLine(
            $"Total department memberships: {membershipCount}");
    }

    if (dataHubOnly)
    {
        Console.WriteLine("DataHub execution completed.");
        return 0;
    }

    // Execute synchronization

    await host.RunAsync();

    return Environment.ExitCode;
}
catch (OptionsValidationException exception)
{
    WriteConfigurationMessages(exception.Failures);
    return 2;
}
catch (AggregateException exception) when (
    exception.Flatten().InnerExceptions.All(
        inner => inner is OptionsValidationException))
{
    WriteConfigurationMessages(
        exception.Flatten()
            .InnerExceptions
            .Cast<OptionsValidationException>()
            .SelectMany(inner => inner.Failures));

    return 2;
}
catch (DataHubIntegrityException exception)
{
    Console.Error.WriteLine(
        $"Organization validation failed: {exception.Message}");

    return 3;
}
catch (Exception exception)
{
    Console.Error.WriteLine(
        $"Application execution failed: {exception.GetType().Name}");

    return 1;
}

static string ReadRequiredValue(
    IConfiguration configuration,
    string key,
    ICollection<string> failures)
{
    var value = configuration[key];

    if (string.IsNullOrWhiteSpace(value))
    {
        failures.Add($"{key} is required.");
        return string.Empty;
    }

    return value;
}

static void WriteConfigurationMessages(
    IEnumerable<string> failures,
    bool isWarning = false)
{
    var messages = failures
        .Distinct(StringComparer.Ordinal)
        .ToArray();

    if (messages.Length == 0)
    {
        return;
    }

    var writer = isWarning
        ? Console.Out
        : Console.Error;

    writer.WriteLine(
        isWarning
            ? "Configuration warnings:"
            : "Configuration validation failed:");

    foreach (var failure in messages)
    {
        writer.WriteLine($"- {failure}");
    }
}