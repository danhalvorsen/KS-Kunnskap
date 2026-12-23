using AwesomeAssertions;
using KS_Kunnskap.Tasks;
using Libraries.OpenAPI.Generated.Models;

namespace MaskinPortalen.Tests.Composition;

internal sealed class DepartmentSyncProbe(ITask<SynkAvdelingerRespons?> task)
{
    public async Task RunAsync()
    {
        var response = await task.RunAsync();
        response.Should().NotBeNull();
        response!.AntallAkseptert.Should().Be(1);
        response.AntallFeil.Should().Be(0);
    }
}
