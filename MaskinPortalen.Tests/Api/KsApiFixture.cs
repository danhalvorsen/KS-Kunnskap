using MaskinPortalen.Tests.TestApi;
using MaskinPortalen.Tests.TestApi.Departments;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Mvc.Testing;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;

namespace MaskinPortalen.Tests.Api;

public sealed class KsApiFixture : WebApplicationFactory<TestApiAssemblyMarker>
{
    public KsRequestCapture Capture { get; } = new();

    protected override void ConfigureWebHost(IWebHostBuilder builder)
    {
        builder.ConfigureServices(services =>
        {
            services.RemoveAll<KsRequestCapture>();
            services.AddSingleton(Capture);
        });
    }

    public HttpMessageHandler CreatePrimaryHandler()
    {
        using var client = CreateClient();
        return Server.CreateHandler();
    }
}
