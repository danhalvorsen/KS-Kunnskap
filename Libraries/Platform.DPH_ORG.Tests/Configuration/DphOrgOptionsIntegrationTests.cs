using AwesomeAssertions;
using Platform.DPH_ORG.Configuration;
using Platform.DPH_ORG.Tests.Composition;
using Xunit;

namespace Platform.DPH_ORG.Tests.Configuration;

public sealed class DphOrgOptionsIntegrationTests
{
    [SkippableFact]
    public async Task BindsConnectionStringFromConfiguration()
    {
        var configuration = DphOrgTestHost.BuildLocalConfiguration();
        var expected = configuration[$"{DphOrgOptions.SectionName}:ConnectionString"];

        Skip.If(string.IsNullOrWhiteSpace(expected), "DphOrg:ConnectionString is not configured.");

        DphOrgOptions? resolved = null;
        await DphOrgTestHost.InspectOptionsAsync<DphOrgOptions>(
            configuration,
            options => resolved = options);

        resolved.Should().NotBeNull();
        resolved!.ConnectionString.Should().Be(expected);
    }
}
