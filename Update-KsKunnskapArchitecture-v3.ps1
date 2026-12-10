#requires -Version 7.2
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High', PositionalBinding = $false)]
param(
    [string]$RepositoryRoot = (Get-Location).Path,
    [switch]$Apply
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath($RepositoryRoot)
$utf8 = [Text.UTF8Encoding]::new($false)
$oldDirs = @('MaskinPortalen', 'Libraries/Libraries')
$projectNames = @('Platform.Configuration.Options','Platform.Security.Maskinporten.Abstractions',
    'Platform.Security.Maskinporten','Platform.Security.Maskinporten.Ks','Platform.Security.KsFiks','Platform.Integrations.KsKunnskap')
$files = [ordered]@{}
$updates = [ordered]@{}
$expected = [ordered]@{}
$files['Libraries/Platform.Configuration.Options/FluentOptionsValidation.cs'] = @'
using FluentValidation;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Microsoft.Extensions.Options;

namespace Platform.Configuration.Options;

public sealed class FluentOptionsValidation<TOptions>(IValidator<TOptions> validator)
    : IValidateOptions<TOptions> where TOptions : class
{
    public ValidateOptionsResult Validate(string? name, TOptions options)
    {
        var result = validator.Validate(options);
        return result.IsValid
            ? ValidateOptionsResult.Success
            : ValidateOptionsResult.Fail(result.Errors.Select(error =>
                string.IsNullOrWhiteSpace(error.PropertyName)
                    ? error.ErrorMessage
                    : $"{error.PropertyName}: {error.ErrorMessage}"));
    }
}

public static class FluentOptionsValidationExtensions
{
    public static IServiceCollection AddValidatedOptions<TOptions, TValidator>(
        this IServiceCollection services,
        IConfigurationSection configurationSection)
        where TOptions : class
        where TValidator : class, IValidator<TOptions>
    {
        ArgumentNullException.ThrowIfNull(services);
        ArgumentNullException.ThrowIfNull(configurationSection);

        services
            .AddOptions<TOptions>()
            .Bind(configurationSection)
            .ValidateOnStart();
        services.AddFluentOptionsValidation<TOptions, TValidator>();

        return services;
    }

    public static IServiceCollection AddFluentOptionsValidation<TOptions, TValidator>(
        this IServiceCollection services)
        where TOptions : class
        where TValidator : class, IValidator<TOptions>
    {
        ArgumentNullException.ThrowIfNull(services);

        services.TryAddSingleton<IValidator<TOptions>, TValidator>();
        services.TryAddEnumerable(
            ServiceDescriptor.Singleton<IValidateOptions<TOptions>, FluentOptionsValidation<TOptions>>());

        return services;
    }
}
'@
$files['Libraries/Platform.Configuration.Options/OptionsConfigurationValidation.cs'] = @'
using FluentValidation;
using Microsoft.Extensions.Configuration;

namespace Platform.Configuration.Options;

public static class OptionsConfigurationValidation
{
    public static IReadOnlyList<string> Validate<TOptions, TValidator>(
        IConfigurationSection configurationSection,
        Action<TOptions>? configure = null)
        where TOptions : class, new()
        where TValidator : IValidator<TOptions>, new()
    {
        ArgumentNullException.ThrowIfNull(configurationSection);

        var failures = new List<string>();
        TOptions options;

        try
        {
            options = configurationSection.Get<TOptions>() ?? new TOptions();
        }
        catch (InvalidOperationException)
        {
            failures.Add($"{configurationSection.Path}: contains a value with an invalid format.");
            options = new TOptions();
        }

        configure?.Invoke(options);

        foreach (var error in new TValidator().Validate(options).Errors)
        {
            failures.Add(string.IsNullOrWhiteSpace(error.PropertyName)
                ? error.ErrorMessage
                : $"{error.PropertyName}: {error.ErrorMessage}");
        }

        return failures;
    }
}
'@
$files['Libraries/Platform.Security.Maskinporten/Configuration/MaskinportenOptions.cs'] = @'
namespace Platform.Security.Maskinporten;

public sealed class MaskinportenOptions
{
    public const string SectionName = "Maskinporten";

    public bool UseStaticToken { get; set; }

    public bool IsProduction { get; set; }

    public string Issuer { get; set; } = string.Empty;

    public string CertificatePath { get; set; } = string.Empty;

    public string CertificatePassword { get; set; } = string.Empty;

    public string? StaticAccessToken { get; set; }
}
'@
$files['Libraries/Platform.Security.Maskinporten/Configuration/MaskinportenOptionsValidator.cs'] = @'
using FluentValidation;

namespace Platform.Security.Maskinporten;

public sealed class MaskinportenOptionsValidator : AbstractValidator<MaskinportenOptions>
{
    public MaskinportenOptionsValidator()
    {
        RuleFor(options => options.StaticAccessToken)
            .NotEmpty().WithMessage("A static access token is required when static token mode is enabled.")
            .When(options => options.UseStaticToken);

        RuleFor(options => options.Issuer)
            .NotEmpty().WithMessage("Maskinporten issuer is required for certificate-based tokens.")
            .When(options => !options.UseStaticToken);

        RuleFor(options => options.CertificatePath)
            .NotEmpty().WithMessage("Maskinporten PFX certificate path is required for certificate-based tokens.")
            .When(options => !options.UseStaticToken);

        RuleFor(options => options.CertificatePassword)
            .NotEmpty().WithMessage("Maskinporten PFX password is required for certificate-based tokens.")
            .When(options => !options.UseStaticToken);
    }
}
'@
$files['Libraries/Platform.Security.Maskinporten.Abstractions/IMaskinportenEnvironment.cs'] = @'
namespace Platform.Security.Maskinporten.Abstractions;

public interface IMaskinportenEnvironment
{
    Uri Endpoint { get; }
}
'@
$files['Libraries/Platform.Security.Maskinporten.Abstractions/IMaskinportenTokenProvider.cs'] = @'
namespace Platform.Security.Maskinporten.Abstractions;

public interface IMaskinportenTokenProvider
{
    Task<string> GetAccessTokenAsync(string scope, CancellationToken cancellationToken = default);
}
'@
$files['Libraries/Platform.Security.Maskinporten.Abstractions/MaskinportenTokenException.cs'] = @'
namespace Platform.Security.Maskinporten.Abstractions;

public sealed class MaskinportenTokenException(string message) : Exception(message);
'@
$files['Libraries/Platform.Security.Maskinporten.Abstractions/MaskinportenEndpoints.cs'] = @'
namespace Platform.Security.Maskinporten.Abstractions;

public static class MaskinportenEndpoints
{
    public static Uri Test { get; } = new("https://test.maskinporten.no/");
    public static Uri Production { get; } = new("https://maskinporten.no/");
}
'@
$files['Libraries/Platform.Security.Maskinporten/Authentication/IMaskinportenTokenSource.cs'] = @'
namespace Platform.Security.Maskinporten;

// Infrastructure port: implemented by the selected token acquisition adapter.
public interface IMaskinportenTokenSource
{
    Task<string> AcquireAsync(string scope, CancellationToken cancellationToken);
}
'@
$files['Libraries/Platform.Security.Maskinporten/Authentication/MaskinportenTokenProvider.cs'] = @'
using Microsoft.Extensions.Options;
using Platform.Security.Maskinporten.Abstractions;

namespace Platform.Security.Maskinporten;

internal sealed class MaskinportenTokenProvider(
    IOptions<MaskinportenOptions> options,
    IMaskinportenTokenSource source,
    IMaskinportenEnvironment environment,
    TimeProvider clock) : IMaskinportenTokenProvider
{
    public async Task<string> GetAccessTokenAsync(string scope, CancellationToken cancellationToken = default)
    {
        ArgumentException.ThrowIfNullOrWhiteSpace(scope);
        cancellationToken.ThrowIfCancellationRequested();
        if (environment.Endpoint != MaskinportenEndpoints.Test && environment.Endpoint != MaskinportenEndpoints.Production)
            throw new MaskinportenTokenException("Unsupported Maskinporten environment.");
        var token = options.Value.UseStaticToken
            ? options.Value.StaticAccessToken!
            : await source.AcquireAsync(scope, cancellationToken).ConfigureAwait(false);
        cancellationToken.ThrowIfCancellationRequested();
        MaskinportenTokenChecks.EnsureUsable(token, scope, environment.Endpoint, clock.GetUtcNow());
        return token;
    }
}
'@
$files['Libraries/Platform.Security.Maskinporten/Authentication/MaskinportenTokenChecks.cs'] = @'
using System.Text.Json;
using Platform.Security.Maskinporten.Abstractions;

namespace Platform.Security.Maskinporten;

// Outbound sanity checks only. Signature/audience verification belongs to the receiving API.
internal static class MaskinportenTokenChecks
{
    public static void EnsureUsable(string token, string requestedScope, Uri issuer, DateTimeOffset now)
    {
        if (string.IsNullOrWhiteSpace(token))
            throw new MaskinportenTokenException("Maskinporten returned an empty access token.");
        try
        {
            var parts = token.Split('.');
            if (parts.Length != 3 || parts.Any(string.IsNullOrEmpty))
                throw Invalid();
            using var header = JsonDocument.Parse(Decode(parts[0]));
            using var payload = JsonDocument.Parse(Decode(parts[1]));
            if (!header.RootElement.TryGetProperty("alg", out var algorithm)
                || string.IsNullOrWhiteSpace(algorithm.GetString())
                || string.Equals(algorithm.GetString(), "none", StringComparison.OrdinalIgnoreCase))
                throw Invalid();
            var claims = payload.RootElement;
            if (!Uri.TryCreate(claims.GetProperty("iss").GetString(), UriKind.Absolute, out var actualIssuer)
                || actualIssuer != issuer
                || claims.GetProperty("exp").GetInt64() <= now.ToUnixTimeSeconds())
                throw Invalid();
            var granted = (claims.GetProperty("scope").GetString() ?? string.Empty)
                .Split(' ', StringSplitOptions.RemoveEmptyEntries).ToHashSet(StringComparer.Ordinal);
            if (!requestedScope.Split(' ', StringSplitOptions.RemoveEmptyEntries).All(granted.Contains))
                throw Invalid();
            if (claims.TryGetProperty("nbf", out var notBefore) && notBefore.GetInt64() > now.ToUnixTimeSeconds())
                throw Invalid();
        }
        catch (Exception error) when (error is JsonException or FormatException or InvalidOperationException or KeyNotFoundException or OverflowException)
        {
            throw Invalid();
        }
    }

    private static byte[] Decode(string value)
    {
        var normalized = value.Replace('-', '+').Replace('_', '/');
        return Convert.FromBase64String(normalized.PadRight((normalized.Length + 3) / 4 * 4, '='));
    }

    private static MaskinportenTokenException Invalid() =>
        new("Maskinporten access token has invalid format, issuer, validity period or scope.");
}
'@
$files['Libraries/Platform.Security.Maskinporten/Configuration/MaskinportenEnvironmentConfiguration.cs'] = @'
using Microsoft.Extensions.Options;
using Platform.Security.Maskinporten.Abstractions;

namespace Platform.Security.Maskinporten;

internal sealed class MaskinportenEnvironmentConfiguration(IMaskinportenEnvironment environment)
    : IConfigureOptions<MaskinportenOptions>
{
    public void Configure(MaskinportenOptions options)
    {
        if (environment.Endpoint == MaskinportenEndpoints.Production)
            options.IsProduction = true;
        else if (environment.Endpoint == MaskinportenEndpoints.Test)
            options.IsProduction = false;
        // Unknown environments are rejected by application environment validation and the token adapter.
    }
}
'@
$files['Libraries/Platform.Security.Maskinporten/Composition/ServiceCollectionExtensions.cs'] = @'
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Microsoft.Extensions.Options;
using Platform.Configuration.Options;
using Platform.Security.Maskinporten.Abstractions;

namespace Platform.Security.Maskinporten;

public static class ServiceCollectionExtensions
{
    public static IServiceCollection AddMaskinporten(this IServiceCollection services, IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(services);
        ArgumentNullException.ThrowIfNull(configuration);
        services.AddValidatedOptions<MaskinportenOptions, MaskinportenOptionsValidator>(
            configuration.GetSection(MaskinportenOptions.SectionName));
        services.TryAddEnumerable(ServiceDescriptor.Singleton<IConfigureOptions<MaskinportenOptions>, MaskinportenEnvironmentConfiguration>());
        services.TryAddSingleton<TimeProvider>(TimeProvider.System);
        services.TryAddSingleton<IMaskinportenTokenProvider, MaskinportenTokenProvider>();
        return services;
    }
}
'@
$files['Libraries/Platform.Security.Maskinporten.Ks/Authentication/KsMaskinportenTokenSource.cs'] = @'
using Ks.Fiks.Maskinporten.Client;
using Microsoft.Extensions.Options;
using Platform.Security.Maskinporten.Abstractions;
using System.Security.Cryptography.X509Certificates;

namespace Platform.Security.Maskinporten.Ks;

internal sealed class KsMaskinportenTokenSource(
    IOptions<MaskinportenOptions> options,
    IMaskinportenEnvironment environment,
    IHttpClientFactory clients) : IMaskinportenTokenSource, IDisposable
{
    private readonly SemaphoreSlim gate = new(1, 1);
    private MaskinportenClient? client;
    private HttpClient? http;
    private X509Certificate2? certificate;

    public async Task<string> AcquireAsync(string scope, CancellationToken cancellationToken)
    {
        await gate.WaitAsync(cancellationToken).ConfigureAwait(false);
        try
        {
            cancellationToken.ThrowIfCancellationRequested();
            var sdk = client ??= CreateClient();
            // The SDK owns token caching and does not accept a CancellationToken.
            // Do not abandon an in-flight exchange or release the gate while it is running.
            var result = await sdk.GetAccessToken(scope).ConfigureAwait(false);
            cancellationToken.ThrowIfCancellationRequested();
            return result.Token;
        }
        catch (OperationCanceledException) when (cancellationToken.IsCancellationRequested) { throw; }
        catch (Exception exception) when (exception is not OutOfMemoryException)
        {
            cancellationToken.ThrowIfCancellationRequested();
            // Never propagate vendor response bodies, credentials or token contents.
            throw new MaskinportenTokenException("Maskinporten token acquisition failed.");
        }
        finally { gate.Release(); }
    }

    private MaskinportenClient CreateClient()
    {
        var settings = options.Value;
        var endpoint = environment.Endpoint;
        if (endpoint != MaskinportenEndpoints.Test && endpoint != MaskinportenEndpoints.Production)
            throw new MaskinportenTokenException("Unsupported Maskinporten environment.");
        var loaded = X509CertificateLoader.LoadPkcs12FromFile(settings.CertificatePath,
            settings.CertificatePassword, X509KeyStorageFlags.EphemeralKeySet);
        HttpClient? transport = null;
        try
        {
            if (!loaded.HasPrivateKey) throw new MaskinportenTokenException("Maskinporten certificate has no private key.");
            var configuration = endpoint == MaskinportenEndpoints.Production
                ? MaskinportenClientConfigurationFactory.CreateProdConfiguration(settings.Issuer, loaded)
                : MaskinportenClientConfigurationFactory.CreateTestConfiguration(settings.Issuer, loaded);
            transport = clients.CreateClient(KsMaskinportenHttpClient.Name);
            var sdk = new MaskinportenClient(configuration, transport);
            certificate = loaded;
            http = transport;
            return sdk;
        }
        catch
        {
            transport?.Dispose();
            loaded.Dispose();
            throw;
        }
    }

    public void Dispose()
    {
        http?.Dispose();
        certificate?.Dispose();
        gate.Dispose();
    }
}
'@
$files['Libraries/Platform.Security.Maskinporten.Ks/Composition/ServiceCollectionExtensions.cs'] = @'
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;

namespace Platform.Security.Maskinporten.Ks;

internal static class KsMaskinportenHttpClient
{
    public const string Name = "Maskinporten.Ks.Token";
}

public static class ServiceCollectionExtensions
{
    public static IServiceCollection AddKsMaskinportenAdapter(this IServiceCollection services)
    {
        ArgumentNullException.ThrowIfNull(services);
        services.AddHttpClient(KsMaskinportenHttpClient.Name, client => client.Timeout = TimeSpan.FromSeconds(30))
            .ConfigurePrimaryHttpMessageHandler(() => new SocketsHttpHandler
            {
                AllowAutoRedirect = false,
                UseCookies = false,
                PooledConnectionLifetime = TimeSpan.FromMinutes(5)
            })
            .RedactLoggedHeaders(_ => true);
        services.TryAddSingleton<IMaskinportenTokenSource, KsMaskinportenTokenSource>();
        return services;
    }
}
'@
$files['Libraries/Platform.Security.KsFiks/Configuration/FiksIntegrationOptions.cs'] = @'
namespace Platform.Security.KsFiks;

public sealed class FiksIntegrationOptions
{
    public const string SectionName = "FiksIntegration";

    public string IntegrationId { get; set; } = string.Empty;

    public string IntegrationPassword { get; set; } = string.Empty;
}
'@
$files['Libraries/Platform.Security.KsFiks/Configuration/FiksIntegrationOptionsValidator.cs'] = @'
using FluentValidation;

namespace Platform.Security.KsFiks;

public sealed class FiksIntegrationOptionsValidator : AbstractValidator<FiksIntegrationOptions>
{
    public FiksIntegrationOptionsValidator()
    {
        RuleFor(options => options.IntegrationId)
            .NotEmpty().WithMessage("Fiks integration ID is required.");

        RuleFor(options => options.IntegrationPassword)
            .NotEmpty().WithMessage("Fiks integration password is required.");
    }
}
'@
$files['Libraries/Platform.Security.KsFiks/Authorization/FiksIntegrationCredentialsProvider.cs'] = @'
using Microsoft.Extensions.Options;

namespace Platform.Security.KsFiks;

internal sealed class FiksIntegrationCredentialsProvider(IOptions<FiksIntegrationOptions> options)
    : IFiksIntegrationCredentialsProvider
{
    public string IntegrationId => options.Value.IntegrationId;

    public string IntegrationPassword => options.Value.IntegrationPassword;
}
'@
$files['Libraries/Platform.Security.KsFiks/Authorization/IFiksIntegrationCredentialsProvider.cs'] = @'
namespace Platform.Security.KsFiks;

internal interface IFiksIntegrationCredentialsProvider
{
    string IntegrationId { get; }
    string IntegrationPassword { get; }
}
'@
$files['Libraries/Platform.Security.KsFiks/Protocol/KsRequestHeaders.cs'] = @'
namespace Platform.Security.KsFiks;

public static class KsRequestHeaders
{
    public const string IntegrationId = "IntegrasjonId";
    public const string IntegrationPassword = "IntegrasjonPassord";
}
'@
$files['Libraries/Platform.Security.KsFiks/Configuration/KsServiceEnvironment.cs'] = @'
using Platform.Security.Maskinporten.Abstractions;

namespace Platform.Security.KsFiks;

public sealed record KsServiceEnvironment(Uri Maskinporten, Uri Api, Uri FiksForvaltning)
{
    public static KsServiceEnvironment Test { get; } = new(
        MaskinportenEndpoints.Test,
        new Uri("https://api.fiks.test.ks.no/"),
        new Uri("https://forvaltning.fiks.test.ks.no/"));

    public static KsServiceEnvironment Production { get; } = new(
        MaskinportenEndpoints.Production,
        new Uri("https://api.fiks.ks.no/"),
        new Uri("https://forvaltning.fiks.ks.no/"));

    public static KsServiceEnvironment? ForMaskinporten(Uri endpoint)
    {
        return endpoint == Test.Maskinporten ? Test
            : endpoint == Production.Maskinporten ? Production
            : null;
    }
}
'@
$files['Libraries/Platform.Security.KsFiks/Protocol/KsFiksScopes.cs'] = @'
namespace Platform.Security.KsFiks;

public static class KsFiksScopes
{
    public const string Fiks = "ks:fiks";
}
'@
$files['Libraries/Platform.Security.KsFiks/Authentication/KsFiksAuthenticationHandler.cs'] = @'
using Platform.Security.Maskinporten.Abstractions;
using System.Net.Http.Headers;

namespace Platform.Security.KsFiks;

internal sealed class KsFiksAuthenticationHandler(
    IMaskinportenTokenProvider tokens,
    IMaskinportenEnvironment environment,
    IFiksIntegrationCredentialsProvider credentials) : DelegatingHandler
{
    protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
    {
        var target = KsServiceEnvironment.ForMaskinporten(environment.Endpoint)?.Api;
        var uri = request.RequestUri;
        if (target is null || uri is not { IsAbsoluteUri: true }
            || uri.Scheme != Uri.UriSchemeHttps || uri.IdnHost != target.IdnHost
            || uri.Port != target.Port || !string.IsNullOrEmpty(uri.UserInfo))
            throw new InvalidOperationException("KS Fiks request target is outside the selected API environment.");
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer",
            await tokens.GetAccessTokenAsync(KsFiksScopes.Fiks, cancellationToken).ConfigureAwait(false));
        SetHeader(request, KsRequestHeaders.IntegrationId, credentials.IntegrationId);
        SetHeader(request, KsRequestHeaders.IntegrationPassword, credentials.IntegrationPassword);
        return await base.SendAsync(request, cancellationToken).ConfigureAwait(false);
    }

    private static void SetHeader(HttpRequestMessage request, string name, string value)
    {
        request.Headers.Remove(name);
        if (value.Any(char.IsControl) || !request.Headers.TryAddWithoutValidation(name, value))
            throw new InvalidOperationException("Invalid KS Fiks integration header.");
    }
}
'@
$files['Libraries/Platform.Security.KsFiks/Composition/ConfigurationExtensions.cs'] = @'
using Microsoft.Extensions.Configuration;

namespace Platform.Security.KsFiks;

public static class ConfigurationExtensions
{
    public static IConfigurationSection GetFiksIntegrationSection(this IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(configuration);
        return configuration.GetSection(FiksIntegrationOptions.SectionName);
    }
}
'@
$files['Libraries/Platform.Security.KsFiks/Composition/ServiceCollectionExtensions.cs'] = @'
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.DependencyInjection.Extensions;
using Platform.Configuration.Options;

namespace Platform.Security.KsFiks;

public static class ServiceCollectionExtensions
{
    public static IServiceCollection AddKsFiks(this IServiceCollection services, IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(services);
        ArgumentNullException.ThrowIfNull(configuration);
        services.AddValidatedOptions<FiksIntegrationOptions, FiksIntegrationOptionsValidator>(
            configuration.GetFiksIntegrationSection());
        services.TryAddSingleton<IFiksIntegrationCredentialsProvider, FiksIntegrationCredentialsProvider>();
        services.TryAddTransient<KsFiksAuthenticationHandler>();
        return services;
    }

    public static IHttpClientBuilder AddKsFiksAuthentication(this IHttpClientBuilder builder)
    {
        ArgumentNullException.ThrowIfNull(builder);
        return builder.AddHttpMessageHandler<KsFiksAuthenticationHandler>();
    }
}
'@
$files['Libraries/Platform.Integrations.KsKunnskap/OpenAPI/ConfiguredKsKunnskapApiClient.cs'] = @'
using Libraries.OpenAPI.Generated;
using Microsoft.Extensions.Options;
using Microsoft.Kiota.Abstractions.Authentication;
using Microsoft.Kiota.Http.HttpClientLibrary;

namespace Platform.Integrations.KsKunnskap;

internal sealed class ConfiguredKsKunnskapApiClient : KsKunnskapApiClient
{
    public ConfiguredKsKunnskapApiClient(
        IHttpClientFactory httpClientFactory,
        IOptions<KsKunnskapApiOptions> options)
        : base(CreateAdapter(httpClientFactory, options.Value))
    {
    }

    private static HttpClientRequestAdapter CreateAdapter(
        IHttpClientFactory httpClientFactory,
        KsKunnskapApiOptions options)
    {
        return new HttpClientRequestAdapter(
            new AnonymousAuthenticationProvider(),
            httpClient: httpClientFactory.CreateClient(ServiceCollectionExtensions.HttpClientName))
        {
            BaseUrl = options.BaseUrl.TrimEnd('/')
        };
    }
}
'@
$files['Libraries/Platform.Integrations.KsKunnskap/OpenAPI/KsApiClientNames.cs'] = @'
namespace Platform.Integrations.KsKunnskap;

public static class KsApiClientNames
{
    public const string Default = "KsKunnskapApi";
}
'@
$files['Libraries/Platform.Integrations.KsKunnskap/OpenAPI/KsKunnskapApiOptions.cs'] = @'
namespace Platform.Integrations.KsKunnskap;

public sealed class KsKunnskapApiOptions
{
    public const string SectionName = "KsKunnskapApi";

    public string BaseUrl { get; set; } = string.Empty;
}
'@
$files['Libraries/Platform.Integrations.KsKunnskap/OpenAPI/KsKunnskapApiOptionsValidator.cs'] = @'
using FluentValidation;

namespace Platform.Integrations.KsKunnskap;

public sealed class KsKunnskapApiOptionsValidator : AbstractValidator<KsKunnskapApiOptions>
{
    public KsKunnskapApiOptionsValidator()
    {
        RuleFor(options => options.BaseUrl)
            .Cascade(CascadeMode.Stop)
            .NotEmpty().WithMessage("KS API base URL is required.")
            .Must(url => Uri.TryCreate(url, UriKind.Absolute, out var uri)
                && uri.Scheme == Uri.UriSchemeHttps)
            .WithMessage("KS API base URL must be an absolute HTTPS URL.");
    }
}
'@
$files['Libraries/Platform.Integrations.KsKunnskap/OpenAPI/KsKunnskapHttpClientConfiguration.cs'] = @'
using Microsoft.Extensions.Http;
using Microsoft.Extensions.Options;

namespace Platform.Integrations.KsKunnskap;

internal sealed class KsKunnskapHttpClientConfiguration(IOptions<KsKunnskapApiOptions> options)
    : IConfigureNamedOptions<HttpClientFactoryOptions>
{
    public void Configure(string? name, HttpClientFactoryOptions factoryOptions)
    {
        if (name == ServiceCollectionExtensions.HttpClientName)
        {
            factoryOptions.HttpClientActions.Add(client =>
                client.BaseAddress = new Uri(options.Value.BaseUrl, UriKind.Absolute));
        }
    }

    public void Configure(HttpClientFactoryOptions factoryOptions)
    {
        Configure(Microsoft.Extensions.Options.Options.DefaultName, factoryOptions);
    }
}
'@
$files['Libraries/Platform.Integrations.KsKunnskap/Composition/ServiceCollectionExtensions.cs'] = @'
using Libraries.OpenAPI.Generated;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Http;
using Microsoft.Extensions.Http.Resilience;
using Microsoft.Extensions.Options;
using Platform.Configuration.Options;
using Platform.Security.KsFiks;

namespace Platform.Integrations.KsKunnskap;

public static class ServiceCollectionExtensions
{
    internal const string HttpClientName = KsApiClientNames.Default;

    public static IServiceCollection AddKsKunnskapApiClient(this IServiceCollection services, IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(services);
        ArgumentNullException.ThrowIfNull(configuration);
        services.AddValidatedOptions<KsKunnskapApiOptions, KsKunnskapApiOptionsValidator>(
            configuration.GetSection(KsKunnskapApiOptions.SectionName));
        services.AddSingleton<IConfigureOptions<HttpClientFactoryOptions>, KsKunnskapHttpClientConfiguration>();
        services.AddHttpClient(HttpClientName, client => client.Timeout = Timeout.InfiniteTimeSpan)
            .ConfigurePrimaryHttpMessageHandler(() => new SocketsHttpHandler
            {
                AllowAutoRedirect = false,
                UseCookies = false,
                PooledConnectionLifetime = TimeSpan.FromMinutes(5)
            })
            .RedactLoggedHeaders(_ => true)
            .AddKsFiksAuthentication()
            .AddStandardResilienceHandler(options =>
            {
                options.Retry.DisableFor(HttpMethod.Post, HttpMethod.Put, HttpMethod.Patch,
                    HttpMethod.Delete, HttpMethod.Connect, HttpMethod.Head, HttpMethod.Options, HttpMethod.Trace);
                options.Retry.MaxRetryAttempts = 2;
                options.Retry.UseJitter = true;
            });
        services.AddTransient<KsKunnskapApiClient, ConfiguredKsKunnskapApiClient>();
        return services;
    }
}
'@
$files['MaskinPortalen.Tests/Authentication/MaskinportenBoundaryTests.cs'] = @'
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
'@
$files['Libraries/Platform.Security.Maskinporten.Ks/README.md'] = @'
# Maskinporten configuration

The console application loads `appsettings.json` followed by
`appsettings.Development.json`, `appsettings.Test.json`, or
`appsettings.Production.json` according to `DOTNET_ENVIRONMENT` (default:
`Production`). Development and Test use Maskinporten TEST; Production uses
Maskinporten PROD. The API and Fiks endpoints must match the Maskinporten
environment. See the [Maskinporten client](https://www.nuget.org/packages/KS.Fiks.Maskinporten.Client).

Copy `KS-Kunnskap/Configuration/appsettings.Local.example.json` to
`KS-Kunnskap/Configuration/appsettings.Local.json` and configure the selected
environment's Maskinporten credentials, Fiks credentials, and organization
GUID there. The local file is loaded after the environment-specific JSON file
and is excluded from source control. Never add real credentials to a committed
appsettings file.

For explicitly configured static-token mode, set `Maskinporten:UseStaticToken`
to `true` and configure `Maskinporten:StaticAccessToken` in
`appsettings.Local.json` instead of the issuer/PFX settings. The access token
must be issued for the matching environment with
scope `ks:fiks`. Static tokens expire; the default PFX-backed Maskinporten
mode refreshes tokens using the client library. Never commit certificates,
passwords, tokens, or real production data to test environments.

## Live Maskinporten TEST integration test

The xUnit test `LiveMaskinportenIssuesKsFiksJwt` checks the real PFX signing
and token exchange against `https://test.maskinporten.no/`. It does **not**
send data to the KS API and does not print the token. It skips during ordinary
test runs. To run it, configure the TEST issuer, certificate path and PFX
password in `appsettings.Local.json`, and set
`KS_KUNNSKAP_RUN_LIVE_MASKINPORTEN_TESTS=true`. Then run
`dotnet test MaskinPortalen.Tests/MaskinPortalen.Tests.csproj --filter FullyQualifiedName~LiveMaskinportenIssuesKsFiksJwt`.
The test always loads `appsettings.Test.json`, refuses static-token mode, and
checks that the issued JWT contains the `ks:fiks` scope and a future expiry.
Use only a TEST Maskinporten client and TEST PFX for this test; no Fiks
integration ID or KS API access is needed for token acquisition.

The KS adapter is the only direct consumer of the KS NuGet package. Static and acquired JWTs are checked for issuer, expiry and scope before transmission. These are outbound sanity checks, not signature verification.
'@
$files['Documentation/Architecture/Maskinporten-Migration.md'] = @'
# Maskinporten / KS Fiks architecture

- Platform.Security.Maskinporten.Abstractions: application-facing token port and environment contract.
- Platform.Security.Maskinporten: options, startup validation, provider and outbound token checks.
- Platform.Security.Maskinporten.Ks: vendor adapter, certificate ownership, named token HTTP transport, SDK caching.
- Platform.Security.KsFiks: reusable outbound authentication, Fiks integration credentials, protocol constants, environment mapping and origin guard. KS enforces access permissions on the server.
- Platform.Integrations.KsKunnskap: generated Kiota SDK and named API transport with GET retry only among the supported API methods.
- Platform.Configuration.Options: shared FluentValidation options pipeline.

The application is the composition root. Only the vendor adapter directly references KS.Fiks.Maskinporten.Client. Generated Kiota namespaces remain unchanged. No automatic retries are applied to token exchange or synchronization writes. HTTP redirects are disabled on both clients. No JWT signing or token cache is implemented by application code. Token checks are not signature verification. The vendor SDK does not expose cancellation for token exchange; transport timeout bounds the exchange and cancellation is observed before/after it. Certificate rotation requires process restart. Existing config section names and local secrets are not changed.
'@
$updates['KS-Kunnskap/Composition/ServiceCollectionExtensions.cs'] = @'
using Platform.Security.KsFiks;
using Platform.Security.Maskinporten.Ks;
using Platform.Security.Maskinporten.Abstractions;
using KS_Kunnskap.Configuration;
using KS_Kunnskap.Tasks;
using Platform.Integrations.KsKunnskap;
using Libraries.OpenAPI.Generated.Models;
using Platform.Configuration.Options;
using Platform.Security.Maskinporten;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Options;

namespace KS_Kunnskap.Composition;

public static class ServiceCollectionExtensions
{
    public static IServiceCollection AddKsKunnskapServices(
        this IServiceCollection services,
        IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(services);
        ArgumentNullException.ThrowIfNull(configuration);

        services.AddValidatedOptions<KsEnvironmentOptions, KsEnvironmentOptionsValidator>(
            configuration.GetSection(KsEnvironmentOptions.SectionName));

        services.AddValidatedOptions<StructureSyncOptions, StructureSyncOptionsValidator>(
            configuration.GetSection(StructureSyncOptions.SectionName));

        services.AddSingleton<IMaskinportenEnvironment, KsMaskinportenEnvironment>();
        services.AddMaskinporten(configuration);
        services.AddKsMaskinportenAdapter();
        services.AddKsFiks(configuration);
        services.AddKsKunnskapApiClient(configuration);
        services
            .AddOptions<KsKunnskapApiOptions>()
            .Configure<IOptions<KsEnvironmentOptions>>((apiOptions, environmentOptions) =>
            {
                apiOptions.BaseUrl = environmentOptions.Value.Api!.AbsoluteUri;
            });

        services.AddTransient<ITask<SynkAvdelingerRespons?>, StructureSyncTask>();

        return services;
    }

    public static IServiceCollection AddKsKunnskapTaskRunner(this IServiceCollection services)
    {
        ArgumentNullException.ThrowIfNull(services);

        services.AddHostedService<StructureSyncHostedService>();
        return services;
    }
}
'@
$updates['KS-Kunnskap/Configuration/KsEnvironmentOptionsValidator.cs'] = @'
using Platform.Security.KsFiks;
using FluentValidation;
using Platform.Integrations.KsKunnskap;

namespace KS_Kunnskap.Configuration;

public sealed class KsEnvironmentOptionsValidator : AbstractValidator<KsEnvironmentOptions>
{
    public KsEnvironmentOptionsValidator()
    {
        RuleFor(options => options.Api)
            .Cascade(CascadeMode.Stop)
            .NotNull().WithMessage("KS API endpoint is required.")
            .Must(IsHttpsEndpoint).WithMessage("KS API endpoint must be an absolute HTTPS URL.");

        RuleFor(options => options.FiksForvaltning)
            .Cascade(CascadeMode.Stop)
            .NotNull().WithMessage("{PropertyName} is missing value: {PropertyValue}")
            .Must(IsHttpsEndpoint).WithMessage("Fiks forvaltning endpoint must be an absolute HTTPS URL.");

        RuleFor(options => options.Maskinporten)
            .Cascade(CascadeMode.Stop)
            .NotNull().WithMessage("{PropertyName} is missing value: {PropertyValue}")
            .Must(IsHttpsEndpoint).WithMessage("Maskinporten endpoint must be an absolute HTTPS URL.")
            .Must(endpoint => KsServiceEnvironment.ForMaskinporten(endpoint!) is not null)
            .WithMessage("Maskinporten endpoint must use the TEST or production environment.");

        RuleFor(options => options)
            .Must(options => KsServiceEnvironment.ForMaskinporten(options.Maskinporten!) is { } environment
                && options.Api == environment.Api
                && options.FiksForvaltning == environment.FiksForvaltning)
            .WithMessage("KS API, Fiks forvaltning and Maskinporten must belong to the same environment.")
            .When(options => IsHttpsEndpoint(options.Api)
                && IsHttpsEndpoint(options.FiksForvaltning)
                && IsHttpsEndpoint(options.Maskinporten));
    }

    private static bool IsHttpsEndpoint(Uri? endpoint)
    {
        return endpoint is { IsAbsoluteUri: true } && endpoint.Scheme == Uri.UriSchemeHttps;
    }
}
'@
$updates['KS-Kunnskap/Configuration/KsKunnskapConfigurationPreflight.cs'] = @'
using Platform.Integrations.KsKunnskap;
using Platform.Configuration.Options;
using Platform.Security.Maskinporten;
using Platform.Security.KsFiks;
using Microsoft.Extensions.Configuration;
using KS_Kunnskap.Tasks;

namespace KS_Kunnskap.Configuration;

public static class KsKunnskapConfigurationPreflight
{
    public static IReadOnlyList<string> Validate(IConfiguration configuration)
    {
        ArgumentNullException.ThrowIfNull(configuration);

        var failures = new List<string>();
        failures.AddRange(OptionsConfigurationValidation.Validate<
            KsEnvironmentOptions,
            KsEnvironmentOptionsValidator>(configuration.GetSection(KsEnvironmentOptions.SectionName)));
        failures.AddRange(OptionsConfigurationValidation.Validate<
            KsKunnskapApiOptions,
            KsKunnskapApiOptionsValidator>(
            configuration.GetSection(KsKunnskapApiOptions.SectionName),
            options => options.BaseUrl = configuration[$"{KsEnvironmentOptions.SectionName}:Api"]
                ?? string.Empty));
        failures.AddRange(OptionsConfigurationValidation.Validate<
            MaskinportenOptions,
            MaskinportenOptionsValidator>(configuration.GetSection(MaskinportenOptions.SectionName)));
        failures.AddRange(OptionsConfigurationValidation.Validate<
            FiksIntegrationOptions,
            FiksIntegrationOptionsValidator>(configuration.GetFiksIntegrationSection()));
        failures.AddRange(OptionsConfigurationValidation.Validate<
            StructureSyncOptions,
            StructureSyncOptionsValidator>(configuration.GetSection(StructureSyncOptions.SectionName)));

        return failures.Distinct(StringComparer.Ordinal).ToArray();
    }
}
'@
$updates['KS-Kunnskap/Configuration/KsMaskinportenEnvironment.cs'] = @'
using Platform.Security.Maskinporten.Abstractions;
using Microsoft.Extensions.Options;
using Platform.Security.Maskinporten;

namespace KS_Kunnskap.Configuration;

internal sealed class KsMaskinportenEnvironment(IOptions<KsEnvironmentOptions> options)
    : IMaskinportenEnvironment
{
    public Uri Endpoint => options.Value.Maskinporten!;
}
'@
$updates['MaskinPortalen.Tests/Authentication/LiveMaskinportenTests.cs'] = @'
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
'@
$updates['MaskinPortalen.Tests/Authentication/MaskinportenIntegrationTests.cs'] = @'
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
'@
$updates['MaskinPortalen.Tests/Composition/EnvironmentProbe.cs'] = @'
using KS_Kunnskap.Configuration;
using Platform.Integrations.KsKunnskap;
using Platform.Security.Maskinporten;
using Microsoft.Extensions.Options;

namespace MaskinPortalen.Tests.Composition;

internal sealed class EnvironmentProbe(
    IOptions<KsEnvironmentOptions> environment,
    IOptions<MaskinportenOptions> maskinporten,
    IOptions<KsKunnskapApiOptions> api)
{
    public KsEnvironmentOptions Environment => environment.Value;
    public MaskinportenOptions Maskinporten => maskinporten.Value;
    public KsKunnskapApiOptions Api => api.Value;
}
'@
$updates['MaskinPortalen.Tests/Composition/LiveTokenProbe.cs'] = @'
using Platform.Security.KsFiks;
using Platform.Security.Maskinporten.Abstractions;
using KS_Kunnskap.Configuration;
using Platform.Integrations.KsKunnskap;
using Platform.Security.Maskinporten;
using Microsoft.Extensions.Options;

namespace MaskinPortalen.Tests.Composition;

internal sealed class LiveTokenProbe(
    IOptions<KsEnvironmentOptions> environment,
    IOptions<MaskinportenOptions> options,
    IMaskinportenTokenProvider provider)
{
    public KsEnvironmentOptions Environment => environment.Value;
    public MaskinportenOptions Options => options.Value;
    public Task<string> GetTokenAsync() => provider.GetAccessTokenAsync(KsFiksScopes.Fiks);
}
'@
$updates['MaskinPortalen.Tests/Composition/StaticTokenRequestProbe.cs'] = @'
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
'@
$updates['MaskinPortalen.Tests/Composition/TestKsData.cs'] = @'
namespace MaskinPortalen.Tests.Composition;

internal static class TestKsData
{
    public const string EnvironmentTest = "Test";
    public const string JsonMediaType = "application/json";
    public const string EmptyDepartments = "{\"avdelinger\":[]}";
    public const string DepartmentProperty = "avdelinger";
    // Synthetic JWT; not signed and never sent to an external endpoint.
    public const string Token = "eyJhbGciOiJSUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJodHRwczovL3Rlc3QubWFza2lucG9ydGVuLm5vLyIsInNjb3BlIjoia3M6ZmlrcyIsImV4cCI6NDEwMjQ0NDgwMH0.c3ludGhldGlj";
    public const string IntegrationId = "test-integration";
    public const string IntegrationPassword = "test-password";
    public const string BearerToken = "Bearer " + Token;
    public const string FullSyncPath = "/kskunnskap-synkronisering/api/v1/organisasjon/00000000-0000-0000-0000-000000000001/avdelinger/full-synk";
    public const string OrganizationId = "00000000-0000-0000-0000-000000000001";
    public const string SyntheticId = "synthetic-id";
    public const string FullSyncRoute = "full-synk";
    public const string AddRoute = "legg-til-nye-avdelinger";
    public const string UpdateRoute = "endre-avdelinger";
    public const string DeleteRoute = "slett-avdelinger";
    public const string DeletedDepartments = "{\"avdelinger\":[\"synthetic-id\"]}";
    public const string DepartmentsPath = "/kskunnskap-synkronisering/api/v1/organisasjon/";
}
'@
$updates['MaskinPortalen.Tests/Configuration/OptionsValidationTests.cs'] = @'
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
'@
$updates['AGENTS.md'] = @'
# Repository agent instructions

Applies to all hand-written projects and tests. Follow `.github/copilot-instructions.md` as well.

- Target .NET 10 and keep source in feature-first folders. Do not edit generated `Libraries/Platform.Integrations.KsKunnskap/Kiota` files; regenerate from `Libraries/Platform.Integrations.KsKunnskap/OpenAPI/openapi.json` when the contract changes.
- Build HTTP API clients with Microsoft Kiota and configure them using `IOptions<T>` and `appsettings.json`. Register dependencies through each project's `IServiceCollection` extensions and use constructor injection; do not resolve services from `IServiceProvider` in application or test code.
- Run the console application through the Generic Host and `IHostedService`. Validate options at startup with registered FluentValidation `AbstractValidator<T>` implementations; never substitute DataAnnotations validation.
- For required values, prefer FluentValidation rules in the form `.NotNull().WithMessage("{PropertyName} is missing value: {PropertyValue}")`. Use the correctly spelled FluentValidation placeholders; never include token, password, certificate, or other secret values in validation messages.
- Keep Maskinporten TEST and production endpoints separate. Do not commit credentials or tokens; the live TEST exchange must remain opt-in. Prefer named constants, options, enums, and typed environment mappings over duplicated protocol strings.
- Maintain behavior coverage in both test projects. Build the solution and run relevant automated tests after changes; report any skipped live integration test honestly.
- Read the applicable `.agents/skills/*/SKILL.md` guidance before changing the associated feature.
'@
$updates['.agents/skills/authentication/SKILL.md'] = @'
---
name: authentication
description: Preserve safe outbound Maskinporten tokens and isolated fake inbound security.
---
# Authentication

- Follow `Libraries/Platform.Security.Maskinporten.Ks/README.md` for credential setup and the live TEST procedure. Acquire outbound `ks:fiks` tokens with `KS.Fiks.Maskinporten.Client`: load the configured PFX with `X509CertificateLoader` and ephemeral key storage, then select `CreateTestConfiguration` or `CreateProdConfiguration` for the matching environment. Do not hand-roll token signing or exchange.
- Use `KS_KUNNSKAP_Maskinporten__Issuer`, `__CertificatePath`, and `__CertificatePassword` through the application's configuration binding. In explicit static-token mode, require `UseStaticToken=true` and a matching-environment `StaticAccessToken` instead of issuer/PFX credentials; static tokens expire.
- Development and Test use `https://test.maskinporten.no/`; Production uses `https://maskinporten.no/`. Match the KS API and Fiks endpoints to the selected Maskinporten environment; never fall back from one environment to another.
- Apply the access token as an outbound Bearer authorization header and Fiks integration ID/password as the named `IntegrasjonId`/`IntegrasjonPassord` headers. The Fiks integration credentials are distinct from the Digdir issuer and PFX credentials.
- Never log, print, check in, or include tokens, certificate contents, passwords, or other credentials in validation messages. Keep inbound ASP.NET fake authentication and authorization scoped, configurable, and separate from outbound Maskinporten authentication.
'@
$updates['.agents/skills/testing/SKILL.md'] = @'
---
name: testing
description: Validate generated API operations, options, and security behavior without real credentials.
---
# Testing

- Use the in-process test API for the four Kiota department operations and verify outbound headers, payloads, and endpoint paths.
- Check options validation through host startup and ensure invalid settings fail early; keep tests isolated and avoid direct service-provider construction or lookup.
- Keep authentication and authorization fake coverage in `Security.Testing.Tests`; preserve per-scope behavior.
- Keep `LiveMaskinportenIssuesKsFiksJwt` opt-in: it runs only with `KS_KUNNSKAP_RUN_LIVE_MASKINPORTEN_TESTS=true` and TEST issuer/PFX settings from `Libraries/Platform.Security.Maskinporten.Ks/README.md`. Load `appsettings.Test.json`, reject static-token mode, and verify the configured TEST endpoints before contacting Maskinporten. Do not call the KS API or print the token.
- For a real TEST exchange, assert a JWT with `ks:fiks` scope and future expiry. This test is skipped by default; report a skip separately from a successful exchange. Use synthetic static tokens and an in-process handler for ordinary outbound-header and generated-operation tests.
'@
$expected['.agents/skills/authentication/SKILL.md'] = 'fb97d57001cb7ff8f7e073c725e63f01f6506c4431f30a104fcf4e1603d3406e'
$expected['.agents/skills/testing/SKILL.md'] = 'c0c1c495112fa88d10c766a56ee41e4e013c427d684aa281e159244cc0251041'
$expected['AGENTS.md'] = '6fcf4140b4db7f3719931cce72599bbfbb76f131fadef25cfd0c25f8776ad0cd'
$expected['KS-Kunnskap/Composition/ServiceCollectionExtensions.cs'] = '729e870f82d3ae7abbc0521f47eb6ab8938b6775e0e7dc3971ddea287901b720'
$expected['KS-Kunnskap/Configuration/KsEnvironmentOptionsValidator.cs'] = '9630ef9e6d326cf3e8dc88f75a0e29f960dd71de2603169c6d76cfeb9f44a58c'
$expected['KS-Kunnskap/Configuration/KsKunnskapConfigurationPreflight.cs'] = '8e822dc390e6ba42b32aab3d20c92ae4c77fe0fd072293892e06d70d276ec72a'
$expected['KS-Kunnskap/Configuration/KsMaskinportenEnvironment.cs'] = '52dc3e7661e5e3329e8a170ca25033ba6e359d1641db6208443c1b2336b2fbe8'
$expected['Libraries/Libraries/OpenAPI/ConfiguredKsKunnskapApiClient.cs'] = 'd404419cc9ebe3a536d48bab449125e26459e47ba096f2dc82df78bee9b1733c'
$expected['Libraries/Libraries/OpenAPI/IKsKunnskapCredentials.cs'] = '9ebf387890d07953f79a846218d69e0a865a17b870af94735736967b6ecb8e0e'
$expected['Libraries/Libraries/OpenAPI/KsApiClientNames.cs'] = 'a3ae093a57afc3b3dafeabe2a971a8aac83dcf10b9563a124d24184ea1205db5'
$expected['Libraries/Libraries/OpenAPI/KsKunnskapApiOptions.cs'] = '76fbdfde9253d6ce9718718d40ecdcb1ddf2a4c34e4ed123f8e26c0ec859f184'
$expected['Libraries/Libraries/OpenAPI/KsKunnskapApiOptionsValidator.cs'] = '3f90778eefee0006ea8af60ac2a8df6c73abe2d3090b5f16af7a3cc3c5e8d88f'
$expected['Libraries/Libraries/OpenAPI/KsKunnskapAuthenticationHandler.cs'] = '64e93222d129748078efe6fbb22e2ddd7ef3a9399a8afedbd62d484bd668395f'
$expected['Libraries/Libraries/OpenAPI/KsKunnskapHttpClientConfiguration.cs'] = 'dcdfa127f1747885476174d5b2c73e8f44b23c854010a812c204a5a7e9adbbf2'
$expected['Libraries/Libraries/OpenAPI/KsRequestHeaders.cs'] = '847f47b713378755f47696df1c118fd6aec36d870cef1682fa25d7aeb7cb096c'
$expected['Libraries/Libraries/OpenAPI/KsServiceEnvironment.cs'] = '08a825f9effaa3e1c7f76ca103d6d62c55df24294bf2c21425e84600839b53c5'
$expected['Libraries/Libraries/OpenAPI/ServiceCollectionExtensions.cs'] = '81e55abecf0d3712130e929fd971576d982e5c2bb9820fd673eb27acd0203d40'
$expected['Libraries/Libraries/Options/FluentOptionsValidation.cs'] = 'b48ff47258fb6a5edb7b14ee4146506a6225937413b01187509527aad60c8892'
$expected['Libraries/Libraries/Options/OptionsConfigurationValidation.cs'] = '400ce20e412e66c865eff7a7a573c52b6efdbfd73646774940e75885e14f54d6'
$expected['MaskinPortalen.Tests/Authentication/LiveMaskinportenTests.cs'] = 'd17897e2ab9a6b63d74f221a0d3356cc183540affaadef8e863c5c0566287049'
$expected['MaskinPortalen.Tests/Authentication/MaskinportenIntegrationTests.cs'] = '35400b23ed0a0a5932ee4a30e2aace3a00ef0695fa1d8eb3a7c0acb990bcdafc'
$expected['MaskinPortalen.Tests/Composition/EnvironmentProbe.cs'] = '82925771090bc35694e263ac3d801c6cf1594b20f949061b43b088a86b422fb5'
$expected['MaskinPortalen.Tests/Composition/LiveTokenProbe.cs'] = 'da00bf0ae659a054c85c453da4cb09561aa072976e54046f43a6e514f9d24ac2'
$expected['MaskinPortalen.Tests/Composition/StaticTokenRequestProbe.cs'] = 'a6edee42db05f6621dcb7413e55289e32096c924bb68d7e6ee8ea256a1c859ed'
$expected['MaskinPortalen.Tests/Composition/TestKsData.cs'] = '5d27e43ddcb4b24de5d6bcf809e1280d534bde988e308b336cd6d6b8a6e82c22'
$expected['MaskinPortalen.Tests/Configuration/OptionsValidationTests.cs'] = '569b53a9950fb16d07a7a5dc8ea8bf6ba34b16aa13064ed498366e23032220d1'
$expected['MaskinPortalen/Authentication/AuthenticationService.cs'] = 'a8b6ce08a14d8824265b306db644e5f581ae08f53822730b4daa832a2778c266'
$expected['MaskinPortalen/Authentication/IMaskinportenEnvironment.cs'] = '43a4e786461d2d5c7d2c8e5ae299812d8fb51d8ed1e977c4ac768ccd63e62799'
$expected['MaskinPortalen/Authentication/MaskinportenEnvironmentConfiguration.cs'] = 'f8f05f8ced0f888a8aa538419233b59a1f7a7b5b12e29bfc8f7eb4777a00a333'
$expected['MaskinPortalen/Authentication/MaskinportenOptions.cs'] = 'd62d4b522e41d49fca6e3df2ce2eb6ee158f28e893a8774f338298d997e9ba0a'
$expected['MaskinPortalen/Authentication/MaskinportenOptionsValidator.cs'] = '1fc96a93c4593d6dab92d5d5829058ec6139d23a4b1c5737601b0440fefafc6d'
$expected['MaskinPortalen/Authentication/ServiceCollectionExtensions.cs'] = '7a968683827d4340c8f0ac71f3884e42f509e310ccc91f73602f89ab7b1f73b2'
$expected['MaskinPortalen/Authorization/AuthorizationService.cs'] = 'b9dd676dc39d728eecc8302caf985a6c9e83e1cd6bdc5b2aac7d88b992c3527b'
$expected['MaskinPortalen/Authorization/FiksIntegrationOptions.cs'] = '89c7d8aee71618872156413feab9f4ad8151fbb3a76f5b895c4b9452f617031c'
$expected['MaskinPortalen/Authorization/FiksIntegrationOptionsValidator.cs'] = '31cf3dd4648f992099dad9ba3f6c79f297917cbe86b18fd5f10b355b9068b6de'
$expected['MaskinPortalen/README.md'] = '9a0320a3903a7831507a868f33b5ab117014417a97aca17f2f3ed758c1b83a89'

# Use an assembly marker to avoid ambiguous global Program types (CS0433).
$files['MaskinPortalen.Tests.TestApi/TestApiAssemblyMarker.cs'] = @'
namespace MaskinPortalen.Tests.TestApi;

/// <summary>Identifies the test API entry-point assembly for WebApplicationFactory.</summary>
public sealed class TestApiAssemblyMarker
{
    private TestApiAssemblyMarker() { }
}
'@
$updates['MaskinPortalen.Tests.TestApi/Program.cs'] = @'
using MaskinPortalen.Tests.TestApi.Departments;

var builder = WebApplication.CreateBuilder(args);
builder.Services.AddSingleton<KsRequestCapture>();

var app = builder.Build();
app.MapKsDepartmentEndpoints();
app.Run();
'@
$updates['MaskinPortalen.Tests/Api/KsApiFixture.cs'] = @'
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
'@
$expected['MaskinPortalen.Tests.TestApi/Program.cs'] = 'dddcdd4f90cf0ec8cb34f03e958080e639c03d9a8a99a4d8edaa207dbde21ff5'
$expected['MaskinPortalen.Tests/Api/KsApiFixture.cs'] = 'ab6c0a960c8cc723a073db1f144d2d348d037f7ba527d06345be524edb1bb70a'

function Resolve-RepoPath([string]$Relative) {
    $path = [IO.Path]::GetFullPath([IO.Path]::Combine($root, $Relative))
    $back = [IO.Path]::GetRelativePath($root, $path)
    if ($back -eq '..' -or $back.StartsWith('..' + [IO.Path]::DirectorySeparatorChar) -or [IO.Path]::IsPathRooted($back)) {
        throw "Path escapes repository: $Relative"
    }
    # Reject junctions/symlinks along the path, including a pre-existing destination parent.
    $cursor = $path
    while ($cursor -ne $root) {
        if ((Test-Path -LiteralPath $cursor) -and ((Get-Item -LiteralPath $cursor -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
            throw "Reparse point is not supported: $Relative"
        }
        $cursor = [IO.Path]::GetDirectoryName($cursor)
    }
    return $path
}
function Get-NormalizedHash([string]$Path) {
    $text = [IO.File]::ReadAllText($Path).Replace("`r`n", "`n").TrimEnd([char[]]@("`r", "`n"))
    return [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($utf8.GetBytes($text))).ToLowerInvariant()
}
function Read-Project([string]$Path) {
    $xml = [xml]::new()
    $xml.XmlResolver = $null
    $xml.Load($Path)
    if ($xml.DocumentElement.Name -ne 'Project' -or $xml.DocumentElement.NamespaceURI) {
        throw "Unsupported MSBuild XML format: $Path"
    }
    return ,$xml
}
function Write-Text([string]$Path, [string]$Text) {
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($Path))
    [IO.File]::WriteAllText($Path, $Text.TrimEnd([char[]]@("`r", "`n")) + "`n", $utf8)
}
function Invoke-Dotnet([string[]]$Arguments) {
    Write-Host ('dotnet ' + ($Arguments -join ' '))
    & dotnet @Arguments
    if ($LASTEXITCODE -ne 0) { throw "dotnet command failed ($LASTEXITCODE): $($Arguments[0])" }
}
function New-ProjectReference([xml]$Document, [string]$Include) {
    $node = $Document.CreateElement('ProjectReference')
    $node.SetAttribute('Include', $Include)
    return ,$node
}
function New-PackageReference([xml]$Document, [string]$Name, [string]$Version) {
    $node = $Document.CreateElement('PackageReference')
    $node.SetAttribute('Include', $Name)
    if (-not $central) { $node.SetAttribute('Version', $Version) }
    return ,$node
}
function Set-CentralPackageVersion([xml]$Document, [string]$Name, [string]$Version) {
    $matches = @($Document.SelectNodes('/Project/ItemGroup/PackageVersion') | Where-Object { $_.GetAttribute('Include') -ieq $Name -or $_.GetAttribute('Update') -ieq $Name })
    if ($matches.Count -gt 1) { throw "Ambiguous central package version: $Name" }
    if ($matches.Count -eq 1) {
        $node = $matches[0]
        if ($node.HasAttribute('Condition') -or $node.ParentNode.HasAttribute('Condition') -or $node.HasAttribute('Update')) { throw "Conditional or inherited central version requires manual review: $Name" }
        if ($node.SelectSingleNode('Version')) { $node.SelectSingleNode('Version').InnerText = $Version }
        else { $node.SetAttribute('Version', $Version) }
    } else {
        $group = $Document.CreateElement('ItemGroup')
        $node = $Document.CreateElement('PackageVersion')
        $node.SetAttribute('Include', $Name)
        $node.SetAttribute('Version', $Version)
        [void]$group.AppendChild($node)
        [void]$Document.DocumentElement.AppendChild($group)
    }
}
function Get-ProjectPath([string]$Name) { return "Libraries/$Name/$Name.csproj" }
function New-LibraryProject([string]$Name, [string[]]$References, [System.Xml.XmlElement[]]$Packages) {
    $doc = [xml]'<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><TargetFramework>net10.0</TargetFramework><ImplicitUsings>enable</ImplicitUsings><Nullable>enable</Nullable><LangVersion>14.0</LangVersion><IsPackable>false</IsPackable></PropertyGroup></Project>'
    $group = $doc.CreateElement('ItemGroup')
    if ($Name -ne 'Platform.Security.Maskinporten.Abstractions') {
        $framework = $doc.CreateElement('FrameworkReference')
        $framework.SetAttribute('Include', 'Microsoft.AspNetCore.App')
        [void]$group.AppendChild($framework)
    }
    foreach ($reference in $References) {
        [void]$group.AppendChild((New-ProjectReference $doc "../$reference/$reference.csproj"))
    }
    foreach ($package in $Packages) { [void]$group.AppendChild($doc.ImportNode($package, $true)) }
    if ($group.HasChildNodes) { [void]$doc.DocumentElement.AppendChild($group) }
    return $doc.OuterXml + "`n"
}
function Copy-VerifiedTree([string]$Source, [string]$Destination) {
    $sourcePath = Resolve-RepoPath $Source
    $destPath = Resolve-RepoPath $Destination
    [void][IO.Directory]::CreateDirectory($destPath)
    foreach ($entry in Get-ChildItem -LiteralPath $sourcePath -Recurse -Force) {
        if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Generated tree contains a reparse point: $Source" }
        $target = [IO.Path]::Combine($destPath, [IO.Path]::GetRelativePath($sourcePath, $entry.FullName))
        if ($entry.PSIsContainer) { [void][IO.Directory]::CreateDirectory($target); continue }
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($target))
        [IO.File]::Copy($entry.FullName, $target, $false)
        if ((Get-FileHash -LiteralPath $entry.FullName).Hash -ne (Get-FileHash -LiteralPath $target).Hash) { throw 'Generated file copy verification failed.' }
    }
}

# Preflight: source snapshot checks, actual MSBuild metadata, and collision detection.
if (-not (Test-Path -LiteralPath $root -PathType Container)) { throw 'Repository root does not exist.' }
if ((Get-Item -LiteralPath $root -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Repository root must not be a reparse point.' }
$solution = Resolve-RepoPath 'KS-Kunnskap.slnx'
if (-not (Test-Path -LiteralPath $solution -PathType Leaf)) { throw 'Run from the KS-Kunnskap repository root (KS-Kunnskap.slnx missing).' }
$legacyMask = Resolve-RepoPath 'MaskinPortalen/MaskinPortalen.csproj'
$legacyLib = Resolve-RepoPath 'Libraries/Libraries/Libraries.csproj'
$legacyPaths = @($legacyMask, $legacyLib)
$newProjectPaths = @($projectNames | ForEach-Object { Get-ProjectPath $_ })
if (@($oldDirs | Where-Object { Test-Path -LiteralPath (Resolve-RepoPath $_) }).Count -eq 0) {
    if (@($newProjectPaths | Where-Object { -not (Test-Path -LiteralPath (Resolve-RepoPath $_) -PathType Leaf) }).Count -eq 0) {
        Write-Host 'Legacy projects already removed and all new projects exist. No changes made.'
        return
    }
    throw 'Legacy projects missing; repository is not the supported baseline.'
}
foreach ($legacy in $legacyPaths) { if (-not (Test-Path -LiteralPath $legacy -PathType Leaf)) { throw "Missing legacy project: $legacy" } }
foreach ($entry in $expected.GetEnumerator()) {
    $path = Resolve-RepoPath $entry.Key
    if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or (Get-NormalizedHash $path) -ne $entry.Value) {
        throw "Source differs from supplied snapshot: $($entry.Key). No changes made. Review or regenerate the migration."
    }
}
foreach ($name in $projectNames) {
    if (Test-Path -LiteralPath (Resolve-RepoPath "Libraries/$name")) { throw "Destination already exists: Libraries/$name" }
}
foreach ($entry in $files.GetEnumerator()) {
    if (Test-Path -LiteralPath (Resolve-RepoPath $entry.Key)) { throw "Destination already exists: $($entry.Key)" }
}
foreach ($dir in $oldDirs) {
    foreach ($entry in Get-ChildItem -LiteralPath (Resolve-RepoPath $dir) -Recurse -Force) {
        if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Unexpected reparse point in legacy directory: $dir" }
        if ($entry.PSIsContainer) { continue }
        $rel = [IO.Path]::GetRelativePath($root, $entry.FullName).Replace('\', '/')
        if ($rel -match '/(bin|obj|\.vs)/' -or $rel.StartsWith('Libraries/Libraries/Kiota/') -or $rel -eq 'Libraries/Libraries/OpenAPI/openapi.json' -or $expected.Contains($rel) -or $legacyPaths -contains $entry.FullName) { continue }
        throw "Unrecognized legacy file; refusing to remove it: $rel"
    }
}
if (-not (Test-Path -LiteralPath (Resolve-RepoPath 'Libraries/Libraries/Kiota/KsKunnskapApiClient.cs') -PathType Leaf) -or -not (Test-Path -LiteralPath (Resolve-RepoPath 'Libraries/Libraries/OpenAPI/openapi.json') -PathType Leaf)) { throw 'Kiota source or OpenAPI contract is missing.' }
$oldLibraryXml = Read-Project $legacyLib
$oldMaskXml = Read-Project $legacyMask
$centralPath = Resolve-RepoPath 'Directory.Packages.props'
$central = Test-Path -LiteralPath $centralPath -PathType Leaf
if ($central) {
    $centralXml = Read-Project $centralPath
    $manage = @($centralXml.SelectNodes('/Project/PropertyGroup/ManagePackageVersionsCentrally'))
    if ($manage.Count -ne 1 -or $manage[0].InnerText -ne 'true') { throw 'Unsupported central package management configuration.' }
    Set-CentralPackageVersion $centralXml 'KS.Fiks.Maskinporten.Client' '2.1.0'
    Set-CentralPackageVersion $centralXml 'Microsoft.Extensions.Http.Resilience' '10.0.0'
    $updates['Directory.Packages.props'] = $centralXml.OuterXml + "`n"
} else {
    # Fail closed if an ancestor provides central versions; do not edit configuration outside this repository.
    $parent = [IO.Path]::GetDirectoryName($root)
    while ($parent) {
        if (Test-Path -LiteralPath (Join-Path $parent 'Directory.Packages.props')) { throw 'Inherited central package versions require manual review.' }
        $parent = [IO.Path]::GetDirectoryName($parent)
    }
}
foreach ($sub in @('Libraries','Libraries/Libraries','MaskinPortalen')) {
    foreach ($name in @('Directory.Build.props','Directory.Build.targets','Directory.Packages.props')) {
        if (Test-Path -LiteralPath (Resolve-RepoPath "$sub/$name")) { throw "Nested MSBuild configuration requires manual review: $sub/$name" }
    }
}
# Reuse the actual Kiota and FluentValidation references from the repository (not invented versions).
$kiotaPackages = @($oldLibraryXml.SelectNodes('/Project/ItemGroup/PackageReference') | Where-Object { $_.GetAttribute('Include') -like 'Microsoft.Kiota.*' })
if ($kiotaPackages.Count -eq 0) { throw 'No direct Kiota package references found in the old Libraries project.' }
$fluent = @(@($oldLibraryXml.SelectNodes('/Project/ItemGroup/PackageReference')) + @($oldMaskXml.SelectNodes('/Project/ItemGroup/PackageReference')) | Where-Object { $_.GetAttribute('Include') -in @('FluentValidation','FluentValidation.DependencyInjectionExtensions') })
if ($fluent.Count -eq 0) { throw 'FluentValidation package reference not found in legacy project metadata.' }
$fluentUnique = @($fluent | Group-Object { $_.GetAttribute('Include') } | ForEach-Object {
    if (@($_.Group | ForEach-Object { $_.OuterXml } | Select-Object -Unique).Count -ne 1) { throw "Conflicting FluentValidation references: $($_.Name)" }
    $_.Group[0]
})
foreach ($pkg in @($kiotaPackages) + @($fluentUnique)) {
    if ($pkg.HasAttribute('Condition') -or $pkg.ParentNode.HasAttribute('Condition')) { throw "Conditional dependency requires manual review: $($pkg.GetAttribute('Include'))" }
}
$packageDoc = [xml]'<Project />'
$ksPackage = New-PackageReference $packageDoc 'KS.Fiks.Maskinporten.Client' '2.1.0'
$resiliencePackage = New-PackageReference $packageDoc 'Microsoft.Extensions.Http.Resilience' '10.0.0'
$files[(Get-ProjectPath 'Platform.Configuration.Options')] = New-LibraryProject 'Platform.Configuration.Options' @() $fluentUnique
$files[(Get-ProjectPath 'Platform.Security.Maskinporten.Abstractions')] = New-LibraryProject 'Platform.Security.Maskinporten.Abstractions' @() @()
$files[(Get-ProjectPath 'Platform.Security.Maskinporten')] = New-LibraryProject 'Platform.Security.Maskinporten' @('Platform.Configuration.Options','Platform.Security.Maskinporten.Abstractions') @()
$files[(Get-ProjectPath 'Platform.Security.Maskinporten.Ks')] = New-LibraryProject 'Platform.Security.Maskinporten.Ks' @('Platform.Security.Maskinporten','Platform.Security.Maskinporten.Abstractions') @($ksPackage)
$files[(Get-ProjectPath 'Platform.Security.KsFiks')] = New-LibraryProject 'Platform.Security.KsFiks' @('Platform.Configuration.Options','Platform.Security.Maskinporten.Abstractions') @()
$files[(Get-ProjectPath 'Platform.Integrations.KsKunnskap')] = New-LibraryProject 'Platform.Integrations.KsKunnskap' @('Platform.Configuration.Options','Platform.Security.KsFiks') (@($kiotaPackages) + @($resiliencePackage))

# Rewrite only the project references that point to the removed projects. Preserve all other project metadata.
$solutionXml = [xml]::new()
$solutionXml.XmlResolver = $null
$solutionXml.Load($solution)
if ($solutionXml.DocumentElement.Name -ne 'Solution') { throw 'Unsupported solution XML.' }
$solutionProjects = @($solutionXml.SelectNodes('//Project[@Path]') | ForEach-Object { $_.GetAttribute('Path').Replace('\','/') })
if ($solutionProjects -notcontains 'MaskinPortalen/MaskinPortalen.csproj' -or $solutionProjects -notcontains 'Libraries/Libraries/Libraries.csproj') { throw 'Legacy projects are not both registered in the solution.' }
foreach ($relative in $solutionProjects) {
    $projectPath = Resolve-RepoPath $relative
    if ($legacyPaths -contains $projectPath) { continue }
    $doc = Read-Project $projectPath
    $replacement = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $changed = $false
    foreach ($node in @($doc.SelectNodes('/Project/ItemGroup/ProjectReference'))) {
        $include = $node.GetAttribute('Include')
        if (-not $include) { continue }
        if ($include.Contains('$(')) { throw "Dynamic project reference requires manual review: $relative" }
        $referencedPath = [IO.Path]::GetFullPath([IO.Path]::Combine([IO.Path]::GetDirectoryName($projectPath), $include.Replace('\',[IO.Path]::DirectorySeparatorChar)))
        if ($legacyPaths -notcontains $referencedPath) { continue }
        if ($node.Attributes.Count -ne 1 -or $node.HasChildNodes -or $node.ParentNode.HasAttribute('Condition')) { throw "Nonstandard legacy project reference requires manual review: $relative" }
        if ($referencedPath -eq $legacyLib) {
            foreach ($name in @('Platform.Configuration.Options','Platform.Security.KsFiks','Platform.Integrations.KsKunnskap')) { [void]$replacement.Add($name) }
        } else {
            foreach ($name in @('Platform.Security.Maskinporten.Abstractions','Platform.Security.Maskinporten','Platform.Security.Maskinporten.Ks','Platform.Security.KsFiks')) { [void]$replacement.Add($name) }
        }
        [void]$node.ParentNode.RemoveChild($node)
        $changed = $true
    }
    foreach ($node in @($doc.SelectNodes('/Project/ItemGroup/PackageReference'))) {
        if ($node.GetAttribute('Include') -ieq 'KS.Fiks.Maskinporten.Client') {
            if (-not $relative.StartsWith('KS-Kunnskap/', [StringComparison]::OrdinalIgnoreCase) -and -not $relative.StartsWith('MaskinPortalen.Tests/', [StringComparison]::OrdinalIgnoreCase)) { throw "Unexpected direct KS SDK dependency: $relative" }
            [void]$node.ParentNode.RemoveChild($node); $changed = $true
        }
    }
    # The application is the explicit composition root for all migrated services.
    if ($relative.StartsWith('KS-Kunnskap/', [StringComparison]::OrdinalIgnoreCase)) {
        foreach ($name in $projectNames) { [void]$replacement.Add($name) }
        $changed = $true
    }
    if ($replacement.Count -gt 0) {
        $group = $doc.CreateElement('ItemGroup')
        foreach ($name in ($replacement | Sort-Object)) {
            $target = Resolve-RepoPath (Get-ProjectPath $name)
            $include = [IO.Path]::GetRelativePath([IO.Path]::GetDirectoryName($projectPath), $target).Replace('\','/')
            [void]$group.AppendChild((New-ProjectReference $doc $include))
        }
        [void]$doc.DocumentElement.AppendChild($group)
    }
    if ($changed) { $updates[$relative] = $doc.OuterXml + "`n" }
}

foreach ($entry in $files.GetEnumerator()) { Write-Host "CREATE $($entry.Key)" }
foreach ($entry in $updates.GetEnumerator()) { Write-Host "UPDATE $($entry.Key)" }
Write-Host 'MOVE Kiota generated files and OpenAPI contract unchanged into Platform.Integrations.KsKunnskap.'
foreach ($dir in $oldDirs) { Write-Host "REMOVE $dir (backup retained)" }
Write-Host 'UPDATE KS-Kunnskap.slnx; restore, build and test (live Maskinporten test disabled).'
if (-not $Apply) { Write-Host 'Preview only. Add -Apply to execute.'; return }
if (-not $PSCmdlet.ShouldProcess($root, 'Replace legacy projects and validate the migrated solution')) { return }
if (-not (Get-Command dotnet -ErrorAction SilentlyContinue)) { throw '.NET 10 SDK is required.' }
$sdk = (& dotnet --version | Select-Object -Last 1)
if ($LASTEXITCODE -ne 0 -or $sdk -notmatch '^10\.') { throw "Expected .NET 10 SDK; detected: $sdk" }
# Require an exclusive run; do not run other builds or edits during migration.
$artifactRoot = Resolve-RepoPath 'artifacts'
[void][IO.Directory]::CreateDirectory($artifactRoot)
$lockPath = Join-Path $artifactRoot 'maskinporten-migration.lock'
$lock = [IO.File]::Open($lockPath,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
$backup = Join-Path $artifactRoot ('maskinporten-migration-' + [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss') + '-' + [Guid]::NewGuid().ToString('N'))
$created = [Collections.Generic.List[string]]::new()
$modified = [Collections.Generic.List[string]]::new()
$moved = [Collections.Generic.List[string]]::new()
$liveVariable = 'KS_KUNNSKAP_RUN_LIVE_MASKINPORTEN_TESTS'
$previousLiveValue = [Environment]::GetEnvironmentVariable($liveVariable, 'Process')
$workingDirectoryChanged = $false
try {
    [void][IO.Directory]::CreateDirectory($backup)
    # Save only files affected by the migration; existing local appsettings are never copied or edited.
    foreach ($relative in @($updates.Keys) + @('KS-Kunnskap.slnx')) {
        $original = Resolve-RepoPath $relative
        $copy = Join-Path $backup $relative
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($copy))
        [IO.File]::Copy($original, $copy, $false)
    }
    Write-Host "Backup: $backup"
    foreach ($entry in $files.GetEnumerator()) {
        $path = Resolve-RepoPath $entry.Key
        if (Test-Path -LiteralPath $path) { throw "Destination changed since preflight: $($entry.Key)" }
        $created.Add($entry.Key)
        Write-Text $path $entry.Value
    }
    Copy-VerifiedTree 'Libraries/Libraries/Kiota' 'Libraries/Platform.Integrations.KsKunnskap/Kiota'
    $contractTarget = Resolve-RepoPath 'Libraries/Platform.Integrations.KsKunnskap/OpenAPI/openapi.json'
    [IO.File]::Copy((Resolve-RepoPath 'Libraries/Libraries/OpenAPI/openapi.json'), $contractTarget, $false)
    if ((Get-FileHash -LiteralPath $contractTarget).Hash -ne (Get-FileHash -LiteralPath (Resolve-RepoPath 'Libraries/Libraries/OpenAPI/openapi.json')).Hash) { throw 'OpenAPI contract copy verification failed.' }
    foreach ($entry in $updates.GetEnumerator()) {
        $path = Resolve-RepoPath $entry.Key
        if ((Get-FileHash -LiteralPath $path).Hash -ne (Get-FileHash -LiteralPath (Join-Path $backup $entry.Key)).Hash) { throw "File changed during migration: $($entry.Key)" }
        $modified.Add($entry.Key)
        Write-Text $path $entry.Value
    }
    Push-Location -LiteralPath $root
    $workingDirectoryChanged = $true
    $modified.Add('KS-Kunnskap.slnx')
    Invoke-Dotnet @('sln', $solution, 'remove', $legacyMask, $legacyLib)
    foreach ($relative in $newProjectPaths) {
        Invoke-Dotnet @('sln', $solution, 'add', (Resolve-RepoPath $relative), '--solution-folder', 'Libraries')
    }
    # Removing the original directories is intentional. Move them to backup rather than destroying them.
    foreach ($dir in $oldDirs) {
        $destination = Join-Path $backup $dir
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($destination))
        [IO.Directory]::Move((Resolve-RepoPath $dir), $destination)
        $moved.Add($dir)
    }
    [Environment]::SetEnvironmentVariable($liveVariable, 'false', 'Process')
    Invoke-Dotnet @('restore', $solution)
    Invoke-Dotnet @('build', $solution, '--no-restore')
    Invoke-Dotnet @('test', $solution, '--no-build', '--no-restore')
    Write-Host 'Migration completed: legacy projects removed; build and non-live test run succeeded.' -ForegroundColor Green
    Write-Host "Rollback backup retained at $backup"
} catch {
    $originalFailure = $_
    $rollbackErrors = [Collections.Generic.List[string]]::new()
    Write-Warning 'Migration failed. Restoring previous source files and projects.'
    foreach ($dir in $moved) {
        try { [IO.Directory]::Move((Join-Path $backup $dir), (Resolve-RepoPath $dir)) }
        catch { $rollbackErrors.Add("Could not restore $dir") }
    }
    foreach ($relative in $modified) {
        try { [IO.File]::Copy((Join-Path $backup $relative), (Resolve-RepoPath $relative), $true) }
        catch { $rollbackErrors.Add("Could not restore $relative") }
    }
    foreach ($relative in $created) {
        try { if (Test-Path -LiteralPath (Resolve-RepoPath $relative)) { [IO.File]::Delete((Resolve-RepoPath $relative)) } }
        catch { $rollbackErrors.Add("Could not remove $relative") }
    }
    foreach ($name in $projectNames) {
        # These project directories were required not to exist before migration.
        try { $path = Resolve-RepoPath "Libraries/$name"; if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Recurse -Force } }
        catch { $rollbackErrors.Add("Could not remove new project directory $name") }
    }
    if ($rollbackErrors.Count -gt 0) { Write-Warning ($rollbackErrors -join '; ') }
    Write-Warning "Backup: $backup. Build output (bin/obj) may need cleaning after rollback."
    throw $originalFailure
} finally {
    [Environment]::SetEnvironmentVariable($liveVariable, $previousLiveValue, 'Process')
    if ($workingDirectoryChanged) { Pop-Location }
    $lock.Dispose()
}
