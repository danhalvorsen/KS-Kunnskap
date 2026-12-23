using AwesomeAssertions;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Options;
using Platform.DPH_ORG.Composition;
using Platform.DPH_ORG.Configuration;
using Platform.DPH_ORG.Tests.Composition;
using Xunit;

namespace Platform.DPH_ORG.Tests.Configuration;

public sealed class DphOrgOptionsValidationTests
{
    [Fact]
    public async Task MissingConnectionStringPreventsHostStartup()
    {
        var configuration = new ConfigurationBuilder()
            .AddInMemoryCollection(new Dictionary<string, string?>())
            .Build();

        Func<Task> start = () => DphOrgTestHost.InspectOptionsAsync<DphOrgOptions>(
            configuration,
            _ => { });

        (await start.Should().ThrowAsync<OptionsValidationException>())
            .Which.Failures.Should().Contain("ConnectionString: DPH_ORG connection string is required.");
    }

    [Fact]
    public async Task EmptyConnectionStringPreventsHostStartup()
    {
        var configuration = new ConfigurationBuilder()
            .AddInMemoryCollection(new Dictionary<string, string?>
            {
                [$"{DphOrgOptions.SectionName}:ConnectionString"] = "   "
            })
            .Build();

        Func<Task> start = () => DphOrgTestHost.InspectOptionsAsync<DphOrgOptions>(
            configuration,
            _ => { });

        (await start.Should().ThrowAsync<OptionsValidationException>())
            .Which.Failures.Should().Contain("ConnectionString: DPH_ORG connection string is required.");
    }

    [Fact]
    public async Task ValidConnectionStringBindsThroughDphOrgSectionExtension()
    {
        const string expected = "Server=localhost;Database=DPH_ORG;Integrated Security=True;";
        var configuration = new ConfigurationBuilder()
            .AddInMemoryCollection(new Dictionary<string, string?>
            {
                [$"{DphOrgOptions.SectionName}:ConnectionString"] = expected
            })
            .Build();

        configuration.GetDphOrgSection()["ConnectionString"].Should().Be(expected);

        DphOrgOptions? resolved = null;
        await DphOrgTestHost.InspectOptionsAsync<DphOrgOptions>(
            configuration,
            options => resolved = options);

        resolved.Should().NotBeNull();
        resolved!.ConnectionString.Should().Be(expected);
    }
}
