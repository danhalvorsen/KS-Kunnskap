using FluentValidation;

namespace Platform.Integrations.KsKunnskap.OpenAPI;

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
