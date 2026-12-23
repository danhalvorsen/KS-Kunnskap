using FluentValidation;

namespace Platform.Security.Maskinporten.Configuration;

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
