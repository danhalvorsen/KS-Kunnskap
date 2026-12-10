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
