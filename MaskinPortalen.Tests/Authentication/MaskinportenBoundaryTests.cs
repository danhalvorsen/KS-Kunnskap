using KS_Kunnskap.Composition;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Platform.Security.KsFiks;
using Platform.Integrations.KsKunnskap;
using Platform.Security.Maskinporten.Abstractions;
using MaskinPortalen.Tests.Composition;
using System.Net;
using Xunit;

namespace MaskinPortalen.Tests.Authentication;

public sealed class MaskinportenBoundaryTests
{
    [Theory]
    [InlineData("not-a-jwt")]
    [InlineData("eyJhbGciOiJSUzI1NiJ9.eyJpc3MiOiJodHRwczovL3Rlc3QubWFza2lucG9ydGVuLm5vLyIsInNjb3BlIjoia3M6ZmlrcyIsImV4cCI6MX0.c2ln")]
    public Task InvalidTokenIsRejected(string token) => TestHost.RunAsync<TokenProbe>(services =>
    {
        services.AddKsKunnskapServices(Configuration(token));
        services.AddTransient<TokenProbe>();
    }, async probe => { await Assert.ThrowsAsync<MaskinportenTokenException>(() => probe.ReadAsync()); });

    [Fact]
    public Task ForeignOriginIsRejectedBeforeTransport() => TestHost.RunAsync<HttpProbe>(services =>
    {
        services.AddKsKunnskapServices(Configuration(TestKsData.Token));
        services.AddHttpClient(KsApiClientNames.Default).ConfigurePrimaryHttpMessageHandler(() => new NeverSend());
        services.AddTransient<HttpProbe>();
    }, async probe => { await Assert.ThrowsAsync<InvalidOperationException>(() => probe.GetAsync()); });

    [Theory]
    [InlineData("POST", 503, 1)]
    [InlineData("GET", 401, 1)]
    [InlineData("GET", 403, 1)]
    [InlineData("GET", 503, 2)]
    public Task RetryPolicyRespectsMethodAndStatus(string method, int status, int expectedCalls)
    {
        var handler = new StatusHandler((HttpStatusCode)status);
        return TestHost.RunAsync<HttpProbe>(services =>
        {
            services.AddKsKunnskapServices(Configuration(TestKsData.Token));
            services.AddHttpClient(KsApiClientNames.Default).ConfigurePrimaryHttpMessageHandler(() => handler);
            services.AddTransient<HttpProbe>();
        }, async probe =>
        {
            await probe.SendAsync(new HttpMethod(method));
            Assert.Equal(expectedCalls, handler.Calls);
        });
    }

    private static IConfiguration Configuration(string token) => new ConfigurationBuilder()
        .SetBasePath(AppContext.BaseDirectory)
        .AddJsonFile("appsettings.json").AddJsonFile("appsettings.Test.json")
        .AddInMemoryCollection(new Dictionary<string, string?>
        {
            ["Maskinporten:UseStaticToken"] = "true", ["Maskinporten:StaticAccessToken"] = token,
            ["FiksIntegration:IntegrationId"] = TestKsData.IntegrationId,
            ["FiksIntegration:IntegrationPassword"] = TestKsData.IntegrationPassword,
            ["StructureSync:FiksOrgId"] = TestKsData.OrganizationId
        }).Build();

    private sealed class TokenProbe
    {
        private readonly IMaskinportenTokenProvider provider;
        public TokenProbe(IMaskinportenTokenProvider provider) => this.provider = provider;
        public Task<string> ReadAsync() => provider.GetAccessTokenAsync(KsFiksScopes.Fiks);
    }

    private sealed class HttpProbe
    {
        private readonly IHttpClientFactory factory;
        public HttpProbe(IHttpClientFactory factory) => this.factory = factory;
        public async Task GetAsync()
        {
            using var client = factory.CreateClient(KsApiClientNames.Default);
            using var response = await client.GetAsync("https://foreign.invalid/");
        }
        public async Task SendAsync(HttpMethod method)
        {
            using var client = factory.CreateClient(KsApiClientNames.Default);
            using var request = new HttpRequestMessage(method, KsServiceEnvironment.Test.Api);
            using var response = await client.SendAsync(request);
        }
    }

    private sealed class NeverSend : HttpMessageHandler
    {
        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
            => throw new Exception("Transport must not be reached.");
    }

    private sealed class StatusHandler(HttpStatusCode firstStatus) : HttpMessageHandler
    {
        public int Calls { get; private set; }
        protected override Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
        {
            Calls++;
            return Task.FromResult(new HttpResponseMessage(Calls == 1 ? firstStatus : HttpStatusCode.OK) { RequestMessage = request });
        }
    }
}
