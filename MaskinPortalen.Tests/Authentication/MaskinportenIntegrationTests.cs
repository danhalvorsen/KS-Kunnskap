using AwesomeAssertions;
using KS_Kunnskap.Composition;
using KS_Kunnskap.Configuration;
using KS_Kunnskap.Tasks;
using Platform.Integrations.KsKunnskap;
using MaskinPortalen.Tests.Api;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Options;
using Platform.Security.Maskinporten;
using Platform.Security.KsFiks;
using MaskinPortalen.Tests.Composition;
using System.Net;
using System.Text.Json;
using Xunit;

namespace MaskinPortalen.Tests.Authentication;

public sealed class MaskinportenIntegrationTests(KsApiFixture fixture) : IClassFixture<KsApiFixture>
{
    private const string DevelopmentEnvironment = "Development";
    private const string ProductionEnvironment = "Production";

    [Theory]
    [InlineData(DevelopmentEnvironment, false)]
    [InlineData(TestKsData.EnvironmentTest, false)]
    [InlineData(ProductionEnvironment, true)]
    public async Task EnvironmentBindsToMatchingMaskinporten(string environment, bool isProduction)
    {
        var configuration = new ConfigurationBuilder()
            .AddConfiguration(CreateConfiguration(environment))
            .AddInMemoryCollection(new Dictionary<string, string?>
            {
                ["Maskinporten:Issuer"] = "synthetic-test-issuer",
                ["Maskinporten:CertificatePath"] = "synthetic-certificate.pfx",
                ["Maskinporten:CertificatePassword"] = "synthetic-test-password"
            })
            .Build();
        await TestHost.RunAsync<EnvironmentProbe>(services =>
        {
            services.AddKsKunnskapServices(configuration);
            services.AddTransient<EnvironmentProbe>();
        }, probe =>
        {
            var api = (isProduction ? KsServiceEnvironment.Production : KsServiceEnvironment.Test).Api.AbsoluteUri;
            probe.Maskinporten.IsProduction.Should().Be(isProduction);
            probe.Environment.Api!.AbsoluteUri.Should().Be(api);
            probe.Api.BaseUrl.Should().Be(api);
            return Task.CompletedTask;
        });
    }

    [Fact]
    public async Task StaticTokenAndIntegrationCredentialsAreAddedToOutboundRequest()
    {
        var configuration = CreateConfiguration(TestKsData.EnvironmentTest, true);
        await TestHost.RunAsync<StaticTokenRequestProbe>(services =>
        {
            services.AddKsKunnskapServices(configuration);
            services.AddHttpClient(KsApiClientNames.Default).ConfigurePrimaryHttpMessageHandler(fixture.CreatePrimaryHandler);
            services.AddTransient<StaticTokenRequestProbe>();
        }, probe => probe.SendAsync());
        fixture.Capture.Requests.TryDequeue(out var request).Should().BeTrue();
        request!.Authorization.Should().Be(TestKsData.BearerToken);
        request.IntegrationId.Should().Be(TestKsData.IntegrationId);
        request.IntegrationPassword.Should().Be(TestKsData.IntegrationPassword);
    }

    [Theory]
    [InlineData(DepartmentSyncOperation.FullSync, TestKsData.FullSyncRoute, TestKsData.EmptyDepartments)]
    [InlineData(DepartmentSyncOperation.Add, TestKsData.AddRoute, TestKsData.EmptyDepartments)]
    [InlineData(DepartmentSyncOperation.Update, TestKsData.UpdateRoute, TestKsData.EmptyDepartments)]
    [InlineData(DepartmentSyncOperation.Delete, TestKsData.DeleteRoute, TestKsData.DeletedDepartments)]
    public async Task StructureSyncPostsToGeneratedDepartmentEndpoint(
        DepartmentSyncOperation operation,
        string route,
        string payload)
    {
        var orgId = Guid.Parse(TestKsData.OrganizationId);
        var path = Path.Combine(AppContext.BaseDirectory, $"structure-sync-{Guid.NewGuid():N}.json");
        await File.WriteAllTextAsync(path, payload);

        try
        {
            var configuration = new ConfigurationBuilder()
                .AddConfiguration(CreateConfiguration(TestKsData.EnvironmentTest, true))
                .AddInMemoryCollection(new Dictionary<string, string?>
                {
                    ["StructureSync:FiksOrgId"] = orgId.ToString(),
                    ["StructureSync:Operation"] = operation.ToString(),
                    ["StructureSync:InputFilePath"] = path
                })
                .Build();
            await TestHost.RunAsync<DepartmentSyncProbe>(services =>
            {
                services.AddKsKunnskapServices(configuration);
                services.AddHttpClient(KsApiClientNames.Default).ConfigurePrimaryHttpMessageHandler(fixture.CreatePrimaryHandler);
                services.AddTransient<DepartmentSyncProbe>();
            }, probe => probe.RunAsync());
            fixture.Capture.Requests.TryDequeue(out var request).Should().BeTrue();
            request!.Method.Should().Be(HttpMethod.Post.Method);
            request.Path.Should().Be(
                $"{TestKsData.DepartmentsPath}{orgId}/avdelinger/{route}");
            request.Authorization.Should().Be(TestKsData.BearerToken);
            request.IntegrationId.Should().Be(TestKsData.IntegrationId);
            request.IntegrationPassword.Should().Be(TestKsData.IntegrationPassword);
            request.ContentType.Should().StartWith(TestKsData.JsonMediaType);
            using var document = JsonDocument.Parse(request.Body);
            document.RootElement.GetProperty(TestKsData.DepartmentProperty).GetArrayLength()
                .Should().Be(operation == DepartmentSyncOperation.Delete ? 1 : 0);
            if (operation == DepartmentSyncOperation.Delete)
            {
                document.RootElement.GetProperty(TestKsData.DepartmentProperty)[0].GetString().Should().Be(TestKsData.SyntheticId);
            }
        }
        finally
        {
            File.Delete(path);
        }
    }

    [Fact]
    public async Task MissingCertificateIsRejectedWhenStaticTokenIsNotSelected()
    {
        var configuration = CreateConfiguration(TestKsData.EnvironmentTest);
        Func<Task> start = () => TestHost.StartApplicationAsync(configuration);
        (await start.Should().ThrowAsync<OptionsValidationException>())
            .Which.Failures.Should().Contain("CertificatePath: Maskinporten PFX certificate path is required for certificate-based tokens.");
    }

    [Fact]
    public void MixedProductionAndTestEndpointsAreRejected()
    {
        var configuration = new ConfigurationBuilder()
            .AddConfiguration(CreateConfiguration(TestKsData.EnvironmentTest, true))
            .AddInMemoryCollection(new Dictionary<string, string?>
            {
                [$"{KsEnvironmentOptions.SectionName}:{nameof(KsEnvironmentOptions.Api)}"] = KsServiceEnvironment.Production.Api.AbsoluteUri
            })
            .Build();

        KsKunnskapConfigurationPreflight.Validate(configuration)
            .Should().Contain("KS API, Fiks forvaltning and Maskinporten must belong to the same environment.");
    }

    private static IConfiguration CreateConfiguration(string environment, bool useStaticToken = false)
    {
        return new ConfigurationBuilder()
            .SetBasePath(AppContext.BaseDirectory)
            .AddJsonFile(TestConfigurationFiles.Default)
            .AddJsonFile($"appsettings.{environment}.json")
            .AddInMemoryCollection(new Dictionary<string, string?>
            {
                [$"{MaskinportenOptions.SectionName}:{nameof(MaskinportenOptions.UseStaticToken)}"] = useStaticToken.ToString(),
                [$"{MaskinportenOptions.SectionName}:{nameof(MaskinportenOptions.StaticAccessToken)}"] = useStaticToken ? TestKsData.Token : null,
                [$"{FiksIntegrationOptions.SectionName}:{nameof(FiksIntegrationOptions.IntegrationId)}"] = TestKsData.IntegrationId,
                [$"{FiksIntegrationOptions.SectionName}:{nameof(FiksIntegrationOptions.IntegrationPassword)}"] = TestKsData.IntegrationPassword,
                [$"{StructureSyncOptions.SectionName}:{nameof(StructureSyncOptions.FiksOrgId)}"] = TestKsData.OrganizationId
            })
            .Build();
    }

}
