using Platform.Security.KsFiks;
using AwesomeAssertions;
using KS_Kunnskap.Composition;
using KS_Kunnskap.Configuration;
using Platform.Integrations.KsKunnskap;
using Platform.Configuration.Options;
using MaskinPortalen.Tests.Composition;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Options;
using Xunit;

namespace MaskinPortalen.Tests.Configuration;

public sealed class OptionsValidationTests
{
    [Fact]
    public async Task EmptyStaticTokenHasExplicitFailure()
    {
        var configuration = CreateConfiguration(new Dictionary<string, string?>
        {
            ["Maskinporten:StaticAccessToken"] = string.Empty,
            ["StructureSync:FiksOrgId"] = TestKsData.OrganizationId
        });
        Func<Task> start = () => TestHost.StartApplicationAsync(configuration);
        (await start.Should().ThrowAsync<OptionsValidationException>())
            .Which.Failures.Should().Contain("StaticAccessToken: A static access token is required when static token mode is enabled.");
    }

    [Fact]
    public async Task InvalidApiUrlHasExplicitFailure()
    {
        var configuration = new ConfigurationBuilder().AddInMemoryCollection(
            new Dictionary<string, string?> { ["KsKunnskapApi:BaseUrl"] = "http://api.fiks.test.ks.no/" })
            .Build();
        Func<Task> start = () => TestHost.InspectOptionsAsync<KsKunnskapApiOptions>(
            configuration,
            services => services.AddKsKunnskapApiClient(configuration),
            _ => { });
        (await start.Should().ThrowAsync<OptionsValidationException>())
            .Which.Failures.Should().Contain("BaseUrl: KS API base URL must be an absolute HTTPS URL.");
    }

    [Fact]
    public async Task InvalidStructureSyncOptionsHaveExplicitFailures()
    {
        var configuration = CreateConfiguration(new Dictionary<string, string?>
        {
            ["StructureSync:InputFilePath"] = string.Empty,
            ["StructureSync:Operation"] = "99"
        });
        Func<Task> start = () => TestHost.StartApplicationAsync(configuration);
        (await start.Should().ThrowAsync<OptionsValidationException>())
            .Which.Failures.Should().Contain(
                "FiksOrgId: StructureSync:FiksOrgId must be a non-empty GUID.",
                "InputFilePath: Structure sync input file path is required.",
                "Operation: Structure sync operation must be FullSync, Add, Update or Delete.");
    }

    [Fact]
    public void MissingEnvironmentIsReportedByPreflight()
    {
        var configuration = new ConfigurationBuilder().AddInMemoryCollection(
            new Dictionary<string, string?> { ["StructureSync:InputFilePath"] = "structure-sync.json" })
            .Build();

        KsKunnskapConfigurationPreflight.Validate(configuration)
            .Should().Contain("Maskinporten: Maskinporten is missing value: ");
    }

    [Fact]
    public async Task InvalidFiksCredentialsPreventHostStartup()
    {
        var configuration = CreateConfiguration(new Dictionary<string, string?>
        {
            ["FiksIntegration:IntegrationPassword"] = string.Empty,
            ["StructureSync:FiksOrgId"] = "00000000-0000-0000-0000-000000000001"
        });
        using var host = new HostBuilder()
            .ConfigureServices(services => services.AddKsKunnskapServices(configuration))
            .Build();

        Func<Task> start = () => host.StartAsync();
        (await start.Should().ThrowAsync<OptionsValidationException>())
            .Which.Failures.Should().Contain("IntegrationPassword: Fiks integration password is required.");
    }

    [Fact]
    public void ConfigurationPreflightAggregatesFailuresWithoutThrowing()
    {
        var configuration = new ConfigurationBuilder()
            .SetBasePath(AppContext.BaseDirectory)
            .AddJsonFile(TestConfigurationFiles.Default)
            .AddJsonFile(TestConfigurationFiles.Test)
            .Build();

        var failures = KsKunnskapConfigurationPreflight.Validate(configuration);

        failures.Should().Contain(
            "Issuer: Maskinporten issuer is required for certificate-based tokens.",
            "CertificatePath: Maskinporten PFX certificate path is required for certificate-based tokens.",
            "CertificatePassword: Maskinporten PFX password is required for certificate-based tokens.",
            "IntegrationId: Fiks integration ID is required.",
            "IntegrationPassword: Fiks integration password is required.",
            "FiksOrgId: StructureSync:FiksOrgId must be a non-empty GUID.");
    }

    [Fact]
    public void ConfigurationPreflightAcceptsCompleteSyntheticConfiguration()
    {
        var configuration = CreateConfiguration(new Dictionary<string, string?>
        {
            ["StructureSync:FiksOrgId"] = TestKsData.OrganizationId
        });

        KsKunnskapConfigurationPreflight.Validate(configuration).Should().BeEmpty();
    }

    [Fact]
    public void ConfigurationPreflightSanitizesMalformedValues()
    {
        const string malformedValue = "not-a-guid";
        var configuration = CreateConfiguration(new Dictionary<string, string?>
        {
            ["StructureSync:FiksOrgId"] = malformedValue
        });

        var failures = KsKunnskapConfigurationPreflight.Validate(configuration);

        failures.Should().Contain("StructureSync: contains a value with an invalid format.");
        failures.Should().NotContain(failure => failure.Contains(malformedValue, StringComparison.Ordinal));
    }

    [Fact]
    public void SharedConfigurationValidationUsesLibraryValidator()
    {
        var configuration = new ConfigurationBuilder().AddInMemoryCollection(
            new Dictionary<string, string?>
            {
                ["FiksIntegration:IntegrationId"] = "synthetic-id"
            })
            .Build();

        var failures = OptionsConfigurationValidation.Validate<
            Platform.Security.KsFiks.FiksIntegrationOptions,
            Platform.Security.KsFiks.FiksIntegrationOptionsValidator>(
            configuration.GetSection("FiksIntegration"));

        failures.Should().ContainSingle()
            .Which.Should().Be("IntegrationPassword: Fiks integration password is required.");
    }

    private static IConfiguration CreateConfiguration(Dictionary<string, string?> overrides)
    {
        return new ConfigurationBuilder()
            .SetBasePath(AppContext.BaseDirectory)
            .AddJsonFile(TestConfigurationFiles.Default)
            .AddJsonFile(TestConfigurationFiles.Test)
            .AddInMemoryCollection(new Dictionary<string, string?>
            {
                ["Maskinporten:UseStaticToken"] = "true",
                ["Maskinporten:StaticAccessToken"] = "synthetic-token",
                ["FiksIntegration:IntegrationId"] = "synthetic-id",
                ["FiksIntegration:IntegrationPassword"] = "synthetic-password"
            })
            .AddInMemoryCollection(overrides)
            .Build();
    }
    [Fact]
    public void KsEnvironmentValidatorChecksEndpointsAndMatchingEnvironments()
    {
        var validator = new KS_Kunnskap.Configuration.KsEnvironmentOptionsValidator();
        var test = KsServiceEnvironment.Test;

        validator.Validate(new KS_Kunnskap.Configuration.KsEnvironmentOptions
        {
            Api = test.Api,
            FiksForvaltning = test.FiksForvaltning,
            Maskinporten = test.Maskinporten
        }).IsValid.Should().BeTrue();

        var missing = validator.Validate(new KS_Kunnskap.Configuration.KsEnvironmentOptions());
        missing.Errors.Select(error => error.PropertyName)
            .Should().Contain(new[] { "Api", "FiksForvaltning", "Maskinporten" });

        var insecure = validator.Validate(new KS_Kunnskap.Configuration.KsEnvironmentOptions
        {
            Api = new Uri("http://api.fiks.test.ks.no/"),
            FiksForvaltning = test.FiksForvaltning,
            Maskinporten = test.Maskinporten
        });
        insecure.Errors.Select(error => error.PropertyName).Should().Contain("Api");

        var mixed = validator.Validate(new KS_Kunnskap.Configuration.KsEnvironmentOptions
        {
            Api = KsServiceEnvironment.Production.Api,
            FiksForvaltning = test.FiksForvaltning,
            Maskinporten = test.Maskinporten
        });
        mixed.Errors.Select(error => error.PropertyName).Should().Contain(string.Empty);

        var unknown = validator.Validate(new KS_Kunnskap.Configuration.KsEnvironmentOptions
        {
            Api = test.Api,
            FiksForvaltning = test.FiksForvaltning,
            Maskinporten = new Uri("https://unknown.example/")
        });
        unknown.Errors.Select(error => error.PropertyName).Should().Contain("Maskinporten");
    }

    [Fact]
    public void StructureSyncValidatorChecksRequiredFieldsAndOperation()
    {
        var validator = new KS_Kunnskap.Tasks.StructureSyncOptionsValidator();
        validator.Validate(new KS_Kunnskap.Tasks.StructureSyncOptions
        {
            FiksOrgId = Guid.NewGuid(),
            InputFilePath = "structure-sync.json",
            Operation = KS_Kunnskap.Tasks.DepartmentSyncOperation.FullSync
        }).IsValid.Should().BeTrue();

        var invalid = validator.Validate(new KS_Kunnskap.Tasks.StructureSyncOptions
        {
            Operation = (KS_Kunnskap.Tasks.DepartmentSyncOperation)99
        });
        invalid.Errors.Select(error => error.PropertyName)
            .Should().Contain(new[] { "FiksOrgId", "InputFilePath", "Operation" });
    }

    [Fact]
    public void MaskinportenValidatorChecksOnlyCredentialsForSelectedMode()
    {
        var validator = new Platform.Security.Maskinporten.MaskinportenOptionsValidator();

        validator.Validate(new Platform.Security.Maskinporten.MaskinportenOptions
        {
            UseStaticToken = true,
            StaticAccessToken = "synthetic-token"
        }).IsValid.Should().BeTrue();

        var missingStatic = validator.Validate(new Platform.Security.Maskinporten.MaskinportenOptions
        {
            UseStaticToken = true
        });
        missingStatic.Errors.Select(error => error.PropertyName)
            .Should().ContainSingle().Which.Should().Be("StaticAccessToken");

        validator.Validate(new Platform.Security.Maskinporten.MaskinportenOptions
        {
            Issuer = "synthetic-issuer",
            CertificatePath = "synthetic.pfx",
            CertificatePassword = "synthetic-password"
        }).IsValid.Should().BeTrue();

        var missingCertificate = validator.Validate(new Platform.Security.Maskinporten.MaskinportenOptions());
        missingCertificate.Errors.Select(error => error.PropertyName)
            .Should().Contain(new[] { "Issuer", "CertificatePath", "CertificatePassword" });
    }

    [Fact]
    public void FiksIntegrationValidatorChecksBothCredentials()
    {
        var validator = new Platform.Security.KsFiks.FiksIntegrationOptionsValidator();
        validator.Validate(new Platform.Security.KsFiks.FiksIntegrationOptions
        {
            IntegrationId = "synthetic-id",
            IntegrationPassword = "synthetic-password"
        }).IsValid.Should().BeTrue();

        var invalid = validator.Validate(new Platform.Security.KsFiks.FiksIntegrationOptions());
        invalid.Errors.Select(error => error.PropertyName)
            .Should().Contain(new[] { "IntegrationId", "IntegrationPassword" });
    }

    [Theory]
    [InlineData("")]
    [InlineData("/relative")]
    [InlineData("http://api.fiks.test.ks.no/")]
    public void KsApiValidatorRejectsMissingRelativeAndInsecureUrls(string baseUrl)
    {
        var validator = new KsKunnskapApiOptionsValidator();
        var invalid = validator.Validate(new KsKunnskapApiOptions { BaseUrl = baseUrl });
        invalid.Errors.Select(error => error.PropertyName).Should().Contain("BaseUrl");
    }

    [Fact]
    public void KsApiValidatorAcceptsAbsoluteHttpsUrl()
    {
        var validator = new KsKunnskapApiOptionsValidator();
        validator.Validate(new KsKunnskapApiOptions
        {
            BaseUrl = "https://api.fiks.test.ks.no/"
        }).IsValid.Should().BeTrue();
    }
}
