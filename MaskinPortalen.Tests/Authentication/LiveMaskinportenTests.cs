using Platform.Security.KsFiks;
using AwesomeAssertions;
using KS_Kunnskap.Composition;
using KS_Kunnskap.Configuration;
using Platform.Integrations.KsKunnskap;
using MaskinPortalen.Tests.Composition;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using System.Text.Json;
using Xunit;

namespace MaskinPortalen.Tests.Authentication;

public sealed class LiveMaskinportenTests
{
    [SkippableFact]
    public async Task LiveMaskinportenIssuesKsFiksJwt()
    {
        Skip.IfNot(
            string.Equals(
                Environment.GetEnvironmentVariable("KS_KUNNSKAP_RUN_LIVE_MASKINPORTEN_TESTS"),
                "true",
                StringComparison.OrdinalIgnoreCase),
            "Set KS_KUNNSKAP_RUN_LIVE_MASKINPORTEN_TESTS=true to call Maskinporten TEST.");

        var configuration = new ConfigurationBuilder()
            .AddKsKunnskapConfiguration(TestKsData.EnvironmentTest)
            .Build();
        var environment = configuration.GetRequiredSection(KsEnvironmentOptions.SectionName)
            .Get<KsEnvironmentOptions>();

        environment.Should().NotBeNull();
        environment!.Maskinporten.Should().Be(KsServiceEnvironment.Test.Maskinporten);
        environment.Api.Should().Be(KsServiceEnvironment.Test.Api);

        await TestHost.RunAsync<LiveTokenProbe>(services =>
        {
            services.AddKsKunnskapServices(configuration);
            services.AddTransient<LiveTokenProbe>();
        }, async probe =>
        {
            probe.Environment.Maskinporten.Should().Be(KsServiceEnvironment.Test.Maskinporten);
            probe.Options.UseStaticToken
                .Should().BeFalse("the live test must obtain a token using the configured PFX certificate");

            var token = await probe.GetTokenAsync();
            token.Should().NotBeNullOrWhiteSpace();
            var parts = token.Split('.');
            parts.Should().HaveCount(3, "Maskinporten is configured to issue JWT access tokens");

            var encodedPayload = parts[1].Replace('-', '+').Replace('_', '/');
            using var payload = JsonDocument.Parse(Convert.FromBase64String(
                encodedPayload.PadRight((encodedPayload.Length + 3) / 4 * 4, '=')));
            payload.RootElement.GetProperty("scope").GetString().Should().Contain("ks:fiks");
            payload.RootElement.GetProperty("exp").GetInt64()
                .Should().BeGreaterThan(DateTimeOffset.UtcNow.ToUnixTimeSeconds());
        });
    }
}
