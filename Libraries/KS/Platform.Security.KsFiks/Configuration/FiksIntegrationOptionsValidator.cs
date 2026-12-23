using FluentValidation;

namespace Platform.Security.KsFiks.Configuration;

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
