using AwesomeAssertions;
using Platform.Integrations.KsKunnskap;
using System.Net;

namespace MaskinPortalen.Tests.Composition;

internal sealed class StaticTokenRequestProbe(IHttpClientFactory clients)
{
    public async Task SendAsync()
    {
        using var client = clients.CreateClient(KsApiClientNames.Default);
        using var response = await client.PostAsync(
            TestKsData.FullSyncPath,
            new StringContent(TestKsData.EmptyDepartments, System.Text.Encoding.UTF8, TestKsData.JsonMediaType));
        response.StatusCode.Should().Be(HttpStatusCode.Accepted);
    }
}
